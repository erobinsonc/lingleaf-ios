import Foundation

public struct Settings: Codable, Equatable, Sendable {
    public var dailyGoalMinutes = 10
    public var fontSize = 20.0
    /// AVSpeechUtterance rate (0…1, 0.5 is normal).
    public var speechRate = 0.45
    public var targetLanguage: String?
    /// The language of the Grammar rule text (SPEC S21): true "Español", false "English"; nil until the learner
    /// chooses (then `GrammarLanguage.effective` decides) and never nil again after a choice.
    public var grammarInSpanish: Bool?
    /// The level chosen for "Our stories" in the Library (SPEC S13); nil shows every level.
    public var storyLevel: String?

    public init() {}

    /// Within the ranges Settings offers: a restored or edited settings file can't make the
    /// streak count forever (a goal of 0) or the reader unreadable.
    public func bounded() -> Settings {
        var settings = self
        settings.dailyGoalMinutes = min(max(dailyGoalMinutes, 5), 60)
        settings.targetLanguage = targetLanguage.flatMap(TranslationLanguages.bounded)
        settings.fontSize = fontSize.isFinite ? min(max(fontSize, 14), 34) : Settings().fontSize
        settings.speechRate = speechRate.isFinite ? min(max(speechRate, 0.3), 0.6) : Settings().speechRate
        settings.storyLevel = storyLevel.flatMap { BundledStory.levels.contains($0) ? $0 : nil }
        return settings
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = Settings()
        dailyGoalMinutes = try c.decodeIfPresent(Int.self, forKey: .dailyGoalMinutes) ?? defaults.dailyGoalMinutes
        fontSize = try c.decodeIfPresent(Double.self, forKey: .fontSize) ?? defaults.fontSize
        speechRate = try c.decodeIfPresent(Double.self, forKey: .speechRate) ?? defaults.speechRate
        targetLanguage = try c.decodeIfPresent(String.self, forKey: .targetLanguage)
        // Only a real boolean counts: a number, a string or null reads as absent (the settings file stays readable).
        grammarInSpanish = try? c.decode(Bool.self, forKey: .grammarInSpanish)
        storyLevel = try? c.decode(String.self, forKey: .storyLevel)
    }
}

public struct LibraryState: Equatable, Sendable {
    public var books: [Book] = []
    /// The app's own stories the learner removed, with their place in the text (SPEC S9).
    public internal(set) var removedBooks: [Book] = []
    /// The shelf stories (resource names) this install has been given, whether or not it still has them.
    public internal(set) var offeredStories: Set<String> = []
    public var readingLog: [String: Int] = [:]
    public var settings = Settings()
    /// Words corrected to match their sentences, shown on Words until closed (SPEC S18).
    public var corrections: [Correction] = []

    /// Files that were there and could not be read (`Stored.locked`): what they hold is not here, and isn't lost.
    public internal(set) var lockedFiles: Set<String> = []

    /// The books here may not be all of them, nor the removed stories.
    public var booksAreLocked: Bool { !lockedFiles.isDisjoint(with: ["books.json", Library.removedKey, Library.offeredKey]) }
    /// The words here may not be all of them, nor the corrections that Undo needs.
    public var wordsAreLocked: Bool { !lockedFiles.isDisjoint(with: ["words.json", Library.correctionsFile]) }

    /// Today's minutes and the streak may not be the learner's.
    public var readingLogIsLocked: Bool { lockedFiles.contains("reading-log.json") }
    public var settingsAreLocked: Bool { lockedFiles.contains("settings.json") }

    public init() {}

    public var words: [VocabWord] = [] {
        didSet {
            let learning = words.filter { !$0.learned }
            learningWords = Set(learning.map(\.word))
            learningIndex = LearningIndex(learning)
        }
    }

    /// Base forms of words being learned, kept up to date with `words`: the reader asks for
    /// every word it shows, so it must not rebuild the set each time.
    public private(set) var learningWords: Set<String> = []
    /// The words being learned, by form and sense, for the underline.
    public private(set) var learningIndex = LearningIndex()

    /// The saved word spelled `base`: the one without a sense first, else the first saved.
    public func word(_ base: String) -> VocabWord? {
        let key = VocabWord.key(base)
        return words.first { $0.word == key && $0.sense == nil } ?? words.first { $0.word == key }
    }

    /// The saved word spelled `base` with exactly `sense`.
    public func word(_ base: String, sense: String?) -> VocabWord? {
        let id = VocabWord.id(VocabWord.key(base), sense)
        return words.first { $0.id == id }
    }

    /// How Words and Review name `word` (SPEC S4): its spelling, or "to wind" / "the wind" when
    /// another sense of the spelling is saved too, or always for a spelling that is also another
    /// word (a homograph, a base mostly a noun, a verb with a twin). Two verb senses add their first
    /// meaning: "to lie (estar acostado, tumbarse)" / "to lie (mentir)" (the table's in Spanish, else
    /// the first group of the translated one), except `withMeaning` false (Review's prompt).
    public func displayName(_ word: VocabWord, withMeaning: Bool = true) -> String {
        guard let sense = word.sense else { return word.word }
        let others = words.filter { $0.word == word.word && $0.sense != nil && $0.id != word.id }
        // Two senses of one story word are told apart by their meanings: "get (ponerse)" / "get (agarrar)".
        if Sense.isStory(sense) {
            guard withMeaning, !others.isEmpty else { return word.word }
            let first = word.translation.components(separatedBy: " · ").first ?? ""
            let short = first.prefix { $0 != "," && $0 != "(" }.trimmingCharacters(in: .whitespaces)
            return short.isEmpty ? word.word : "\(word.word) (\(short))"
        }
        // "break" (a rest) saved without a sense beside the verb: the verb is "to break".
        let hasPlain = words.contains { $0.word == word.word && $0.sense == nil }
        guard !others.isEmpty || hasPlain || IrregularVerbs.shared.namesItsSense(word.word) else { return word.word }
        if sense == Sense.noun { return "the \(word.word)" }
        // Review's prompt names it without its meaning: recall comes first (SPEC S7).
        guard withMeaning, others.contains(where: { $0.sense != Sense.noun }) else { return "to \(word.word)" }
        let translated = word.translation.components(separatedBy: " · ").first?.trimmingCharacters(in: .whitespaces) ?? ""
        let meaning = ReadingTranslation.isSpanish(settings.targetLanguage)
            ? IrregularVerbs.shared.spanishMeaning(of: word.word, sense: sense, all: false)
            : translated.isEmpty ? nil : translated
        return meaning.map { "to \(word.word) (\($0))" } ?? "to \(word.word)"
    }

    /// Whether Review's prompt also shows the saved sentence, without its translation (SPEC S7): the
    /// label alone doesn't tell the sense, because two senses of the spelling are saved or because it
    /// is a verb with a regular twin (lie, hang) saved as the verb or as the twin.
    public func promptShowsSentence(_ word: VocabWord) -> Bool {
        guard let sense = word.sense, !word.context.isEmpty, TextTools.normalize(word.context) != word.word else { return false }
        if words.filter({ $0.word == word.word && $0.sense != nil }).count >= 2 { return true }
        return (sense == Sense.verb || sense == Sense.homonym) && IrregularVerbs.shared.verb(base: word.word)?.homonym != nil
    }

    public var lastOpened: Book? {
        books.filter { $0.lastOpenedAt != nil }.max { $0.lastOpenedAt! < $1.lastOpenedAt! }
    }

    /// The library's copies of the app's own stories at `level` (nil: every level), in the order of the shelf.
    public func stories(level: String?) -> [Book] {
        BundledStory.shelf(level: level).compactMap { BundledStory.libraryCopy(of: $0.title, in: books) }
    }

    /// Whether `book` is the library's only copy of a story of the app: removing it can be undone. Any other book is
    /// deleted for good, also one of two with a story's title and author (`deleteBook` asks this same question).
    public func isOwnStory(_ book: Book) -> Bool {
        BundledStory.shelfStory(for: book) != nil && BundledStory.libraryCopy(of: book.title, in: books)?.id == book.id
            && BundledStory.libraryCopy(of: book.title, in: books.filter { $0.id != book.id }) == nil
    }

    /// The learner's own books, the last opened or added first: every book that is not the library's one copy of a
    /// shelf story, so no book is ever out of sight.
    public var ownBooks: [Book] {
        let stories = Set(stories(level: nil).map(\.id))
        return books.reversed().filter { !stories.contains($0.id) }
            .enumerated()
            .sorted { ($0.element.lastUsedAt, $1.offset) > ($1.element.lastUsedAt, $0.offset) }
            .map(\.element)
    }

    /// The app's own stories the learner removed, in the order of the shelf.
    public var removedStories: [ShelfStory] {
        BundledStory.shelf.filter {
            offeredStories.contains($0.resource) && BundledStory.libraryCopy(of: $0.title, in: books) == nil
        }
    }
}
