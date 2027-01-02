/// The letter on a book's generated cover: the first letter or digit of its title, after a leading "A", "An" or
/// "The" ("The Hobbit" → "H"), so that a shelf of "The …" titles doesn't show a row of identical T's. Quotes and other
/// marks before it are skipped ("\"Captains Courageous\"" → "C"); a title with no letter or digit has none.
public enum CoverInitial {
    public static func of(_ title: String) -> String {
        let words = title.split(whereSeparator: \.isWhitespace)
        let articles: Set<String> = ["a", "an", "the"]
        let start = words.count > 1 && articles.contains(words[0].lowercased()) ? Array(words.dropFirst()) : words
        guard let letter = start.joined(separator: " ").first(where: { $0.isLetter || $0.isNumber }) else { return "" }
        // One character: "ß" upper-cases to "SS", which would not fit the cover.
        let upper = String(letter).uppercased()
        return upper.count == 1 ? upper : String(letter)
    }
}
