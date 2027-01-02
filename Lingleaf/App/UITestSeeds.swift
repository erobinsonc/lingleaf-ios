#if DEBUG
import LingleafCore

/// UI tests and the screen tour only (debug builds, launch arguments): a story and saved words for
/// the screens of unsure readings, senses, expressions, corrections and Review (SPEC S3, S4, S7, S18).
extension Library {
    /// A short story with an unsure "left" ("Some left early.") and the expression "bound for".
    private static let testStory = """
    Some left early. The ship was bound for Spain.

    The wind blew all night.
    """

    /// The same unsure "left" in the middle of a longer text, low on the screen when the story opens.
    private static let lowWordStory: String = {
        let line = "The sun was warm and the street was quiet. People sat by the river and talked."
        return ([line, line, line, "Some left early."] + Array(repeating: line, count: 12)).joined(separator: "\n\n")
    }()

    /// What an install of 0.5.1 can hold (`-ui-testing-own-books`), before the app loads it: five classics it downloaded
    /// and two imported files, one of them half read.
    static func storeOwnBooksForUITests(in storage: Storage) {
        let classics = [
            (486, "Ozma of Oz", "L. Frank Baum", "B1"), (1874, "The Railway Children", "E. Nesbit", "B2"),
            (11, "Alice's Adventures in Wonderland", "Lewis Carroll", "B2"), (208, "Daisy Miller", "Henry James", "C1"),
            (209, "The Turn of the Screw", "Henry James", "C2"),
        ]
        var rows = classics.enumerated().map { index, book in
            #"{"id": "\#(index)", "title": "\#(book.1)", "author": "\#(book.2)", "fileName": "book-\#(index).txt", "paragraphCount": 3, "#
                + #""level": "\#(book.3)", "gutenbergID": \#(book.0), "progressParagraph": 0, "#
                + #""addedAt": "2026-10-0\#(index + 1)T10:00:00Z"}"#
        }
        rows.append(#"{"id": "5", "title": "My first letters", "author": "—", "fileName": "book-5.txt", "paragraphCount": 3, "#
            + #""addedAt": "2026-10-06T10:00:00Z", "progressParagraph": 0}"#)
        rows.append(#"{"id": "6", "title": "Recipes", "author": "—", "fileName": "book-6.txt", "paragraphCount": 3, "#
            + #""addedAt": "2026-10-07T10:00:00Z", "lastOpenedAt": "2026-10-08T10:00:00Z", "progressParagraph": 1}"#)
        for index in rows.indices { storage.write("book-\(index).txt", testStory + "\n\nThe ship came home.") }
        storage.write("books.json", "[" + rows.joined(separator: ",") + "]")
    }

    func seedForUITests(_ arguments: [String], offline: Bool) {
        let spanish: (String) -> String? = { offline ? nil : $0 }
        if arguments.contains("-ui-testing-removed-story"), let boat = BundledStory.libraryCopy(of: "The Red Boat", in: state.books) {
            deleteBook(boat.id)
        }
        if arguments.contains("-ui-testing-tour") {
            addBook(title: "Test Story", author: "Lingleaf", text: Self.testStory, level: "A1")
            // One spelling saved as two senses: Words shows "the wind" and "to wind".
            saveWord("wind", learned: false, translation: spanish("viento"), translationLanguage: "es",
                     context: "The wind blew all night.", sense: Sense.noun)
            saveWord("wind", learned: false, translation: spanish("enrollar, dar cuerda"), translationLanguage: "es",
                     context: "She wound the clock.", sense: Sense.verb)
        }
        if arguments.contains("-ui-testing-long-titles") {
            // Titles that wrap over several lines in the Library and at large text sizes.
            addBook(title: "The Extraordinary and Entirely True Adventures of a Very Patient Lighthouse Keeper and His Cat",
                    author: "Lingleaf", text: Self.testStory, level: "B1")
            addBook(title: "A Remarkably Long Title That Goes On and On", author: "Lingleaf", text: Self.testStory, level: "A2")
        }
        if arguments.contains("-ui-testing-low-word") {
            addBook(title: "Low Word", author: "Lingleaf", text: Self.lowWordStory, level: "A1")
        }
        if arguments.contains("-ui-testing-verbs") {
            // The regular twin of "lie" in a book, and a verb marked as known from its page's card (S24).
            addBook(title: "Two Friends", author: "Lingleaf", text: "The boy lied to his friend. They sat in the garden.", level: "A1")
            saveWord("take", learned: true, translation: "tomar", translationLanguage: "es", context: "She took the bus.",
                     sense: Sense.verb, form: "took", formRange: WordRange(4, 8))
        }
        if arguments.contains("-ui-testing-due-lie") {
            // A verb with a regular twin: Review's prompt shows its sentence (S7).
            saveWord("lie", learned: false, translation: "estar acostado, tumbarse", translationLanguage: "es",
                     context: "The cat likes to lie in the sun.", sense: Sense.verb)
            answerReview("lie", sense: Sense.verb, correct: false)
        }
        if arguments.contains("-ui-testing-due-unsure") {
            // Saved while its sentence didn't tell: Review shows both readings (S7).
            let meanings = [
                SavedMeaning(label: "to leave", sense: Sense.verb, base: "leave", text: "irse, salir", language: "es"),
                SavedMeaning(label: "the left", sense: Sense.noun, base: "left", text: "izquierda", language: "es"),
            ]
            saveWord("left", learned: false, translation: "irse, salir · izquierda", translationLanguage: "es",
                     context: "Some left early.", form: "left", formRange: WordRange(5, 9), meanings: meanings)
            answerReview("left", correct: false)
        }
        // Words saved before the table read their sentences: corrected once the app starts (S18).
        let old = [
            ("leave", "Turn left at the bank."), ("life", "Tom lives in a small house."), ("feel", "She wore a felt hat."),
            ("think", "They found it, the old thought."), ("wound", "She wound the clock."),
        ]
        let count = arguments.contains("-ui-testing-corrections-5") ? 5 : arguments.contains("-ui-testing-corrections-1") ? 1 : 0
        for (word, context) in old.prefix(count) {
            saveWord(word, learned: false, translation: spanish("ES: \(word)"), translationLanguage: "es", context: context)
        }
    }
}
#endif
