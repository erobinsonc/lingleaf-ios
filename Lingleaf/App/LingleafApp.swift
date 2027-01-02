import SwiftUI
import Translation
import LingleafCore

@main
struct LingleafApp: App {
    @State private var model = AppModel.make()
    @State private var grammar = GrammarModel.make()
    @Environment(\.scenePhase) private var scenePhase

    init() {
        // Unselected tabs use the system grey, measured at 2.77:1 on the light tab bar;
        // the brand secondary text colour passes WCAG AA (6:1 light, 9:1 dark).
        UITabBar.appearance().unselectedItemTintColor = Brand.secondaryUIColor
        Diag.start()
    }

    var body: some Scene {
        WindowGroup {
            Group {
                #if DEBUG
                // UI tests only: a screen of known texts that proves the Dynamic Type checks catch a text that can't scale.
                if ProcessInfo.processInfo.arguments.contains("-ui-testing-type-fixture") { DynamicTypeFixture() } else { ContentView() }
                #else
                ContentView()
                #endif
            }
                #if DEBUG
                .overlay(alignment: .topLeading) { LastSpokenProbe() }
                #endif
                // After the overlay, so the probe reads the model from the environment too.
                .environment(model)
                .environment(grammar)
                .noVoiceAlert(model.speaker)
                .tint(Brand.ink)
                .preferredColorScheme(Self.forcedColorScheme)
                // Grammar progress is saved at show and at answer; this catches what a failed save left behind.
                .onChange(of: scenePhase, initial: true) { _, phase in
                    if phase == .active { model.readLockedFiles(grammar) } else { grammar.flush() }
                }
                .lockedDataAlert(model, grammar)
        }
    }

    /// Lets UI tests and the screenshot tour render dark mode on any simulator. Release
    /// builds take no launch arguments: they follow the system setting.
    private static var forcedColorScheme: ColorScheme? {
        #if DEBUG
        ProcessInfo.processInfo.arguments.contains("-dark-mode") ? .dark : nil
        #else
        nil
        #endif
    }
}

/// App-wide state and services. Views read `state`; mutations go through `library`.
@Observable
@MainActor
final class AppModel {
    private(set) var state: LibraryState
    /// The tab on screen; a screen can send the learner to another one ("Open a story" in Words).
    var selectedTab: AppTab = .library
    /// The alert that says some files can't be read (`readLockedFiles`).
    var showsLockedAlert = false
    private var toldOfLockedFiles = false
    let library: Library
    let dictionary: DictionaryClient
    let speaker: Speaker
    /// UI tests replace on-device translation with this function; it throws to simulate being offline.
    let fakeTranslator: (@Sendable (String) throws -> String)?
    /// The language picked from the device's preferred languages; nil when none is supported (then the app asks).
    let autoLanguage: String?
    /// Drives `TranslationWorker`: each new or invalidated value translates the saved words that need it.
    private(set) var workerConfiguration: TranslationSession.Configuration?
    /// UI tests only: the last text handed to the fake speaker, shown by `LastSpokenProbe`.
    /// Always nil in live mode. (Not inside `#if`: `@Observable` must see it to track it.)
    private(set) var lastSpoken: String?
    /// UI tests only: every text handed to the fake speaker, in order, so a test can check a
    /// sequence (reading aloud moves on every 1.5 s, faster than a test can look at each one).
    private(set) var spokenLog: [String] = []

    /// UI tests only: what the fake speaker was handed.
    func recordSpoken(_ text: String) {
        lastSpoken = text
        spokenLog.append(text)
    }

    init(
        library: Library, http: HttpFetcher, speaker: Speaker, autoLanguage: String?,
        fakeTranslator: (@Sendable (String) throws -> String)? = nil
    ) {
        self.library = library
        self.dictionary = DictionaryClient(http: http)
        self.speaker = speaker
        self.fakeTranslator = fakeTranslator
        self.autoLanguage = autoLanguage
        library.load()
        // Every story of the app on a first launch; after an update, the ones this install never had.
        library.addNewStories(text: Self.storyText)
        self.state = library.state
        library.onChange = { [weak self] newState in
            MainActor.assumeIsolated { self?.state = newState }
        }
        Task { [library] in
            // Read the irregular-verb table now, off the main thread, not on the first word shown
            // (nor here: the corrections need it loaded).
            await Task.detached(priority: .utility) { _ = IrregularVerbs.shared }.value
            // The verb sentences too, for the first verb page; nothing waits for them.
            Task.detached(priority: .utility) { _ = VerbSentences.shared }
            // After updating: saved words read again against their sentences (SPEC S18), a run per
            // launch, off the main thread; the result is applied to the words as they are by then.
            guard let run = library.beginCorrections() else { return }
            let target = library.state.settings.targetLanguage
            let now = Date()
            let planned = await Task.detached(priority: .utility) {
                Library.plannedCorrections(run, target: target, now: now)
            }.value
            library.applyCorrections(planned)
        }
    }

    /// iOS can start the app before the first unlock after a restart, when its files can't be read yet: they are read
    /// again when the learner opens it. If they still can't be, the learner is told, once unless they ask again: an empty
    /// library looks like a lost one.
    func readLockedFiles(_ grammar: GrammarModel, asked: Bool = false) {
        guard library.hasLockedFiles || grammar.isLocked else { return }
        library.reloadIfLocked(text: Self.storyText)
        grammar.reloadIfLocked()
        translateMissing()
        guard library.hasLockedFiles || grammar.isLocked else {
            // The row or the alert that VoiceOver was on is gone.
            if asked { announceNow(String(localized: "Your data is open again.")) }
            return
        }
        guard asked || !toldOfLockedFiles else { return }
        toldOfLockedFiles = true
        Task {
            // "Try again" is closing this same alert: shown again before it is gone, SwiftUI can drop it.
            if asked { try? await Task.sleep(for: .milliseconds(700)) }
            showsLockedAlert = true
        }
    }

    static func make() -> AppModel {
        #if DEBUG
        // UI tests only: release builds never take the offline, fake-data path.
        let arguments = ProcessInfo.processInfo.arguments
        // With -ui-testing-no-language no translation language is saved, so the word card asks.
        // With -ui-testing-language-fr the translation language is French (not Spanish: examples and meanings are translated).
        let language = arguments.contains("-ui-testing-no-language") ? nil : arguments.contains("-ui-testing-language-fr") ? "fr" : "es"
        // With -ui-testing-due a word is waiting for review (new words are first due tomorrow).
        let due = arguments.contains("-ui-testing-due")
        if UITestMode.isOffline { return uiTesting(offline: true, language: language, due: due) }
        if UITestMode.isOn { return uiTesting(offline: false, language: language, due: due) }
        #endif
        return live()
    }

    private static func live() -> AppModel {
        let support = URL.applicationSupportDirectory.appending(path: "Lingleaf", directoryHint: .isDirectory)
        // The preferred-language list, not `Locale.current`: that is the app's own UI
        // language, English for a Brazilian since the app only speaks English and Spanish.
        let language = TranslationLanguages.pick(preferred: Locale.preferredLanguages, supported: TranslationLanguages.supported)
        return AppModel(
            library: Library(storage: FileStorage(directory: support)), http: URLSessionFetcher(), speaker: Speaker(),
            autoLanguage: language
        )
    }

    #if DEBUG
    /// Fresh, offline and deterministic: canned dictionary answers
    /// and translations. With `offline`, every request fails and translation throws,
    /// as on a device without internet. The speaker records instead of speaking.
    /// `language` is saved as the translation language; nothing is picked from the device.
    private static func uiTesting(offline: Bool, language: String?, due: Bool) -> AppModel {
        // With -ui-testing-folder=<UUID> a second launch finds the files of the first.
        let folder = UITestMode.folder ?? UUID()
        let dir = FileManager.default.temporaryDirectory.appending(path: folder.uuidString, directoryHint: .isDirectory)
        let http = ClosureFetcher { url in
            if offline { throw NetworkError("The Internet connection appears to be offline.") }
            guard url.contains("dictionaryapi.dev") else { return HttpResponse(status: 404, text: "") }
            // With -ui-testing-slow-dictionary its answer comes after the card took its height.
            if UITestMode.arguments.contains("-ui-testing-slow-dictionary") { try await Task.sleep(for: .seconds(15)) }
            let word = url.split(separator: "/").last.map(String.init) ?? ""
            let definition = fakeDefinitions[word] ?? "Definition of \(word)."
            let meaning = #"{"partOfSpeech": "noun", "definitions": [{"definition": "\#(definition)"}]}"#
            let json = #"[{"word": "\#(word)", "phonetic": "/test/", "meanings": [\#(meaning)]}]"#
            return HttpResponse(status: 200, text: json)
        }
        let translator: @Sendable (String) throws -> String
        if offline {
            translator = { _ in throw NetworkError("Translation unavailable offline") }
        } else {
            translator = { text in "ES: \(text)" }
        }
        let speaker = Speaker()
        let storage = FileStorage(directory: dir)
        if UITestMode.arguments.contains("-ui-testing-own-books") { Library.storeOwnBooksForUITests(in: storage) }
        if UITestMode.arguments.contains("-ui-testing-locked-words") {
            // A learner who used the app before: with a file locked, a library without stories gets none (`addNewStories`).
            let earlier = Library(storage: storage)
            earlier.load()
            earlier.addNewStories(text: Self.storyText)
        }
        for name in ["books", "words"] where UITestMode.arguments.contains("-ui-testing-locked-\(name)") {
            // A folder at the file's name: it is there and can't be read.
            try? FileManager.default.createDirectory(at: dir.appending(path: "\(name).json"), withIntermediateDirectories: true)
        }
        let library = Library(storage: storage)
        let model = AppModel(library: library, http: http, speaker: speaker, autoLanguage: nil, fakeTranslator: translator)
        speaker.record = { [weak model] text in model?.recordSpoken(text) }
        if let language { library.updateSettings { $0.targetLanguage = language } }
        if due {
            let sentence = "Tom lives in a small house by the sea."
            library.saveWord(
                "sea", learned: false, translation: offline ? nil : "ES: sea", translationLanguage: "es",
                context: sentence, contextTranslation: offline ? nil : "ES: \(sentence)", source: "The Red Boat"
            )
            // "Again" makes it due now.
            library.answerReview("sea", correct: false)
        }
        library.seedForUITests(ProcessInfo.processInfo.arguments, offline: offline)
        return model
    }

    /// Definitions that show how the card handles long text: "sand" takes several lines,
    /// "waves" is over 500 characters, so the card cuts it and says it is shortened.
    nonisolated private static let fakeDefinitions: [String: String] = [
        "sand": "Rock that has broken down into very small grains, found on beaches, in deserts and at the bottom of "
            + "rivers and seas; it is used to make glass and concrete, and children build castles with it.",
        "waves": String(repeating: "A moving ridge of water on the surface of the sea or a lake, raised by the wind. ", count: 8),
    ]
    #endif

    /// The text of one of the app's own stories, from the app's bundle.
    private static func storyText(_ story: ShelfStory) -> String? {
        guard let url = Bundle.main.url(forResource: story.resource, withExtension: "txt") else { return nil }
        return try? String(contentsOf: url, encoding: .utf8)
    }

    /// The senses of a bundled story's copy in the library (SPEC S19), read strictly against the book's own
    /// paragraphs; nil for any other book, and when the file is missing, too large or refused.
    func storySenses(for book: Book, paragraphs: [String]) -> StorySenses? {
        guard let entry = BundledStory.shelfStory(for: book), entry.hasSenses,
              let url = Bundle.main.url(forResource: "\(entry.resource).senses", withExtension: "json"),
              let handle = try? FileHandle(forReadingFrom: url) else { return nil }
        defer { try? handle.close() }
        // One byte past the cap is enough to know the file is too large.
        guard let data = try? handle.read(upToCount: StorySenses.maxBytes + 1) else { return nil }
        // Only for the text the file was made for: a book with the story's title and author but other text gets none.
        guard let textURL = Bundle.main.url(forResource: entry.resource, withExtension: "txt"),
              let bundledText = try? String(contentsOf: textURL, encoding: .utf8) else { return nil }
        return StorySenses.load(data, story: entry.resource, paragraphs: paragraphs, bundledText: bundledText)
    }

    /// Puts a story the learner removed back in the library, at their place in it.
    func restoreStory(_ story: ShelfStory) -> Book? {
        library.restoreStory(story) { Self.storyText(story) }
    }

    /// The words of `text` (`words`: its `wordRanges`) that are forms of words being learned,
    /// read in their sentences, in one pass over the paragraph.
    func learningRanges(_ text: String, _ words: [WordRange]) -> Set<WordRange> {
        library.learningRanges(text, words)
    }

    /// The saved choice, else the one picked from the device; nil means ask on the word card.
    var targetLanguage: String? { state.settings.targetLanguage ?? autoLanguage }

    /// Saves the translation language and translates the saved words into it.
    func setTargetLanguage(_ code: String) {
        library.updateSettings { $0.targetLanguage = code }
        translateMissing()
    }

    /// Languages Apple Translation can translate English into.
    static let translationLanguages = TranslationLanguages.supported

    /// The language's name in that language: "Español", "Português", "中文".
    static func languageName(_ code: String) -> String {
        let locale = Locale(identifier: code)
        let language = locale.language.languageCode?.identifier ?? code
        return locale.localizedString(forLanguageCode: language)?.capitalized(with: locale) ?? code
    }

    /// `languageName`, marked as being in that language so VoiceOver reads it with the right voice.
    static func languageLabel(_ code: String) -> AttributedString {
        var label = AttributedString(languageName(code))
        label.languageIdentifier = code
        return label
    }

    // MARK: Translations that arrive after saving

    /// Translates, on the device, saved words with no translation or one in another
    /// language (just saved, saved offline, or the language changed). UI tests use
    /// the fake translator; otherwise `TranslationWorker` runs `translatePending`.
    func translateMissing() {
        guard let target = targetLanguage else { return }
        library.fillTableTranslations(target)
        library.clearUntranslatableStoryMeanings(target)
        let words = library.wordsNeedingTranslation(target)
        let contexts = library.contextsNeedingTranslation(target)
        let meanings = library.meaningsNeedingTranslation(target)
        guard !words.isEmpty || !contexts.isEmpty || !meanings.isEmpty else { return }
        if let fakeTranslator {
            for word in words {
                guard let source = ReadingTranslation.source(for: word) else { continue }
                guard let text = try? fakeTranslator(source) else { return }
                library.setTranslation(word.word, Self.cleaned(text, sense: word.sense, target), language: target, sense: word.sense)
            }
            for word in contexts {
                guard let text = try? fakeTranslator(word.context) else { return }
                library.setContextTranslation(word.word, text, language: target, sense: word.sense)
            }
            for meaning in meanings {
                guard let text = try? fakeTranslator(meaning.label) else { return }
                library.setMeaning(meaning.id, index: meaning.index, text: text, language: target)
            }
            return
        }
        let language = Locale.Language(identifier: target)
        if workerConfiguration?.target == language {
            workerConfiguration?.invalidate()
        } else {
            workerConfiguration = TranslationSession.Configuration(source: Locale.Language(identifier: "en"), target: language)
        }
    }

    /// A word's translation without the article or "to" that came from translating its sense
    /// as "the …" or "to …".
    private static func cleaned(_ text: String, sense: String?, _ language: String) -> String {
        sense == nil ? text : ReadingTranslation.cleaned(text, noun: sense == Sense.noun, language: language)
    }

    /// Called by `TranslationWorker` with a session for `workerConfiguration`.
    /// Failures leave the words as they are; they are tried again the next time.
    func translatePending(using session: TranslationSession) async {
        guard let target = targetLanguage else { return }
        let language = Locale.Language(identifier: target)
        let words = Dictionary(library.wordsNeedingTranslation(target).map { ($0.id, $0) }) { first, _ in first }
        let contexts = Dictionary(library.contextsNeedingTranslation(target).map { ($0.id, $0) }) { first, _ in first }
        let meanings = library.meaningsNeedingTranslation(target)
        guard workerConfiguration?.target == language, !words.isEmpty || !contexts.isEmpty || !meanings.isEmpty else { return }
        // Only with the language already on the device: in the background the app
        // doesn't ask to download it (the word card does).
        let status = await LanguageAvailability().status(from: Locale.Language(identifier: "en"), to: language)
        guard status == .installed else { return }
        // A saved sentence and a reading are told apart from the word by a prefix on the identifier.
        let wordRequests = words.values.compactMap { word -> TranslationSession.Request? in
            guard let source = ReadingTranslation.source(for: word) else { return nil }
            return TranslationSession.Request(sourceText: source, clientIdentifier: "word:\(word.id)")
        }
        let requests = wordRequests
            + contexts.values.map { TranslationSession.Request(sourceText: $0.context, clientIdentifier: "context:\($0.id)") }
            + meanings.enumerated().map { TranslationSession.Request(sourceText: $1.label, clientIdentifier: "meaning:\($0)") }
        guard let responses = try? await session.translations(from: requests) else { return }
        for response in responses {
            guard let id = response.clientIdentifier else { continue }
            if id.hasPrefix("context:"), let word = contexts[String(id.dropFirst("context:".count))] {
                library.setContextTranslation(word.word, response.targetText, language: target, sense: word.sense)
            } else if id.hasPrefix("word:"), let word = words[String(id.dropFirst("word:".count))] {
                let text = Self.cleaned(response.targetText, sense: word.sense, target)
                library.setTranslation(word.word, text, language: target, sense: word.sense)
            } else if id.hasPrefix("meaning:"), let index = Int(id.dropFirst("meaning:".count)), meanings.indices.contains(index) {
                library.setMeaning(meanings[index].id, index: meanings[index].index, text: response.targetText, language: target)
            }
        }
    }
}

/// Gives `AppModel` a translation session whenever `workerConfiguration` changes, so saved
/// words get their missing translations on the device: iOS 18 only hands out a
/// `TranslationSession` to a view's `.translationTask`. Applied once, at the root.
struct TranslationWorker: ViewModifier {
    @Environment(AppModel.self) private var model

    func body(content: Content) -> some View {
        content.translationTask(model.workerConfiguration) { session in
            await model.translatePending(using: session)
        }
    }
}

#if DEBUG
/// UI tests only: XCUITest can't hear the speaker, so the last spoken text is
/// rendered here, practically invisible, for tests to read by identifier.
/// Not hidden from accessibility, or XCUITest couldn't read it either.
private struct LastSpokenProbe: View {
    @Environment(AppModel.self) private var model

    var body: some View {
        if let spoken = model.lastSpoken {
            Text(spoken)
                .frame(width: 1, height: 1)
                .opacity(0.01)
                .allowsHitTesting(false)
                .accessibilityIdentifier("ui-test-last-spoken")
            // Everything spoken so far, one text per line.
            Text(model.spokenLog.joined(separator: "\n"))
                .frame(width: 1, height: 1)
                .opacity(0.01)
                .allowsHitTesting(false)
                .accessibilityIdentifier("ui-test-spoken-log")
        }
    }
}
#endif

/// The app's tabs, in order.
enum AppTab: Hashable { case library, words, grammar, settings }
