import Foundation

// The original stories shipped with the app (Resources/Books) and where the Library finds their copies.

/// The app's own stories.
public enum BundledStory {}

/// A story shipped with the app: its resource file name (without ".txt"), title and level.
public struct ShelfStory: Hashable, Sendable {
    public let resource: String
    public let title: String
    public let level: String
    /// Whether the story ships a senses file, `<resource>.senses.json` (SPEC S19).
    public let hasSenses: Bool

    public init(resource: String, title: String, level: String, hasSenses: Bool = true) {
        self.resource = resource
        self.title = title
        self.level = level
        self.hasSenses = hasSenses
    }
}

extension BundledStory {
    /// The original stories shipped with the app (resource file name, title, level), in the order the
    /// Library lists them on a first launch, top to bottom: A1 to C2. A story about people of an earlier one
    /// comes after it.
    public static let shelf: [ShelfStory] = [
        ShelfStory(resource: "the-red-boat", title: "The Red Boat", level: "A1"),
        ShelfStory(resource: "a-shoe-in-the-fridge", title: "A Shoe in the Fridge", level: "A1"),
        ShelfStory(resource: "an-empty-apartment", title: "An Empty Apartment", level: "A1"),
        ShelfStory(resource: "nours-long-race", title: "Nour's Long Race", level: "A1"),
        ShelfStory(resource: "a-day-at-the-market", title: "A Day at the Market", level: "A2"),
        ShelfStory(resource: "a-part-for-lila", title: "A Part for Lila", level: "A2"),
        ShelfStory(resource: "the-oven-next-door", title: "The Oven Next Door", level: "A2"),
        ShelfStory(resource: "the-tree-in-the-second-row", title: "The Tree in the Second Row", level: "A2"),
        ShelfStory(resource: "a-very-important-visitor", title: "A Very Important Visitor", level: "B1"),
        ShelfStory(resource: "the-beat-on-the-hill", title: "The Beat on the Hill", level: "B1"),
        ShelfStory(resource: "the-chess-table-by-the-lake", title: "The Chess Table by the Lake", level: "B1"),
        ShelfStory(resource: "the-lighthouse-keeper", title: "The Lighthouse Keeper", level: "B1"),
        ShelfStory(resource: "the-toy-hospital", title: "The Toy Hospital", level: "B1"),
        ShelfStory(resource: "the-dog-at-number-nineteen", title: "The Dog at Number Nineteen", level: "B1"),
        ShelfStory(resource: "the-ninth-of-march", title: "The Ninth of March", level: "B1"),
        ShelfStory(resource: "the-night-train-to-da-nang", title: "The Night Train to Da Nang", level: "B1"),
        ShelfStory(resource: "the-funicular-that-lost-its-voice", title: "The Funicular That Lost Its Voice", level: "B1"),
        ShelfStory(resource: "notes-on-the-fridge", title: "Notes on the Fridge", level: "B2"),
        ShelfStory(resource: "the-presentation-in-kisumu", title: "The Presentation in Kisumu", level: "B2"),
        ShelfStory(resource: "three-in-the-morning", title: "Three in the Morning", level: "B2"),
        ShelfStory(resource: "room-twelve", title: "Room Twelve", level: "B2"),
        ShelfStory(resource: "the-goalkeepers-notebook", title: "The Goalkeeper's Notebook", level: "B2"),
        ShelfStory(resource: "the-lamps-of-dunga-road", title: "The Lamps of Dunga Road", level: "B2"),
        ShelfStory(resource: "a-very-large-package", title: "A Very Large Package", level: "B2"),
        ShelfStory(resource: "the-color-of-thursdays", title: "The Color of Thursdays", level: "B2"),
        ShelfStory(resource: "a-number-in-osaka", title: "A Number in Osaka", level: "C1"),
        ShelfStory(resource: "an-apartment-full-of-notes", title: "An Apartment Full of Notes", level: "C1"),
        ShelfStory(resource: "lane-four", title: "Lane Four", level: "C1"),
        ShelfStory(resource: "the-lining", title: "The Lining", level: "C1"),
        ShelfStory(resource: "the-empty-bus", title: "The Empty Bus", level: "C1"),
        ShelfStory(resource: "five-minutes-maximum", title: "Five Minutes, Maximum", level: "C2"),
        ShelfStory(resource: "the-exit-interview", title: "The Exit Interview", level: "C2"),
        ShelfStory(resource: "the-second-violin", title: "The Second Violin", level: "C2"),
        ShelfStory(resource: "desk-three", title: "Desk Three", level: "C2"),
    ]

    /// The author the bundled stories are saved with: internal data that finds the library's copy of a shelf
    /// story, never shown (a row says "Our story"). The one place to change if the app is renamed.
    public static let author = "Lingleaf"

    /// CEFR levels, easiest first.
    public static let levels = ["A1", "A2", "B1", "B2", "C1", "C2"]

    /// The stories an install from before the app recorded what it had offered (0.5.1 or older) already got, by
    /// resource name: the first three, then the 18 with senses. One that is not in its library was deleted.
    static let firstThree = ["the-red-boat", "a-day-at-the-market", "the-lighthouse-keeper"]
    static let offeredBefore: Set<String> = Set(firstThree + [
        "a-shoe-in-the-fridge", "an-empty-apartment", "nours-long-race", "a-part-for-lila", "the-oven-next-door",
        "the-tree-in-the-second-row", "a-very-important-visitor", "the-beat-on-the-hill", "the-chess-table-by-the-lake",
        "notes-on-the-fridge", "the-presentation-in-kisumu", "three-in-the-morning", "a-number-in-osaka",
        "an-apartment-full-of-notes", "lane-four", "five-minutes-maximum", "the-exit-interview", "the-second-violin",
    ])

    /// Shelf stories at `level`, in order; a nil level keeps every story.
    public static func shelf(level: String?) -> [ShelfStory] {
        guard let level else { return shelf }
        return shelf.filter { $0.level == level }
    }

    /// The shelf story that `book` is the library's copy of: a book saved by the app from the shelf, never an
    /// import or a download that happens to have the same title.
    public static func shelfStory(for book: Book) -> ShelfStory? {
        guard book.author == author, book.gutenbergID == nil else { return nil }
        return shelf.first { $0.title == book.title }
    }

    /// The library's copy of the bundled story titled `title`, if the learner still has it.
    public static func libraryCopy(of title: String, in books: [Book]) -> Book? {
        books.first { $0.title == title && $0.author == author && $0.gutenbergID == nil }
    }
}
