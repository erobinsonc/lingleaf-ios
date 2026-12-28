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
        .accessibilityLabel(Text("Listen, \(name)"))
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
    /// The words before and after each sense was saved on this visit, for its Undo.
    @State private var saves: [Int: (before: [VocabWord], after: [VocabWord])] = [:]
    @AccessibilityFocusState private var focusedSave: Int?
    let verb: IrregularVerb

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 4) {
                    LangText(verb.base, language: "en").font(.largeTitle.bold()).accessibilityAddTraits(.isHeader)
                    Text(verbatim: GrammarLabels.level(verb.level))
                        .foregroundStyle(Brand.secondaryText)
                        .accessibilityLabel(Text(verbatim: GrammarLabels.levelSpoken(verb.level)))
                    // The same meanings as the verb's row in the list.
                    if let meanings {
                        LangText(meanings, language: model.targetLanguage ?? "es").font(.subheadline).foregroundStyle(Brand.secondaryText)
                    }
                    // The base is also a noun (cost: "costo"): said in Spanish only for a Spanish translation language.
                    if model.targetLanguage == "es", let noun = verb.nounEs { nounNote(noun.joined(separator: ", ")) }
                }
                heading("Forms")
                formRow("Base form", forms: [verb.base], slot: .base)
                formRow("Past", forms: verb.past, slot: .past)
                formRow("Past participle", forms: verb.participle, slot: .participle, hint: IrregularVerbLine.participleHint(verb))
                formRow("-ing form", forms: [verb.ing], slot: .ing)
                formRow("He, she, it", forms: [verb.s], slot: .s)
                if GrammarRelease.showsVerbSentences { sentences(senseIndex: 0) }
                if let twin = verb.homonym {
                    homonym(twin)
                    if GrammarRelease.showsVerbSentences { sentences(senseIndex: 1) }
                }
            }
            .padding(.horizontal)
            .padding(.vertical, 12)
            .frame(maxWidth: 640, alignment: .leading)
            .frame(maxWidth: .infinity)
        }
        .navigationTitle(verb.base)
        .navigationBarTitleDisplayMode(.inline)
        .grammarTranslations(translator, texts: ["to " + verb.base], model: model)
    }

    /// The table's Spanish meanings for a Spanish translation language, else the translation of "to take" when it is there.
    private var meanings: String? {
        model.targetLanguage == "es" ? IrregularVerbLine.meanings(verb) : translator.translations["to " + verb.base]
    }

    /// "Also a noun: costo", with the Spanish meaning marked as Spanish so a screen reader says it in Spanish.
    private func nounNote(_ nouns: String) -> some View {
        var line = AttributedString(String(localized: "Also a noun: \(nouns)"))
        if let range = line.range(of: nouns) { line[range].languageIdentifier = "es" }
        return Text(line).font(.subheadline).foregroundStyle(Brand.secondaryText)
    }

    // MARK: In sentences

    /// "In sentences" (S24): the verb's original sentences in the fixed positions of the sentences data, each with its
    /// Spanish line only for a Spanish translation language, and Listen. A verb with no sentences in the data shows nothing.
    @ViewBuilder
    private func sentences(senseIndex: Int) -> some View {
        let list = VerbSentences.shared.entry(base: verb.base)?.sentences(senseIndex: senseIndex) ?? []
        if !list.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                if senseIndex == 0 { heading("In sentences") }
                ForEach(Array(list.enumerated()), id: \.offset) { _, sentence in
                    HStack(alignment: .top, spacing: 8) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(sentence.slot.label).font(.subheadline).foregroundStyle(Brand.secondaryText)
                            Text(bolded(sentence.en, form: sentence.form))
                            if model.targetLanguage == "es" {
                                LangText(sentence.es, language: "es").font(.subheadline).foregroundStyle(Brand.secondaryText)
                            }
                        }
                        Spacer(minLength: 0)
                        // Named by its sentence: the forms above have their own "Listen, took".
                        ListenButton(text: sentence.spoken ?? sentence.en, name: sentence.en)
                    }
                    .accessibilityElement(children: .contain)
                }
                if list.contains(where: \.context) { saveSection(senseIndex: senseIndex) }
            }
        }
    }

    /// "Save word" (S24): what it saves when the spelling alone doesn't tell, then the state "Saved to Words". Undo only for
    /// what was saved on this visit: a word saved before keeps its review progress, and is removed in Words.
    private func saveSection(senseIndex: Int) -> some View {
        let isSaved = model.state.savedVerb(verb.base, senseIndex: senseIndex) != nil
        let label = IrregularVerbs.shared.saveLabel(verb, senseIndex: senseIndex, spanish: model.targetLanguage == "es")
        return VStack(alignment: .leading, spacing: 8) {
            if isSaved {
                Label("Saved to Words", systemImage: "checkmark")
                    .font(.headline)
                    .accessibilityFocused($focusedSave, equals: senseIndex)
                    .accessibilityIdentifier("verb-saved-\(senseIndex)")
                if let save = saves[senseIndex] {
                    Button("Undo") {
                        model.library.undoChange(before: save.before, after: save.after)
                        saves[senseIndex] = nil
                        announce(String(localized: "“\(verb.base)” removed from Words"), focus: senseIndex)
                    }
                    .modifier(GrammarSessionButton(isProminent: false))
                    .accessibilityIdentifier("verb-undo-\(senseIndex)")
                }
            } else {
                if let label {
                    Text(willSave(label)).font(.subheadline).foregroundStyle(Brand.secondaryText)
                }
                Button("Save word") {
                    let before = model.state.words
                    guard model.library.saveVerb(verb, senseIndex: senseIndex, targetLanguage: model.targetLanguage) else { return }
                    saves[senseIndex] = (before, model.state.words)
                    // In another language than Spanish the meaning is translated like any saved word's.
                    model.translateMissing()
                    announce(String(localized: "“\(verb.base)” saved to Words"), focus: senseIndex)
                }
                .modifier(GrammarSessionButton(isProminent: false))
                .accessibilityFocused($focusedSave, equals: senseIndex)
                .accessibilityIdentifier("verb-save-\(senseIndex)")
            }
        }
        .padding(.top, 4)
    }

    /// "Will save: to lie (mentir)", with the English part marked as English for a screen reader.
    private func willSave(_ label: String) -> AttributedString {
        var line = AttributedString(String(localized: "Will save: \(label)"))
        if let range = line.range(of: "to \(verb.base)") { line[range].languageIdentifier = "en" }
        return line
    }

    /// Says what happened and keeps the focus on the control that took the pressed one's place.
    private func announce(_ text: String, focus senseIndex: Int) {
        focusedSave = senseIndex
        var announcement = AttributedString(text)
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

    private func heading(_ title: LocalizedStringKey) -> some View {
        Text(title).font(.title3.bold()).accessibilityAddTraits(.isHeader)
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

    /// The regular verb with the same base ("lied", "hanged"): its forms and what it means.
    private func homonym(_ twin: IrregularVerb.Homonym) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            // The twin's Spanish meaning only for a Spanish translation language.
            Text(verbatim: model.targetLanguage == "es" ? "\(twin.past.first ?? verb.base) — \(twin.es.joined(separator: ", "))"
                : (twin.past.first ?? verb.base))
                .font(.title3.bold())
                .accessibilityAddTraits(.isHeader)
            LangText(([verb.base] + twin.past + twin.participle + [twin.ing, twin.s]).joined(separator: " · "), language: "en")
        }
    }
}

extension VerbSlot {
    /// What the position says about the sentence (SPEC S24, Verb sentences data): the label of the slot, or of its substitute.
    var label: LocalizedStringKey {
        switch self {
        case .habit: "Every day"
        case .third: "One person, every day"
        case .now: "Right now"
        case .gerund: "Used like a noun"
        case .past: "In the past"
        case .story: "In a story"
        case .didnt: "Didn't (past negative)"
        case .perfect: "Before now"
        case .passive: "Done to something"
        case .state: "A condition (how something is)"
        case .perfectq: "Asking about before now"
        case .pastperfect: "Before that"
        case .advice: "Should"
        }
    }
}

/// A verb page over the word card (S24): the card, and the place in the book, stay under it.
struct VerbPageSheet: View {
    @Environment(AppModel.self) private var model
    @Environment(\.dismiss) private var dismiss
    let verb: IrregularVerb

    var body: some View {
        NavigationStack {
            VerbPageView(verb: verb)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Done") { dismiss() }.accessibilityIdentifier("verb-page-done")
                    }
                }
        }
        // Inside the sheet: an alert from under it would not show.
        .noVoiceAlert(model.speaker)
    }
}
