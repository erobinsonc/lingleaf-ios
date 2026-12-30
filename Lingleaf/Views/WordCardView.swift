import SwiftUI
import Translation
import LingleafCore

/// The card shown when a word is tapped: pronunciation, translation (with its
/// language), definition, the sentence in context, and I know it / Save word.
struct WordCardView: View {
    /// The least width and height of a control on the card. At half height iOS 26 draws the sheet, and all in it, 16 pt narrower
    /// than the screen: 386/402 on an iPhone 17, 304/320 on a small one with Display Zoom. 47 pt stay at least 44 on screen.
    static let minTarget: CGFloat = 47
    let selection: WordSelection
    let source: String
    /// The sheet is at its full height: iOS 26 then draws it opaque, so the card needs no panel of its own.
    var fullHeight = false
    /// Reads the book aloud from this sentence on; nil hides the button.
    var onReadFromHere: (() -> Void)?
    /// Told the height that fits the whole card (its content, the buttons and the sheet's edge), for a
    /// sheet that opens at the card's own height; nil when nothing needs it.
    var onFittedHeight: ((CGFloat) -> Void)?
    /// Told the height that shows all down to "Read from here", once the sentence's translation is there or will not come.
    var onEssentialsHeight: ((CGFloat) -> Void)?
    /// Called when a button changed the word, just before the card closes, with
    /// the message (and its Undo) the reader shows.
    let onAction: (UndoMessage) -> Void

    @Environment(AppModel.self) var model
    @Environment(\.dismiss) private var dismiss
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @State private var entry: DictionaryEntry?
    @State private var entryLoaded = false
    @State private var lookup: Task<DictionaryEntry?, Never>?
    /// Translations by normalized source text: the tapped form and, when the
    /// dictionary gives a different one, the base form ("animals", "animal").
    @State var translations: [String: String] = [:]
    /// The language `translations` and `sentenceTranslation` are in.
    @State var translatedInto: String?
    @State var sentenceTranslation: String?
    @State private var translationFailed = false
    @State private var configuration: TranslationSession.Configuration?
    /// The reading the learner chose when the sentence doesn't tell (SPEC S3), its dictionary
    /// entry, and each reading's meaning by `ReadingChoice.id`.
    @State var chosen: ReadingChoice?
    @State private var choiceEntry: DictionaryEntry?
    /// The chosen reading's look-up has answered: only then can there be "no definition".
    @State private var choiceLoaded = false
    @State private var choiceMeanings: [String: String] = [:]
    /// What the content and the buttons measure, to tell `onFittedHeight`.
    @State private var contentHeight: CGFloat = 0
    @State private var actionsHeight: CGFloat = 0
    /// Where "Read from here" ends in the content.
    @State private var essentialsEnd: CGFloat = 0
    /// The dictionary had its time to answer: the card takes its height without it, and follows when it does.
    @State private var dictionaryIsLate = false
    /// The verb page opened from the card's line of forms (S24).
    @State var verbPage: IrregularVerb?

    /// The sheet's drag indicator and, on iOS 26, the panel's margin: added to the content's height.
    private static let sheetChrome: CGFloat = 40
    /// What the sheet takes from its own height around the panel on iOS 26: without it the edge would fall too low, through
    /// "Read from here" or a line of the definition.
    private static var sheetMargin: CGFloat { hasGlass ? 16 : 0 }

    /// The dictionary's entry for a story sense's base form, when it has one of the sense's part of speech.
    @State var storyEntry: DictionaryEntry?

    /// Where the translation of a reading ("to leave" → "irse") is kept in `translations`.
    private static let readingKey = "\u{1}reading"

    /// The dictionary's base form ("animal") when it differs from the tapped word ("animals");
    /// when the dictionary can't be reached or has no entry, the irregular-verb table's ("stolen" →
    /// "steal", "she left" → "leave"), never over an entry for the form itself ("a human being");
    /// for a helper or modal verb, its own base form ("do" for "did").
    private var headword: String {
        if let storySense { return storySense.lemma }
        if let function = selection.function { return function.base }
        // Unsure: the tapped word stays the headword, chosen reading or not.
        if isUnsure { return TextTools.key(selection.word) }
        // An expression is shown as the unit ("bound for").
        if let meaningReading, meaningReading.kind == .expression { return meaningReading.base }
        if let base = entry?.word { return base == TextTools.key(selection.word) ? selection.word : base }
        guard entryLoaded, let base = tableBase else { return selection.word }
        return base
    }

    /// How a form that is also another word reads in its sentence ("she left": the verb "leave").
    private var reading: Reading? {
        guard story == nil, selection.function == nil, let range = selection.rangeInSentence else { return nil }
        return IrregularVerbs.shared.resolve(selection.sentence, range)
    }

    /// The irregular-verb table's base form of the tapped word in its sentence, if it has one.
    private var tableBase: String? {
        guard selection.function == nil, story == nil else { return nil }
        guard let range = selection.rangeInSentence else { return IrregularVerbs.shared.formToBase[TextTools.normalize(selection.word)] }
        return IrregularVerbs.shared.base(in: selection.sentence, at: range)
    }

    /// The two readings when the sentence doesn't tell; empty otherwise.
    private var choices: [ReadingChoice] {
        guard story == nil, selection.function == nil, let range = selection.rangeInSentence else { return [] }
        return IrregularVerbs.shared.choices(in: selection.sentence, at: range)
    }

    /// Unsure: the sentence doesn't tell, and there are exactly two readings to choose from.
    private var isUnsure: Bool { choices.count == 2 }

    /// The verb or noun the word is read as, for its meaning (SPEC S3): its sentence's reading,
    /// or a form of the irregular-verb table ("stolen": the verb "steal").
    var meaningReading: Reading? {
        guard selection.function == nil, !isUnsure else { return nil }
        // A name ("Aunt Rose") or an ordinary word ("the lights") is no reading: it is looked up
        // and translated as tapped.
        guard let reading, reading.kind != .unsure, reading.kind != .word, reading.step != .name else { return nil }
        return reading
    }

    /// A noun of tear, lead or wind (`kind` noun): its pronunciation as its sentence proves it.
    private func nounIPA(_ kind: Reading.Kind?) -> String? {
        guard kind == .noun, let range = selection.rangeInSentence else { return nil }
        return IrregularVerbs.shared.nounIPA(in: selection.sentence, at: range)
    }

    /// Each row's meaning, told apart when both read the same ("mentir (recline)").
    private var rowMeanings: [String: String] {
        let told = IrregularVerbs.shared.distinguished(choices, choices.map { choiceMeanings[$0.id] })
        var out: [String: String] = [:]
        for (choice, meaning) in zip(choices, told) { out[choice.id] = meaning }
        return out
    }

    /// The sense a certain reading saves with (SPEC S4); nil for a word that isn't a homograph.
    private var certainSense: String? {
        reading.flatMap { IrregularVerbs.shared.sense(of: $0) }
    }

    /// What Listen says (SPEC S6): the headword, then the word as in the text when it differs, each
    /// respelled for its proven slot; unsure, the tapped form in each reading (or the chosen one).
    /// A helper or modal verb: how its verb group sounds ("didn't go", not "do").
    private var spokenHeadwordAloud: String {
        if let storySense { return storySense.lemma }
        if selection.function != nil { return selection.chunk ?? selection.word }
        guard let range = selection.rangeInSentence else { return headword }
        return IrregularVerbs.shared.listenText(headword: headword, in: selection.sentence, at: range, chosen: chosen)
    }

    /// The IPA under the headword: unsure, only once a reading is chosen, the tapped form's in it;
    /// a verb's from the table when the table has its slot ("read": /riːd/), else the dictionary's.
    private var phonetic: String? {
        if let storySense { return storySense.displayIPA }
        guard selection.function == nil else { return nil }
        let table = IrregularVerbs.shared
        let kind = isUnsure ? chosen?.kind : meaningReading?.kind
        // A noun of tear, lead or wind: only the pronunciation its sentence proves, never the dictionary's guess.
        if kind == .noun, table.hasNounIPA(selection.word) { return nounIPA(kind).map { "/\($0)/" } }
        if isUnsure {
            guard let chosen else { return nil }
            // The regular twin: the base's IPA from the table (lie /laɪ/).
            if chosen.kind == .homonym { return table.baseIPA(chosen.base) }
            if chosen.kind != .noun, let ipa = table.ipa(of: selection.word, verb: chosen.base) { return ipa }
            return TextTools.normalize(selection.word) == chosen.base ? choiceEntry?.phonetic : nil
        }
        if let reading = meaningReading, reading.isVerb, TextTools.normalize(headword) == reading.base,
           let ipa = table.baseIPA(reading.base) {
            return ipa
        }
        return entry?.phonetic
    }

    /// The definition shown: unsure, only that of the chosen reading.
    private var shownEntry: DictionaryEntry? { isUnsure ? choiceEntry : entry }

    /// The headword as a screen reader says it: "he had or he would", not "slash".
    private var spokenHeadword: String {
        let parts = headword.components(separatedBy: " / ")
        guard parts.count == 2 else { return headword }
        return String(localized: "\(parts[0]) or \(parts[1])")
    }

    /// The base form's translation, else the tapped form's while the base form's is on its way.
    /// A helper or modal verb means little alone ("did" → "hizo"): its verb group's translation.
    private var translation: String? {
        if let story { return storyTranslation(story) }
        if selection.function != nil { return selection.chunk.flatMap { translations[TextTools.normalize($0)] } }
        if isUnsure { return chosen.flatMap { rowMeanings[$0.id] } }
        if meaningReading != nil { return translations[Self.readingKey] }
        return translations[TextTools.normalize(headword)] ?? translations[TextTools.normalize(selection.word)]
    }

    /// What Save stores: the word's base form, or a helper or modal verb's verb group (the
    /// whole sentence when it has none, so there's always something to recall and translate).
    private var savedKey: String {
        if isUnsure { return chosen?.base ?? TextTools.key(selection.word) }
        // A story sense saves its base form or group ("go red"), with the sense's meaning.
        if let storySense { return TextTools.key(storySense.lemma) }
        // A certain reading saves its base, whatever headword the dictionary gave.
        if let meaningReading { return meaningReading.base }
        guard selection.function != nil else { return headword }
        return selection.chunk ?? selection.sentence
    }

    /// The sense Save stores (SPEC S4): the chosen or certain reading's; unsure with nothing
    /// chosen, none (the tapped form with both readings).
    private var savedSense: String? {
        if selection.function != nil { return nil }
        // A story's own sense: "get" saved from two senses is two entries (SPEC S19).
        if let story { return Sense.story(story.id) }
        if isUnsure { return chosen?.sense }
        return certainSense
    }

    /// The word this card saves, as Words has it. A verb group and a form with both readings are only themselves.
    private var savedRecord: VocabWord? {
        if selection.function != nil || (isUnsure && chosen == nil) { return model.state.word(savedKey, sense: nil) }
        let mayBeVerb = selection.rangeInSentence.map { IrregularVerbs.shared.mayBeVerb(in: selection.sentence, at: $0) } ?? false
        return model.state.saved(savedKey, sense: savedSense, mayBeVerb: mayBeVerb)
    }

    /// How messages name what was saved: "did not go"; without a verb group, the start of the sentence.
    private var savedName: String {
        if let storySense { return storySense.lemma }
        if isUnsure { return chosen?.base ?? TextTools.key(selection.word) }
        if let meaningReading { return meaningReading.base }
        guard selection.function != nil else { return headword }
        if let chunk = selection.chunk { return chunk }
        return selection.sentence.count > 30 ? String(selection.sentence.prefix(30)) + "…" : selection.sentence
    }

    /// What the card translates as "the word": the tapped word, or a helper or modal verb's
    /// verb group (nil when it has none: the sentence's translation explains it).
    private var wordSource: String? {
        if let story { return isSpanish ? nil : story.translationSource }
        return selection.function == nil ? selection.word : selection.chunk
    }

    /// One order for both variants: the word and its IPA, its translation and the language, the
    /// sentence with its translation and Read from here, the two readings (a word whose sentence
    /// doesn't tell), then the definition (SPEC S3).
    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(spacing: 10) {
                    header
                    translationView
                    Divider()
                    contextView(readFromHere: true)
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named(Self.contentSpace)).maxY } action: { end in
                            essentialsEnd = end
                            reportEssentialsHeight()
                        }
                    if isUnsure { readingsView }
                    // A word whose sentence doesn't tell shows a definition only for the reading chosen.
                    if !isUnsure || chosen != nil { definitionView }
                }
                .padding(.horizontal, 24)
                .padding(.top, 16)
                .padding(.bottom, 12)
                .coordinateSpace(.named(Self.contentSpace))
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                    contentHeight = height
                    reportFittedHeight()
                }
            }
            // The definition may be below the edge: the indicator shows that there is more.
            .scrollIndicatorsFlash(onAppear: true)
            // A name or a word from another language is not offered to save: it would mark the common word
            // it is spelled like ("Long" in "Mr. Long") in every book.
            if storyAllowsSave {
                actions
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                        actionsHeight = height
                        reportFittedHeight()
                        reportEssentialsHeight()
                    }
            }
        }
        // iOS 26: the sheet stays system glass at its edge, but the content sits on one opaque
        // panel so the book never shows through the text (glass is for controls, not content).
        // A UIKit colour on purpose: inside a glass sheet `.background` resolves to the glass.
        // Only at half height: at full height the sheet is opaque and a panel would frame a card in a card.
        .modifier(ContentPanel(enabled: !fullHeight))
        .translationTask(configuration) { session in
            await translate(using: session)
        }
        .task { await load() }
        .task {
            try? await Task.sleep(for: .seconds(1.5))
            dictionaryIsLate = true
        }
        // A chosen reading brings its own dictionary entry: definition and IPA (SPEC S3).
        .task(id: chosen) {
            guard let chosen else { return }
            choiceEntry = nil
            choiceLoaded = false
            choiceEntry = await model.dictionary.lookup(selection.word, reading: chosen.reading, nounIPA: nounIPA(chosen.kind))
            choiceLoaded = true
        }
        // An answer that brings nothing changes no size; one that does is measured again, and the sheet follows.
        .onChange(of: essentialsAreSettled) { _, _ in reportEssentialsHeight() }
        // A language chosen on this card (or changed with its menu) translates in place.
        .onChange(of: model.targetLanguage) { _, _ in
            startTranslation()
        }
        .sheet(item: $verbPage) { VerbPageSheet(verb: $0, origin: verbOrigin) }
        // Inside the sheet: an alert from under it would not show.
        .noVoiceAlert(model.speaker)
    }

    /// The sentence doesn't tell (SPEC S3): the guide line and the two readings, none chosen.
    private var readingsView: some View {
        ReadingChoicesView(
            choices: choices, chosen: $chosen, meanings: shownRowMeanings, language: translatedInto,
            translating: translatedInto != nil && !translationFailed,
            // The sentence's translation can tell only when it shows or is on its way.
            sentenceTells: model.targetLanguage != nil && !translationFailed
        )
        .padding(.top, 4)
    }

    /// The rows' meanings; offline, a row with its meaning beside one without would point at the first,
    /// so none shows (SPEC S3).
    private var shownRowMeanings: [String: String] {
        let meanings = rowMeanings
        if translationFailed, choices.contains(where: { meanings[$0.id]?.isEmpty ?? true }) { return [:] }
        return meanings
    }

    private static let contentSpace = "word-card-content"

    /// The sentence has its translation, or none is coming; and the word its IPA, unless the dictionary is late.
    private var essentialsAreSettled: Bool {
        (sentenceTranslation != nil || translationFailed || model.targetLanguage == nil) && (entryLoaded || dictionaryIsLate)
    }

    private func reportEssentialsHeight() {
        guard essentialsAreSettled, essentialsEnd > 0, actionsHeight > 0 || !storyAllowsSave else { return }
        onEssentialsHeight?(essentialsEnd + 10 + (storyAllowsSave ? actionsHeight : 0) + Self.sheetMargin)
    }

    private func reportFittedHeight() {
        guard contentHeight > 0, actionsHeight > 0 else { return }
        onFittedHeight?(contentHeight + actionsHeight + Self.sheetChrome)
    }

    /// The note of a helper or modal verb, else the dictionary's definition.
    @ViewBuilder
    private var definitionView: some View {
        if story != nil {
            storyDefinition
        } else if let function = selection.function {
            Text(function.note(form: selection.word))
                .font(.footnote)
                .foregroundStyle(Brand.secondaryText)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        } else if let entry = shownEntry, let definition = entry.definition {
            definitionText(entry, definition)
        } else if isUnsure ? choiceLoaded : entryLoaded, meaningReading?.kind != .expression {
            // Never while the look-up runs: only once it has answered. An expression ("bound for")
            // has its meaning without one.
            Text("No definition available.").font(.footnote).foregroundStyle(Brand.secondaryText)
        }
    }

    /// The definition with its source at the end of the paragraph (Wiktionary's CC BY-SA asks for
    /// credit and to say when the text was shortened). One Text, so VoiceOver reads it as one
    /// static text; `.accessibilityElement(children:)` would make it a generic element, which the
    /// accessibility audit then measures as a (too small) control.
    func definitionText(_ entry: DictionaryEntry, _ definition: String) -> some View {
        let source = Text(Credits.definitionSource(shortened: entry.definitionTruncated)).font(.caption)
        let partOfSpeech = entry.partOfSpeech ?? ""
        // "To walk." + ". Source" would read "walk.. Source": the label adds its own full stop.
        let spoken = String(definition.reversed().drop { $0 == "." || $0.isWhitespace }.reversed())
        // A definition the app cut ends with "…", before ", shortened".
        let shown = entry.definitionTruncated ? definition + "…" : definition
        // Unsure, the chosen reading's definition lines up with its rows; else centred under the headword.
        return ExpandableText(
            text: Text("\(Text(partOfSpeech).italic()) · \(shown) \(source)"),
            spoken: partOfSpeech.isEmpty
                ? Text("\(spoken). Source: Wiktionary.")
                : Text("\(partOfSpeech): \(spoken). Source: Wiktionary."),
            alignment: isUnsure ? .leading : .center,
            fillsWidth: isUnsure
        )
    }

    private var header: some View {
        VStack(spacing: 4) {
            HStack(spacing: 10) {
                Button {
                    model.speaker.speak(spokenHeadwordAloud, rate: model.state.settings.speechRate, ipa: spokenIPA)
                } label: {
                    Label("Listen", systemImage: "speaker.wave.2.circle.fill")
                        .labelStyle(.iconOnly)
                        .font(.largeTitle)
                        .frame(minWidth: Self.minTarget, minHeight: Self.minTarget)
                        .contentShape(Rectangle())
                }
                Text(headword).font(.largeTitle.weight(.semibold))
                    .accessibilityLabel(Text(spokenHeadword))
                    .accessibilityAddTraits(.isHeader)
            }
            if let phonetic {
                // A story's IPA is for the eye: Listen says the word.
                Text(phonetic).font(.title3).foregroundStyle(Brand.secondaryText).accessibilityHidden(story != nil)
            }
            // A helper or modal verb shows its form in the verb group just below.
            // The line of an irregular verb's forms marks the tapped one itself.
            if verbLink == nil, selection.function == nil, TextTools.key(headword) != TextTools.key(selection.word), !storyShowsTheWord {
                Text("In the text: \(selection.word)").font(.caption).foregroundStyle(Brand.secondaryText)
            }
            if let link = verbLink { verbLinkButton(link) }
            if let label = selection.function?.kind.label {
                Text(label).font(.subheadline.weight(.semibold)).foregroundStyle(Brand.secondaryText)
            }
            if let storyLabel {
                storyLabel.font(.caption).foregroundStyle(Brand.secondaryText)
            }
        }
    }

    // MARK: Translation

    @ViewBuilder
    private var translationView: some View {
        if let target = model.targetLanguage {
            VStack(spacing: 4) {
                // The verb group it belongs to, then its translation; not when it is just the
                // tapped word ("That's"), which the headword and note already explain.
                if let chunk = selection.chunk, chunk != selection.word {
                    Text(verbatim: chunk).font(.headline).multilineTextAlignment(.center)
                }
                // On one line while both fit, so "Read from here" stays in view at half height (SPEC S3). The language button is
                // one view whatever stands beside it: it keeps the focus, and its menu open, when the translation arrives.
                FlowLayout(spacing: 8) {
                    translationSlot
                    // A name has no meaning to translate: no language button either.
                    if !storyHasNoMeaning { LanguageMenu(current: target) }
                }
                if let line = storyGroupLine {
                    Text(verbatim: line).font(.callout).foregroundStyle(Brand.secondaryText).multilineTextAlignment(.center)
                        .accessibilityLabel(Text("Group: \(line)"))
                }
            }
        } else {
            LanguageChooser()
        }
    }

    /// The translation, or what stands in its place: nothing, why there is none, or that it is on its way.
    @ViewBuilder
    private var translationSlot: some View {
        if let translation {
            Text(translation).font(.title2).multilineTextAlignment(.center)
        } else if isUnsure && chosen == nil && !translationFailed {
            // Nothing to translate until a reading is chosen: the rows below carry the meanings.
            EmptyView()
        } else if wordSource == nil {
            EmptyView()
        } else if translationFailed {
            Text("Translation unavailable. Connect to the internet once to download the language.")
                .font(.footnote)
                .foregroundStyle(Brand.secondaryText)
                .multilineTextAlignment(.center)
        } else {
            ProgressView().accessibilityLabel(Text("Translating…"))
        }
    }

    private func contextView(readFromHere: Bool) -> some View {
        HStack(alignment: .top) {
            // No gap above "Read from here": its own height already leaves air around the text.
            VStack(alignment: .leading, spacing: 0) {
                VStack(alignment: .leading, spacing: 6) {
                    Text(markedSentence).font(readingFont(size: 17)).italic()
                        .fixedSize(horizontal: false, vertical: true)
                    if let sentenceTranslation {
                        Text(sentenceTranslation).font(.callout).foregroundStyle(Brand.secondaryText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                if readFromHere { readFromHereButton }
            }
            Spacer(minLength: 8)
            Button {
                model.speaker.speak(selection.sentence, rate: model.state.settings.speechRate)
            } label: {
                Label("Listen to the sentence", systemImage: "speaker.wave.1")
                    .labelStyle(.iconOnly)
                    .frame(minWidth: Self.minTarget, minHeight: Self.minTarget)
                    .contentShape(Rectangle())
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// Back to an earlier point, or on from this one (SPEC S6).
    @ViewBuilder
    private var readFromHereButton: some View {
        if let onReadFromHere {
            Button {
                dismiss()
                onReadFromHere()
            } label: {
                Label("Read from here", systemImage: "play.fill")
                    .font(.callout.weight(.semibold))
                    .frame(minHeight: Self.minTarget)
                    .contentShape(Rectangle())
            }
            .tint(.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    /// The sentence with the tapped word in bold and underlined, so it's clear which one it is.
    private var markedSentence: AttributedString {
        var text = AttributedString(selection.sentence)
        func attributed(_ range: WordRange?) -> Range<AttributedString.Index>? {
            guard let range, let stringRange = Range(range.nsRange, in: selection.sentence) else { return nil }
            return Range(stringRange, in: text)
        }
        // A helper or modal verb: the whole verb group underlined, the tapped word in bold.
        // A story sense's group of words, the same.
        if let underlined = attributed(selection.function?.chunk ?? selection.groupInSentence ?? selection.rangeInSentence) {
            text[underlined].underlineStyle = Text.LineStyle.single
        }
        if let marked = attributed(selection.rangeInSentence) {
            text[marked].inlinePresentationIntent = .stronglyEmphasized
            text[marked].accessibilityTextCustom = [String(localized: "Selected")]
        }
        return text
    }

    // MARK: Actions

    /// [I know it] [Save word]; the button matching the saved state is checked
    /// and tapping it removes the word. At accessibility sizes one above the other, full width,
    /// in the same order.
    private var actions: some View {
        let saved = savedRecord
        let known = saved?.learned == true
        let learning = saved?.learned == false
        let layout = dynamicTypeSize.isAccessibilitySize ? AnyLayout(VStackLayout(spacing: 8)) : AnyLayout(HStackLayout(spacing: 12))
        return layout {
            if known {
                WordActionButton("I know it", checked: true, primary: false) { remove() }
            } else {
                WordActionButton("I know it", checked: false, primary: false) { save(learned: true) }
            }
            if learning {
                WordActionButton("Saved", checked: true, primary: true) { remove() }
            } else {
                WordActionButton("Save word", checked: false, primary: true) { save(learned: false) }
            }
        }
        // Equal heights when one label wraps (e.g. "Guardar palabra" in Spanish).
        .fixedSize(horizontal: false, vertical: true)
        .padding(16)
    }

    private func save(learned: Bool) {
        // A name or a word from another language is never saved (and no notice says it was).
        guard Library.canSave(storyKind: story?.sense.kind) else { return }
        let word = savedKey
        let before = model.state.words
        let unsureForm = isUnsure && chosen == nil
        // Without a verb group, the sentence is what's saved: its translation goes with it.
        let translation: String? = if selection.function == nil {
            unsureForm ? joinedMeanings : self.translation
        } else {
            selection.chunk == nil ? sentenceTranslation : self.translation
        }
        let range = selection.function == nil ? selection.rangeInSentence : nil
        model.library.saveWord(
            word,
            learned: learned,
            translation: translation,
            translationLanguage: translatedInto,
            phonetic: phonetic,
            context: selection.sentence,
            contextTranslation: sentenceTranslation,
            source: source,
            kind: selection.function?.kind,
            base: selection.function?.base,
            sense: savedSense,
            form: range == nil ? nil : selection.word,
            formRange: range,
            meanings: unsureForm ? savedMeanings : nil,
            story: selection.storyID,
            groupRange: story == nil ? nil : selection.groupInSentence,
            translationSource: story?.translationSource,
            storyKind: story?.sense.kind
        )
        // Saving never waits: a translation still on its way is done by TranslationWorker.
        if translation == nil { model.translateMissing() }
        if learned {
            finish(String(localized: "“\(savedName)” marked as known"), before: before)
        } else {
            finish(String(localized: "“\(savedName)” saved to Words"), before: before)
        }
    }

    /// Both readings as the card shows them, for a word saved unsure.
    private var savedMeanings: [SavedMeaning] {
        choices.map { choice in
            let text = rowMeanings[choice.id] ?? ""
            return SavedMeaning(label: choice.label, sense: choice.sense, base: choice.base, text: text,
                                language: text.isEmpty ? nil : translatedInto)
        }
    }

    /// "irse, salir · izquierda" once both meanings are there.
    private var joinedMeanings: String? {
        let meanings = rowMeanings
        let texts = choices.compactMap { meanings[$0.id] }.filter { !$0.isEmpty }
        return texts.count == choices.count ? texts.joined(separator: " · ") : nil
    }

    /// Tapping a checked button: the word leaves Words (Undo puts it back as it was).
    private func remove() {
        let before = model.state.words
        let saved = savedRecord
        model.library.deleteWord(saved?.word ?? TextTools.key(savedKey), sense: saved?.sense)
        finish(String(localized: "“\(savedName)” removed from Words"), before: before)
    }

    /// Undo puts back only what this change touched: the word as it was, and a word saved unsure
    /// that a reading replaced; a word saved or translated since stays.
    private func finish(_ text: String, before: [VocabWord]) {
        let library = model.library
        let after = library.state.words
        onAction(UndoMessage(text: text, seconds: UndoMessage.saveSeconds) {
            library.undoChange(before: before, after: after)
        })
        dismiss()
    }

    // MARK: Loading

    /// The dictionary lookup and the translation start together. Unsure, the dictionary waits for
    /// a reading to be chosen: nothing is guessed.
    private func load() async {
        let dictionary = model.dictionary
        let word = selection.word
        let reading = meaningReading
        let ipa = nounIPA(reading?.kind)
        // A helper or modal verb needs no dictionary: its definition and IPA would be the
        // base form's ("do"), not what the learner sees ("didn't go").
        let skip = selection.function != nil || isUnsure || story != nil
        let task = Task { () -> DictionaryEntry? in
            if skip { return nil }
            return await dictionary.lookup(word, reading: reading, nounIPA: ipa)
        }
        lookup = task
        startTranslation()
        if let story, let partOfSpeech = story.sense.definitionPartOfSpeech {
            storyEntry = await dictionary.lookup(base: story.sense.lemma, partOfSpeech: partOfSpeech)
        }
        entry = await task.value
        entryLoaded = true
        // The base form needs its own translation ("animals" → "animal"); a reading has its own.
        if selection.function == nil, story == nil, meaningReading == nil, !isUnsure, headword != selection.word,
           let fake = model.fakeTranslator, translatedInto != nil, !translationFailed {
            translations[TextTools.normalize(headword)] = try? fake(headword)
        }
    }

    /// What to translate for a reading's meaning (its sense's English query: "to leave", "to lie
    /// down", "the left", "heading for"), or nil when the table already has it in the target
    /// language (Spanish), which is then filled in.
    private func readingSource(
        kind: Reading.Kind, base: String, form: String? = nil, target: String, all: Bool
    ) -> (text: String?, direct: String?) {
        let table = IrregularVerbs.shared
        if ReadingTranslation.isSpanish(target), let spanish = table.tableMeaning(kind, base: base, form: form, first: !all) {
            return (nil, spanish)
        }
        return (table.query(kind, base: base), nil)
    }

    /// The texts to translate, by identifier: the word (or its reading), each unsure reading, and
    /// what the table fills in directly.
    private func pendingTexts(_ target: String) -> [String: String] {
        var texts: [String: String] = [:]
        if let reading = meaningReading {
            let source = readingSource(kind: reading.kind, base: reading.base, target: target, all: true)
            if let direct = source.direct { translations[Self.readingKey] = direct }
            if let text = source.text { texts["reading"] = text }
        } else if !isUnsure, let wordSource {
            texts["word"] = wordSource
        }
        for choice in choices {
            let source = readingSource(kind: choice.kind, base: choice.base, form: choice.form, target: target, all: false)
            if let direct = source.direct { choiceMeanings[choice.id] = direct }
            if let text = source.text { texts["choice:\(choice.id)"] = text }
        }
        return texts
    }

    /// Records the translation of `id` (from `pendingTexts`) in `target`.
    private func record(_ id: String, _ text: String, _ target: String) {
        if id == "reading" {
            translations[Self.readingKey] = ReadingTranslation.cleaned(text, noun: meaningReading?.kind == .noun, language: target)
        } else if id.hasPrefix("choice:") {
            let choiceID = String(id.dropFirst("choice:".count))
            let noun = choices.first { $0.id == choiceID }?.kind == .noun
            choiceMeanings[choiceID] = ReadingTranslation.cleaned(text, noun: noun, language: target)
        } else if let wordSource {
            translations[TextTools.normalize(wordSource)] = text
        }
    }

    /// (Re)translates the word and the sentence into the current language; with
    /// none set, the card asks instead.
    private func startTranslation() {
        translations = [:]
        choiceMeanings = [:]
        sentenceTranslation = nil
        translationFailed = false
        translatedInto = model.targetLanguage
        guard let target = model.targetLanguage else {
            configuration = nil
            return
        }
        if let fake = model.fakeTranslator {
            do {
                for (id, text) in pendingTexts(target) { record(id, try fake(text), target) }
                if selection.function == nil, story == nil, meaningReading == nil, !isUnsure, entryLoaded, headword != selection.word {
                    translations[TextTools.normalize(headword)] = try fake(headword)
                }
                sentenceTranslation = try fake(selection.sentence)
            } catch {
                translationFailed = true
            }
            return
        }
        configuration = TranslationSession.Configuration(
            source: Locale.Language(identifier: "en"),
            target: Locale.Language(identifier: target)
        )
    }

    /// Runs in `.translationTask`: the word (or its readings) and the sentence first, then the
    /// base form once the dictionary has given one that differs.
    private func translate(using session: TranslationSession) async {
        guard let target = translatedInto else { return }
        let texts = pendingTexts(target)
        var requests = [TranslationSession.Request(sourceText: selection.sentence, clientIdentifier: "sentence")]
        requests += texts.map { TranslationSession.Request(sourceText: $0.value, clientIdentifier: $0.key) }
        do {
            let responses = try await session.translations(from: requests)
            // The language changed meanwhile: a newer run translates again.
            guard translatedInto == target else { return }
            for response in responses {
                if response.clientIdentifier == "sentence" {
                    sentenceTranslation = response.targetText
                } else if let id = response.clientIdentifier {
                    record(id, response.targetText, target)
                }
            }
            guard selection.function == nil, story == nil, meaningReading == nil, !isUnsure,
                  let tapped = wordSource.map(TextTools.key) else { return }
            let looked: DictionaryEntry? = await lookup?.value
            // The dictionary's base form, else (offline) the irregular-verb table's.
            guard let base = looked.map({ TextTools.key($0.word) }) ?? tableBase, base != tapped else { return }
            let response = try await session.translate(base)
            if translatedInto == target { translations[base] = response.targetText }
        } catch {
            if translatedInto == target, translation == nil || isUnsure { translationFailed = true }
        }
    }
}

extension WordCardView {
    /// Whether the system glass button style exists (iOS 26 and later).
    static var hasGlass: Bool {
        if #available(iOS 26, *) { return true }
        return false
    }
}
