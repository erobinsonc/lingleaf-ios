/// How high the word card opens (SPEC S3), in points.
public enum CardHeight {
    /// The most of the reader that a card covers when it opens: the tapped word stays in view above it (SPEC S17).
    public static let largestShare = 0.7
    /// "Read from here" (47 pt) and the space under it.
    public static let readFromHere = 57.0

    /// The height that shows everything down to "Read from here" (`essentials`, buttons included). When that is more than
    /// the card may cover, the edge falls above "Read from here", never through it: it is whole after a short scroll.
    /// Nil when there is nothing to go by.
    public static func opening(essentials: Double, reader: Double) -> Double? {
        guard essentials > readFromHere, essentials.isFinite, reader > 0, reader.isFinite else { return nil }
        let most = reader * largestShare
        return essentials <= most ? essentials : min(most, essentials - readFromHere)
    }

    /// How low the tapped word may start and still stand clear above the highest card: a quarter of the reader, less when the
    /// learner reads in large text (two lines of it must fit between the word and the card). Below it, the reader scrolls.
    public static func lowestWord(reader: Double, textSize: Double) -> Double {
        min(reader * 0.25, reader * (1 - largestShare) - 2 * 1.35 * textSize)
    }
}
