import Foundation

/// Whether a base that proves nothing by itself ("break", "drink") is the verb in its sentence (SPEC.md, Shared logic,
/// "Base as a verb"). It decides whether the word is the saved verb: for the card, for saving and for the underline.
extension IrregularVerbs {
    /// The bases that are also common nouns and carry no sense label; any other base is always the verb.
    static let nounBases: Set<String> = [
        "beat", "bite", "blow", "break", "build", "burst", "catch", "cut", "deal", "dig", "draw", "drink", "drive", "fall", "feed", "feel",
        "fight", "find", "fly", "freeze", "go", "grind", "hide", "hit", "hold", "hurt", "lean", "leave", "mistake", "pay", "read", "ride",
        "rise", "run", "say", "set",
        "shake", "shine", "shoot", "show", "sleep", "sneak", "spill", "split", "spread", "stand", "steal", "stick", "strike", "sweep",
        "swim", "throw", "upset", "wake", "wear", "weave", "win",
    ]
    /// Subjects a base follows ("those" and "these" can't come before a singular noun).
    private static let subjects: Set<String> = ["i", "you", "he", "she", "we", "they", "who", "these", "those"]
    /// With any word ending in n't, 'll or 'd.
    private static let helpers: Set<String> = [
        "to", "not", "will", "would", "can", "could", "may", "might", "must", "shall", "should", "do", "does", "did", "cannot", "please",
        "let's",
    ]
    /// What closes the noun phrase before it: "the box and put", "the grass was cut".
    private static let breaks: Set<String> = [
        "and", "or", "but", "be", "am", "is", "are", "was", "were", "been", "have", "has", "had", "both", "all", "ever", "who", "which",
        "that", "then",
    ]
    /// A noun follows, at once or after one or two words; with any word ending in 's or s'.
    private static let determiners: Set<String> = [
        "a", "an", "the", "my", "your", "his", "her", "its", "our", "their", "this", "that", "another", "each", "every", "either",
        "neither", "some", "any", "no", "one", "much", "more",
    ]
    private static let prepositions: Set<String> = ["of", "for", "in", "on", "at", "by", "with", "from", "without", "into"]
    /// Verbs followed by someone and a base: "let the water take".
    private static let causatives: Set<String> = [
        "let", "lets", "make", "makes", "made", "help", "helps", "helped", "feel", "felt", "watch", "watched", "hear", "heard",
    ]
    /// Right after a base, its object.
    private static let objects: Set<String> = [
        "it", "them", "him", "me", "us", "her", "a", "an", "the", "my", "your", "his", "its", "our", "their", "this", "that",
        "these", "those",
    ]
    private static let objectPronouns: Set<String> = ["it", "them", "him", "me", "us"]
    /// With any word ending in -ly.
    private static let adverbs: Set<String> = [
        "just", "always", "never", "often", "usually", "sometimes", "still", "also", "only", "even", "soon",
    ]

    /// Whether the sentence shows that the base at `range` is the verb: "Glasses break", "Take it"; not "a break", "a long
    /// drink" or "coffee break". When in doubt it is not: two entries lose nothing, one wrong entry hides a meaning.
    public func mayBeVerb(in text: String, at range: WordRange) -> Bool {
        let words = Words(text as NSString)
        return words.index(of: range).map { mayBeVerb(words, $0) } ?? false
    }

    func mayBeVerb(_ words: Words, _ i: Int) -> Bool {
        let base = words.token(i)
        guard Self.nounBases.contains(base) else { return true }
        // "a lunch-break", "the cut-back plant".
        if (i > 0 && words.gap(i - 1, i) == "-") || (i + 1 < words.count && words.gap(i, i + 1) == "-") { return false }
        guard !words.startsSentence(i), words.gapOK(i - 1, i) else { return true }
        let previous = words.token(i - 1)
        let before = words.gapOK(i - 2, i - 1) ? words.token(i - 2) : ""
        // "let go", "helped build".
        if Self.subjects.contains(previous) || Self.isHelper(previous) || Self.causatives.contains(previous) { return true }
        if previous == "her", Self.causatives.contains(before) { return true }
        if previous == "that", isPluralWord(before) { return true }
        // "He needs sleep": a verb in -s, not a plural.
        if ["he", "she", "it"].contains(before), previous.hasSuffix("s"), !Self.breaks.contains(previous) { return false }
        if Self.isDeterminer(previous) || Self.prepositions.contains(previous) { return false }
        if Self.breaks.contains(previous) || isPluralWord(previous) || Self.objectPronouns.contains(previous) { return true }
        if words.gapOK(i, i + 1), Self.objects.contains(words.token(i + 1)) { return true }
        // "Liza cut out": the past after a name.
        if verb(base: base)?.past.contains(base) == true, words.titlecase(i - 1) { return true }
        return clauseIsVerb(words, i)
    }

    /// The two words before the previous one: a noun phrase that reaches the base, or a helper or subject of it.
    private func clauseIsVerb(_ words: Words, _ i: Int) -> Bool {
        let isAdverb = Self.adverbs.contains(words.token(i - 1)) || words.token(i - 1).hasSuffix("ly")
        for k in [i - 2, i - 3] {
            guard words.gapOK(k, k + 1) else { break }
            let word = words.token(k)
            if Self.breaks.contains(word) || Self.isHelper(word) || (isAdverb && Self.subjects.contains(word)) { return true }
            guard Self.isDeterminer(word) else { continue }
            // "let the water take", "Did the man take"; not "made a quick drive".
            // Nor "made my worst mistake".
            guard word != "a", word != "an", words.token(i) != "mistake", words.gapOK(k - 1, k) else { return false }
            return Self.isHelper(words.token(k - 1)) || Self.causatives.contains(words.token(k - 1))
        }
        return isAdverb
    }

    private static func isHelper(_ word: String) -> Bool {
        helpers.contains(word) || ["n't", "'ll", "'d"].contains { word.hasSuffix($0) }
    }

    private static func isDeterminer(_ word: String) -> Bool {
        determiners.contains(word) || (word.hasSuffix("'s") && word != "let's") || word.hasSuffix("s'")
    }

    /// "children", "lamps"; not "bus", "glass", "news".
    private func isPluralWord(_ word: String) -> Bool {
        if context.pluralNouns.contains(word) { return true }
        let isSingular = ["ss", "us", "is", "'s"].contains { word.hasSuffix($0) }
        return word.count > 3 && word.hasSuffix("s") && !isSingular && !context.notPlural.contains(word)
    }
}
