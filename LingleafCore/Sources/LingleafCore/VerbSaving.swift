import Foundation

/// "Save word" on a verb page (SPEC S24): a verb, or its regular twin (lie/lied, hang/hanged), saved like a word tapped in
/// a book, with the sentence the data marks as its context. No new kind of data: a `VocabWord` with its sense.
extension LibraryState {
    /// The saved record of the verb `base` in the sense a verb page shows (`senseIndex` 1: the twin), if it is saved.
    public func savedVerb(_ base: String, senseIndex: Int) -> VocabWord? {
        saved(base, sense: Self.verbSense(senseIndex))
    }

    static func verbSense(_ senseIndex: Int) -> String { senseIndex == 1 ? Sense.homonym : Sense.verb }
}

extension Library {
    /// Saves a sense of `verb` to Words with its context sentence. The Spanish meaning and sentence are kept only for a
    /// Spanish translation language; for another one they are translated like any saved word's. False when the data has
    /// no context sentence for the sense: nothing is saved.
    @discardableResult
    public func saveVerb(
        _ verb: IrregularVerb, senseIndex: Int, targetLanguage: String?, sentences: VerbSentences = .shared
    ) -> Bool {
        let list = sentences.entry(base: verb.base)?.sentences(senseIndex: senseIndex) ?? []
        guard let sentence = list.first(where: \.context) else { return false }
        let table = IrregularVerbs.shared
        let isSpanish = ReadingTranslation.isSpanish(targetLanguage)
        saveWord(
            verb.base, learned: false,
            translation: isSpanish ? table.tableMeaning(senseIndex == 1 ? .homonym : .verb, base: verb.base) : nil,
            translationLanguage: isSpanish ? targetLanguage : nil,
            phonetic: table.baseIPA(verb.base),
            context: sentence.en,
            contextTranslation: isSpanish ? sentence.es : nil,
            sense: LibraryState.verbSense(senseIndex),
            form: sentence.form,
            formRange: VerbSentenceText.boldRange(of: sentence.form, in: sentence.en).map {
                let range = NSRange($0, in: sentence.en)
                return WordRange(range.location, range.location + range.length)
            }
        )
        return true
    }
}

extension IrregularVerbs {
    /// What "Save word" of a verb page says it will save when the spelling alone doesn't tell (SPEC S24, S7): "to lie
    /// (estar acostado, tumbarse)" for a Spanish translation language, else with the English gloss ("to lie (recline)"),
    /// else "to wind"; nil when the spelling is enough ("take").
    public func saveLabel(_ verb: IrregularVerb, senseIndex: Int, spanish: Bool) -> String? {
        guard namesItsSense(verb.base) else { return nil }
        let sense = LibraryState.verbSense(senseIndex)
        let meaning = spanish ? spanishMeaning(of: verb.base, sense: sense, all: false)
            : gloss(senseIndex == 1 ? .homonym : .verb, base: verb.base)
        return meaning.map { "to \(verb.base) (\($0))" } ?? "to \(verb.base)"
    }

    /// The verb page a card links to (SPEC S24): the table's verb when `form`, read as that verb or its twin, is one of its
    /// past or participle forms other than the base ("took" → take); nil for a regular-looking form ("takes", "taking").
    /// `isTwin`: the form is the regular twin's ("lied").
    public func irregularForm(_ form: String, base: String, kind: Reading.Kind) -> (verb: IrregularVerb, isTwin: Bool)? {
        let form = TextTools.normalize(form)
        guard kind == .verb || kind == .homonym, let verb = verb(base: base), form != verb.base else { return nil }
        let isTwin = kind == .homonym
        let forms = isTwin ? (verb.homonym.map { $0.past + $0.participle } ?? []) : verb.past + verb.participle
        return forms.contains(form) ? (verb, isTwin) : nil
    }
}

extension IrregularVerbLine {
    /// The card's line, in pieces so that the tapped form can be bold: "take · **took** · taken", or the twin's
    /// "lie · **lied** · lied". A slot with two forms shows both ("learned / learnt").
    public static func pieces(_ verb: IrregularVerb, isTwin: Bool, tapped: String) -> [(text: String, isTapped: Bool)] {
        let tapped = TextTools.normalize(tapped)
        let slots = isTwin ? [[verb.base], verb.homonym?.past ?? [], verb.homonym?.participle ?? []]
            : [[verb.base], verb.past, verb.participle]
        var out: [(text: String, isTapped: Bool)] = []
        for (index, slot) in slots.enumerated() {
            if index > 0 { out.append((" · ", false)) }
            for (position, form) in slot.enumerated() {
                if position > 0 { out.append((" / ", false)) }
                out.append((form, form == tapped))
            }
        }
        return out
    }
}
