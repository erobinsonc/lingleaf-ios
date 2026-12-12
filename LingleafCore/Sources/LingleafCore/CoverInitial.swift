/// The letter on a book's generated cover: the first letter of its title, after a leading "A", "An" or "The"
/// ("The Hobbit" → "H"), so that a shelf of "The …" titles doesn't show a row of identical T's.
public enum CoverInitial {
    public static func of(_ title: String) -> String {
        let words = title.split(whereSeparator: \.isWhitespace)
        if words.count > 1, ["a", "an", "the"].contains(words[0].lowercased()), let letter = words[1].first {
            return String(letter).uppercased()
        }
        return title.first(where: { !$0.isWhitespace }).map { String($0) } ?? ""
    }
}
