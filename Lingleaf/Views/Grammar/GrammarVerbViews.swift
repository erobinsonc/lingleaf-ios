import SwiftUI
import LingleafCore

/// A 44 pt Listen button that says `text` in English (S24): borderless, never inside a row's link, so tapping it never
/// navigates.
struct ListenButton: View {
    @Environment(AppModel.self) private var model
    let text: String
    /// What a screen reader calls it: "Listen, took".
    let name: String

    var body: some View {
        Button {
            model.speaker.speak(text, rate: model.state.settings.speechRate)
        } label: {
            Image(systemName: "speaker.wave.2").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
        }
        .buttonStyle(.borderless)
        .accessibilityLabel(Text(label))
    }

    /// The name is English, whatever the language of the interface.
    private var label: AttributedString {
        var line = AttributedString(String(localized: "Listen, \(name)"))
        if let range = line.range(of: name) { line[range].languageIdentifier = "en" }
        return line
    }
}

/// One verb in a list: every form of each slot and the meanings. Listen is on the verb's page.
struct IrregularVerbRow: View {
    @Environment(AppModel.self) private var model
    let verb: IrregularVerb
    /// The translation of "to take" in another translation language, when the list has it (installed on the device).
    var translated: String?

    var body: some View {
        let forms = IrregularVerbLine.forms(verb)
        // The table's Spanish meanings for a Spanish translation language, else the translation of "to take" (only when that
        // language is installed on the device), else nothing.
        let meanings = model.targetLanguage == "es" ? IrregularVerbLine.meanings(verb) : translated
        NavigationLink(value: GrammarRoute.verb(verb.base)) {
            VStack(alignment: .leading, spacing: 2) {
                LangText(forms, language: "en").font(.headline)
                if let meanings {
                    LangText(meanings, language: model.targetLanguage ?? "es").font(.subheadline).foregroundStyle(Brand.secondaryText)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(LangText.attributed(forms.replacingOccurrences(of: " · ", with: ", "), language: "en")))
            .accessibilityValue(Text(LangText.attributed(meanings ?? "", language: model.targetLanguage ?? "es")))
            .accessibilityIdentifier("grammar-verb-row")
        }
    }
}

/// Every irregular verb (S24): the table's pattern groups, most used first inside a group, with a search field.
struct IrregularVerbsView: View {
    @Environment(AppModel.self) private var model
    @State private var query = ""
    @State private var translator = GrammarTranslations()

    var body: some View {
        let table = IrregularVerbs.shared
        List {
            if query.trimmingCharacters(in: .whitespaces).isEmpty {
                ForEach(IrregularVerbOrder.sections(table), id: \.group.id) { section in
                    Section {
                        ForEach(section.verbs, id: \.base) { verb in
                            IrregularVerbRow(verb: verb, translated: translator.translations["to " + verb.base])
                        }
                    } header: {
                        // The group's title and its example are one heading.
                        // The rows of the group that has all three forms alike repeat its example: only its title shows.
                        Text(verbatim: section.group.id == "aaa" ? groupTitle(section.group)
                            : "\(groupTitle(section.group)) · \(section.group.example)")
                            .foregroundStyle(Brand.secondaryText)
                            .accessibilityElement(children: .combine)
                            .accessibilityAddTraits(.isHeader)
                    }
                }
            } else {
                IrregularVerbResults(verbs: IrregularVerbSearch.search(query, in: table), translator: translator)
            }
        }
        .navigationTitle("Irregular verbs")
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: Text("Search verbs"))
        .grammarTranslations(translator, texts: table.verbs.map { "to " + $0.base }, model: model)
    }

    /// The group's title in the language of the interface.
    private func groupTitle(_ group: VerbGroup) -> String {
        model.chromeLanguage == "es" ? group.title.es : group.title.en
    }
}

/// The matching verbs under a header that is always there; no match says what to try.
struct IrregularVerbResults: View {
    let verbs: [IrregularVerb]
    var translator: GrammarTranslations?

    var body: some View {
        Section {
            if verbs.isEmpty {
                Text("No verbs match. Try the verb or its meaning, like go or ir.").foregroundStyle(Brand.secondaryText)
            }
            ForEach(verbs, id: \.base) { IrregularVerbRow(verb: $0, translated: translator?.translations["to " + $0.base]) }
        } header: {
            SectionHeader("Verbs").accessibilityAddTraits(.isHeader)
        }
    }
}

/// A verb page (S24): its level and its forms, each with Listen; a verb with a regular twin (lie, hang) shows the twin's
/// forms under its own heading, each with its sentences and its own Save word.
struct VerbPageView: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dynamicTypeSize) private var typeSize
    @State private var translator = GrammarTranslations()
    /// What each sense saved on this visit, for its Undo.
    @State private var saves: [Int: VerbSave] = [:]
    @AccessibilityFocusState private var focusedSave: VerbSaveFocus?
    @AccessibilityFocusState private var focusedTwin: Bool
    @State private var hasOpened = false
    @State private var hasMoved = false
    private static let twinID = "verb-twin"
    let verb: IrregularVerb
    /// The sentence of the word card the page was opened from.
    var origin: VerbOrigin?

    var body: some View {
        ScrollViewReader { proxy in
            page
                .onAppear { openAtTheTwin(proxy) }
                .onScrollPhaseChange { _, phase in
                    if phase == .interacting { hasMoved = true }
                }
                // The translations arrive later and push the twin down: back to it, unless the learner has already moved.
                .onChange(of: translator.translations.count) {
                    guard origin?.senseIndex == 1, !hasMoved, saves.isEmpty else { return }
                    DispatchQueue.main.async { proxy.scrollTo(Self.twinID, anchor: .top) }
                }
        }
        .navigationTitle(verb.base)
        .navigationBarTitleDisplayMode(.inline)
        .grammarTranslations(translator, texts: ["to " + verb.base] + untranslated, model: model)
    }

    /// Opened from "lied": at the twin ("lied — mentir") and its own Save word, not at the other verb.
    private func openAtTheTwin(_ proxy: ScrollViewProxy) {
        guard origin?.senseIndex == 1, !hasOpened else { return }
        hasOpened = true
        DispatchQueue.main.async {
            proxy.scrollTo(Self.twinID, anchor: .top)
            focusedTwin = true
        }
    }

    private var page: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    LangText(verb.base, language: "en").font(.largeTitle.bold())
                        .accessibilityAddTraits(.isHeader).accessibilityHeading(.h1)
                    Text(verbatim: GrammarLabels.level(verb.level))
                        .foregroundStyle(Brand.secondaryText)
                        .accessibilityLabel(Text(verbatim: GrammarLabels.levelSpoken(verb.level)))
                    // The same meanings as the verb's row in the list.
                    if let meanings {
                        LangText(meanings, language: model.targetLanguage ?? "es").font(.subheadline).foregroundStyle(Brand.secondaryText)
                    }
                    GrammarDownloadLine(translator: translator)
                    // The base is also a noun (cost: "costo"): said in Spanish only for a Spanish translation language.
                    if model.targetLanguage == "es", let noun = verb.nounEs { nounNote(noun.joined(separator: ", ")) }
                }
                // Before the forms and the sentences: the learner sees it without scrolling.
                saveSection(senseIndex: 0)
                heading("Forms")
                formRow("Base form", forms: [verb.base], slot: .base)
                formRow("Past", forms: verb.past, slot: .past)
                formRow("Past participle", forms: verb.participle, slot: .participle, hint: IrregularVerbLine.participleHint(verb))
                formRow("-ing form", forms: [verb.ing], slot: .ing)
                formRow("He, she, it", forms: [verb.s], slot: .s)
                if GrammarRelease.showsVerbSentences { sentences(senseIndex: 0) }
                if let twin = verb.homonym {
                    homonym(twin)
                    saveSection(senseIndex: 1)
                    if GrammarRelease.showsVerbSentences { sentences(senseIndex: 1) }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 12)
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
    }

    /// The table's Spanish meanings for a Spanish translation language, else the translation of "to take" when it is there.
    private var meanings: String? {
        model.targetLanguage == "es" ? IrregularVerbLine.meanings(verb) : translator.translations["to " + verb.base]
    }

    /// The sentences, for a translation language other than Spanish (translated on the device, like a rule's examples).
    private var untranslated: [String] {
        GrammarRelease.showsVerbSentences ? VerbSentences.shared.entry(base: verb.base)?.sentences.map(\.en) ?? [] : []
    }

    /// "Also a noun: costo", with the Spanish meaning marked as Spanish so a screen reader says it in Spanish.
    private func nounNote(_ nouns: String) -> some View {
        var line = AttributedString(String(localized: "Also a noun: \(nouns)"))
        if let range = line.range(of: nouns) { line[range].languageIdentifier = "es" }
        return Text(line).font(.subheadline).foregroundStyle(Brand.secondaryText)
    }

    // MARK: In sentences

    /// "In sentences" (S24): the verb's original sentences in the fixed positions of the sentences data, each with its
    /// translation and Listen. A verb with no sentences in the data shows nothing.
    @ViewBuilder
    private func sentences(senseIndex: Int) -> some View {
        let list = VerbSentences.shared.entry(base: verb.base)?.sentences(senseIndex: senseIndex) ?? []
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                heading("In sentences", level: senseIndex == 0 ? .h2 : .h3)
                ForEach(Array(list.enumerated()), id: \.offset) { _, sentence in sentenceRow(sentence) }
            }
        }
    }

    /// One element with the label, the sentence and its translation, each in its language, and one with Listen.
    private func sentenceRow(_ sentence: VerbSentence) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .top, spacing: 8))
        let isSpanish = model.targetLanguage == "es"
        let translation = (isSpanish ? sentence.es : translator.translations[sentence.en])
            .map { LangText.attributed($0, language: model.targetLanguage ?? "es") }
        let label = sentence.slot.label
        var spoken = label + AttributedString(". ") + LangText.attributed(sentence.en, language: "en")
        if let translation { spoken += AttributedString(" ") + translation }
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.subheadline).foregroundStyle(Brand.secondaryText)
                Text(bolded(sentence.en, form: sentence.form))
                if let translation { Text(translation).font(.subheadline).foregroundStyle(Brand.secondaryText) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(spoken))
            .accessibilityAddTraits(.isStaticText)
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            // Named by its sentence: the forms above have their own "Listen, took".
            ListenButton(text: sentence.spoken ?? sentence.en, name: sentence.en)
        }
    }

    // MARK: Save word

    /// "Save word" (S24), what it saves when the spelling alone doesn't tell, then the state "Saved to Words". A verb
    /// marked as known says so and can be saved for review, as on the word card.
    @ViewBuilder
    private func saveSection(senseIndex: Int) -> some View {
        let list = VerbSentences.shared.entry(base: verb.base)?.sentences(senseIndex: senseIndex) ?? []
        if GrammarRelease.showsVerbSentences, list.contains(where: \.context) {
            let saved = model.state.savedVerb(verb.base, senseIndex: senseIndex)
            let label = IrregularVerbs.shared.saveLabel(verb, senseIndex: senseIndex, spanish: model.targetLanguage == "es")
            VStack(alignment: .leading, spacing: 8) {
                if let saved, !saved.learned {
                    if let label { Text(marked(label, in: label)).font(.subheadline).foregroundStyle(Brand.secondaryText) }
                    savedRow(saved, label: label, senseIndex: senseIndex)
                } else {
                    if saved != nil { Text("Marked as known").font(.subheadline).foregroundStyle(Brand.secondaryText) }
                    if let label {
                        Text(marked(label, in: String(localized: "Will save: \(label)")))
                            .font(.subheadline).foregroundStyle(Brand.secondaryText)
                    }
                    WordActionButton("Save word", checked: false, primary: true, scrolls: true) {
                        save(senseIndex: senseIndex, label: label)
                    }
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityLabel(Text(named(String(localized: "Save word"), label)))
                        .accessibilityFocused($focusedSave, equals: .save(senseIndex))
                        .accessibilityIdentifier("verb-save-\(senseIndex)")
                }
            }
        }
    }

    /// "✓ Saved to Words" with its Undo, only while nothing happened to the word since it was saved on this visit: a
    /// review or another save would be lost (a word saved before is removed in Words).
    private func savedRow(_ saved: VocabWord, label: String?, senseIndex: Int) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(spacing: 8))
        return layout {
            Label("Saved to Words", systemImage: "checkmark")
                .font(.headline)
                .accessibilityLabel(Text(named(String(localized: "Saved to Words"), label)))
                .accessibilityFocused($focusedSave, equals: .saved(senseIndex))
                .accessibilityIdentifier("verb-saved-\(senseIndex)")
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            if let save = saves[senseIndex], saved.hasSameProgress(as: save.word) {
                Button { undo(save, label: label, senseIndex: senseIndex) } label: {
                    Text("Undo").frame(minWidth: 44, minHeight: 44).contentShape(Rectangle())
                }
                .buttonStyle(.borderless)
                .accessibilityLabel(Text(named(String(localized: "Undo"), label)))
                .accessibilityIdentifier("verb-undo-\(senseIndex)")
            }
        }
        .frame(minHeight: 50)
    }

    private func save(senseIndex: Int, label: String?) {
        let before = model.state.words
        guard model.library.saveVerb(verb, senseIndex: senseIndex, targetLanguage: model.targetLanguage, origin: origin),
              let word = model.state.savedVerb(verb.base, senseIndex: senseIndex) else { return }
        saves[senseIndex] = VerbSave(before: before, after: model.state.words, word: word)
        // In another language than Spanish the meaning is translated like any saved word's.
        model.translateMissing()
        let name = label ?? verb.base
        announce(marked(name, in: String(localized: "“\(name)” saved to Words")), focus: .saved(senseIndex))
    }

    private func undo(_ save: VerbSave, label: String?, senseIndex: Int) {
        model.library.undoChange(before: save.before, after: save.after)
        saves[senseIndex] = nil
        let name = label ?? verb.base
        let isKnown = model.state.savedVerb(verb.base, senseIndex: senseIndex)?.learned == true
        let text = isKnown ? String(localized: "“\(name)” marked as known") : String(localized: "“\(name)” removed from Words")
        announce(marked(name, in: text), focus: .save(senseIndex))
    }

    /// `text`, which holds the sense's `label` ("to lie (mentir)"), with "to lie" marked as English and a Spanish meaning as
    /// Spanish for a screen reader.
    private func marked(_ label: String, in text: String) -> AttributedString {
        var line = AttributedString(text)
        guard let whole = line.range(of: label) else { return line }
        line[whole].languageIdentifier = model.targetLanguage == "es" && label != verb.base ? "es" : "en"
        if let base = line[whole].range(of: "to \(verb.base)") { line[base].languageIdentifier = "en" }
        return line
    }

    /// "Save word, to lie (mentir)": the two senses' buttons are told apart.
    private func named(_ title: String, _ label: String?) -> AttributedString {
        label.map { marked($0, in: "\(title), \($0)") } ?? AttributedString(title)
    }

    /// Says what happened and moves the focus to what took the pressed control's place, once it is there.
    private func announce(_ text: AttributedString, focus: VerbSaveFocus) {
        DispatchQueue.main.async { focusedSave = focus }
        var announcement = text
        announcement.accessibilitySpeechAnnouncementPriority = .high
        AccessibilityNotification.Announcement(announcement).post()
    }

    /// The sentence with the verb's form in bold (the first whole word that is it).
    private func bolded(_ text: String, form: String) -> AttributedString {
        var result = LangText.attributed(text, language: "en")
        if let found = VerbSentenceText.boldRange(of: form, in: text),
           let lower = AttributedString.Index(found.lowerBound, within: result),
           let upper = AttributedString.Index(found.upperBound, within: result) {
            result[lower..<upper].font = .body.bold()
        }
        return result
    }

    private func heading(_ title: LocalizedStringKey, level: AccessibilityHeadingLevel = .h2) -> some View {
        Text(title).font(.title3.bold()).accessibilityAddTraits(.isHeader).accessibilityHeading(level)
    }

    /// A form with its label, the hint under it when there is one, and a Listen for each form of the slot.
    private func formRow(_ label: LocalizedStringKey, forms: [String], slot: VerbFormSlot, hint: String? = nil) -> some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
            : AnyLayout(HStackLayout(alignment: .center, spacing: 8))
        return layout {
            VStack(alignment: .leading, spacing: 2) {
                Text(label).font(.subheadline).foregroundStyle(Brand.secondaryText)
                LangText(forms.joined(separator: " / "), language: "en").font(.title3.bold())
                if let hint { LangText(hint, language: "en").font(.footnote).foregroundStyle(Brand.secondaryText) }
            }
            if !typeSize.isAccessibilitySize { Spacer(minLength: 0) }
            HStack(spacing: 0) {
                ForEach(forms.indices, id: \.self) { index in
                    ListenButton(text: GrammarSpeech.verbForm(verb, slot: slot, index: index)?.text ?? forms[index], name: forms[index])
                }
            }
        }
        .accessibilityElement(children: .contain)
    }

    /// "lied — mentir": the twin's Spanish meaning only for a Spanish translation language.
    private func twinTitle(_ twin: IrregularVerb.Homonym) -> AttributedString {
        let title = LangText.attributed(twin.past.first ?? verb.base, language: "en")
        guard model.targetLanguage == "es" else { return title }
        return title + AttributedString(" — ") + LangText.attributed(twin.es.joined(separator: ", "), language: "es")
    }

    /// The regular verb with the same base ("lied", "hanged"): its forms and what it means.
    private func homonym(_ twin: IrregularVerb.Homonym) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(twinTitle(twin)).font(.title3.bold()).accessibilityAddTraits(.isHeader).accessibilityHeading(.h2)
                .accessibilityFocused($focusedTwin)
                .id(Self.twinID)
            LangText(([verb.base] + twin.past + twin.participle + [twin.ing, twin.s]).joined(separator: " · "), language: "en")
        }
    }
}

/// What Save word did on this visit to a verb page.
private struct VerbSave {
    let before: [VocabWord]
    let after: [VocabWord]
    /// The word as it was saved: Undo shows only while it has no progress since.
    let word: VocabWord
}

/// The two states of a sense's Save section, for the screen reader's focus.
private enum VerbSaveFocus: Hashable {
    case save(Int), saved(Int)
}

extension VerbSlot {
    /// What the position says about the sentence (SPEC S24, Verb sentences data): the label of the slot, or of its
    /// substitute. The English word inside a Spanish label is marked as English.
    var label: AttributedString {
        var line = AttributedString(text)
        for word in ["Didn’t", "Should", "he, she, it"] {
            if let range = line.range(of: word) { line[range].languageIdentifier = "en" }
        }
        return line
    }

    private var text: String {
        switch self {
        case .habit: String(localized: "Habits and facts")
        case .third: String(localized: "He, she, it: habits and facts")
        case .now: String(localized: "Right now")
        case .gerund: String(localized: "Used like a noun")
        case .past: String(localized: "In the past")
        case .story: String(localized: "In a story")
        case .didnt: String(localized: "Didn’t (past negative)")
        case .perfect: String(localized: "Before now")
        case .passive: String(localized: "Done to someone or something")
        case .state: String(localized: "How something is")
        case .perfectq: String(localized: "Asking if something has happened")
        case .pastperfect: String(localized: "Before another past moment")
        case .advice: String(localized: "Should")
        }
    }
}

/// A verb page over the word card (S24): the card, and the place in the book, stay under it.
struct VerbPageSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let verb: IrregularVerb
    let origin: VerbOrigin?

    var body: some View {
        NavigationStack {
            VerbPageView(verb: verb, origin: origin)
                .toolbar {
                    // Not the confirmation place: iOS 26 draws it as the main action, which here is Save word.
                    ToolbarItem(placement: .topBarTrailing) {
                        Button("Done") { dismiss() }.accessibilityIdentifier("verb-page-done")
                    }
                }
        }
        // Inside the sheet: an alert from under it would not show.
        .noVoiceAlert(model.speaker)
    }
}
