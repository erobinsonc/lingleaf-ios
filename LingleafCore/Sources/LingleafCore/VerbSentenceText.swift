import Foundation

/// Where the verb's form sits in one of its sentences (SPEC.md S24, Verb sentences data, "Bold-form rule"): the app bolds that
/// word, and only a whole word counts ("put" is not the "put" in "output", nor "take" in "takes").
public enum VerbSentenceText {
    /// The range of the first whole-word, case-insensitive occurrence of `form` in `text`; nil when there is none or `form`
    /// is empty. A letter or an apostrophe next to it makes it part of a longer word ("did" is not in "didn't").
    public static func boldRange(of form: String, in text: String) -> Range<String.Index>? {
        guard !form.isEmpty else { return nil }
        var start = text.startIndex
        while start < text.endIndex, let found = text.range(of: form, options: .caseInsensitive, range: start..<text.endIndex) {
            let before = found.lowerBound > text.startIndex ? text[text.index(before: found.lowerBound)] : nil
            let after = found.upperBound < text.endIndex ? text[found.upperBound] : nil
            if !(before.map(isWordCharacter) ?? false), !(after.map(isWordCharacter) ?? false) { return found }
            start = text.index(after: found.lowerBound)
        }
        return nil
    }

    private static func isWordCharacter(_ character: Character) -> Bool {
        character.isLetter || character == "'" || character == "\u{2019}"
    }
}
