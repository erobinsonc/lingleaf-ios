import Foundation

/// "Save word" on a verb page (SPEC S24): a verb, or its regular twin (lie/lied, hang/hanged), saved like a word tapped in
/// a book, with the sentence the data marks as its context. No new kind of data: a `VocabWord` with its sense.
extension LibraryState {
    /// The record a word saved as `sense` is: that one, else the same spelling saved before senses
    /// existed (it becomes this sense when saved again).
    /// `mayBeVerb`: the word's sentence proves no sense but lets it be the verb ("I take the bus", not "a break"); then it is
    /// the verb saved from its page or from "took", so the card says it is saved instead of saving it twice.
    public func saved(_ base: String, sense: String?, mayBeVerb: Bool = false) -> VocabWord? {
        if let exact = word(base, sense: sense) { return exact }
        let table = IrregularVerbs.shared
        if let sense {
            guard let plain = word(base, sense: nil), !plain.isUnsure else { return nil }
            // "a break" saved without a sense is not the verb "break".
            if sense == Sense.verb, let range = plain.formRange, !table.mayBeVerb(in: plain.context, at: range) { return nil }
            return plain
        }
        let key = VocabWord.key(base)
        guard mayBeVerb, !table.namesItsSense(key) else { return nil }
        return word(key, sense: Sense.verb)
    }

    /// The saved record of the verb `base` in the sense a verb page shows (`senseIndex` 1: the twin), if it is saved.
    public func savedVerb(_ base: String, senseIndex: Int) -> VocabWord? {
        saved(base, sense: Self.verbSense(senseIndex))
    }

    static func verbSense(_ senseIndex: Int) -> String { senseIndex == 1 ? Sense.homonym : Sense.verb }
}

/// The sentence of the book a verb page was opened from (the word card of "took"): what Save word keeps for that sense,
/// instead of the page's own sentence.
public struct VerbOrigin: Equatable, Sendable {
    public let sentence: String
    public let translation: String?
    public let form: String
    public let range: WordRange
    public let source: String
    public let senseIndex: Int

    public init(sentence: String, translation: String?, form: String, range: WordRange, source: String, senseIndex: Int) {
        self.sentence = sentence
        self.translation = translation
        self.form = form
        self.range = range
        self.source = source
        self.senseIndex = senseIndex
    }
}

extension VocabWord {
    /// Nothing happened to the word since `other`, a copy of it: not reviewed, marked or saved again. A translation that
    /// arrived later doesn't count. While this holds, Undo of its save loses no progress (SPEC S24).
    public func hasSameProgress(as other: VocabWord) -> Bool {
        id == other.id && createdAt == other.createdAt && box == other.box && nextReview == other.nextReview && learned == other.learned
    }
}

extension Library {
    /// Changes only whether `word` is known; learned again, it starts its reviews over, tomorrow.
    func setLearned(_ word: VocabWord, _ learned: Bool) {
        var word = word
        if !learned, word.learned {
            word.box = 0
            word.nextReview = Srs.startOfDay(1, after: now(), calendar: calendar)
        }
        word.learned = learned
        replace(word)
    }

    /// Saves a sense of `verb` to Words with its context sentence, or with the sentence of the book the page was opened from.
    /// The Spanish meaning and sentence are kept only for a Spanish translation language; for another one they are translated
    /// like any saved word's. False when there is no sentence for the sense: nothing is saved.
    @discardableResult
    public func saveVerb(
        _ verb: IrregularVerb, senseIndex: Int, targetLanguage: String?, origin: VerbOrigin? = nil, sentences: VerbSentences = .shared
    ) -> Bool {
        let sense = LibraryState.verbSense(senseIndex)
        // Marked as known: only its state changes, its sentence and its book stay.
        if let known = state.word(verb.base, sense: sense), known.learned {
            setLearned(known, false)
            return true
        }
        let table = IrregularVerbs.shared
        let list = sentences.entry(base: verb.base)?.sentences(senseIndex: senseIndex) ?? []
        guard let own = list.first(where: \.context) else { return false }
        let isSpanish = ReadingTranslation.isSpanish(targetLanguage)
        let origin = origin.flatMap { $0.senseIndex == senseIndex ? $0 : nil }
        let ownRange = VerbSentenceText.boldRange(of: own.form, in: own.en).map { NSRange($0, in: own.en) }
        saveWord(
            verb.base, learned: false,
            translation: isSpanish ? table.tableMeaning(senseIndex == 1 ? .homonym : .verb, base: verb.base) : nil,
            translationLanguage: targetLanguage,
            phonetic: table.baseIPA(verb.base),
            context: origin?.sentence ?? own.en,
            contextTranslation: origin.map(\.translation) ?? (isSpanish ? own.es : nil),
            source: origin?.source ?? "",
            sense: sense,
            form: origin?.form ?? own.form,
            formRange: origin?.range ?? ownRange.map { WordRange($0.location, $0.location + $0.length) }
        )
        return true
    }
}

extension IrregularVerbs {
    /// Words right before a base that make it the verb.
    private static let beforeVerb: Set<String> = [
        "i", "you", "he", "she", "we", "they", "who", "to", "not", "will", "would", "can", "could", "may", "might", "must", "shall",
        "should", "do", "does", "did", "don't", "doesn't", "didn't", "won't", "can't", "couldn't", "wouldn't", "shouldn't",
        "please", "let's",
    ]
    /// Determiners: a noun follows, at once or after one word ("a break", "a long drink").
    private static let determiners: Set<String> = [
        "a", "an", "the", "my", "your", "his", "her", "its", "our", "their", "this", "that", "these", "those", "another", "each", "every",
        "either", "neither", "some", "any", "no",
    ]
    private static let prepositions: Set<String> = ["of", "for", "in", "on", "at", "by", "with", "from", "without", "into"]

    /// Whether the sentence lets the base at `range` be the verb: "I take the bus", "Take it", not "a break", "a long drink" or
    /// "for sale". Only for a base whose reading proves nothing (S3). When in doubt it is not the verb: two entries lose
    /// nothing, one wrong entry loses a meaning.
    public func mayBeVerb(in text: String, at range: WordRange) -> Bool {
        let words = Words(text as NSString)
        return words.index(of: range).map { mayBeVerb(words, $0) } ?? false
    }

    func mayBeVerb(_ words: Words, _ i: Int) -> Bool {
        guard i > 0 else { return true }
        let previous = words.token(i - 1)
        if Self.beforeVerb.contains(previous) { return true }
        if Self.determiners.contains(previous) || Self.prepositions.contains(previous) { return false }
        return i < 2 || !Self.determiners.contains(words.token(i - 2))
    }

    /// The sentence of a saved verb as the voice should say it: the base respelled where the voice would say the other word
    /// ("Tear the paper" as "Tare the paper"), else as written.
    public func spokenContext(_ word: VocabWord) -> String {
        guard word.sense == Sense.verb || word.sense == Sense.homonym, let range = word.formRange, let form = word.form,
              TextTools.normalize(form) == word.word else { return word.context }
        let spoken = spokenSaved(word)
        guard spoken != word.word else { return word.context }
        return (word.context as NSString).replacingCharacters(in: range.nsRange, with: spoken)
    }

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
