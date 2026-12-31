import XCTest
@testable import LingleafCore

/// A file that can't be read is never lost.
final class StorageFailureTests: XCTestCase {
    private var directory = FileManager.default.temporaryDirectory

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try FileManager.default.removeItem(at: directory) }

    private static let stories = [
        BundledStory(title: "The Red Boat", level: "A1", text: "One.\n\nTwo."),
        BundledStory(title: "A Day at the Market", level: "A2", text: "A short story."),
    ]

    private func url(_ name: String) -> URL { directory.appendingPathComponent(name) }

    private func launch(maxBytes: Int = Limits.maxBytes) -> Library {
        let library = Library(storage: FileStorage(directory: directory, maxBytes: maxBytes))
        library.load()
        library.seedIfNeeded { Self.stories }
        library.addNewStoriesIfNeeded { Self.stories }
        return library
    }

    func testABooksFileThatIsNotTextIsSetAsideBeforeTheNewStoriesAreSaved() throws {
        let damaged = Data([0x5B, 0xFF, 0xFE, 0x00])
        try Data("an older one".utf8).write(to: url("books.json.corrupt"))
        try damaged.write(to: url("books.json"))
        let library = launch()
        XCTAssertEqual(library.state.books.count, Self.stories.count)
        XCTAssertEqual(try Data(contentsOf: url("books.json.corrupt")), damaged)
        XCTAssertNotEqual(try Data(contentsOf: url("books.json")), damaged, "the library is saved again")
    }

    func testAFileOverTheLimitIsSetAsideWhole() throws {
        let large = Data(repeating: 0x20, count: 3_000)
        try large.write(to: url("words.json"))
        let library = launch(maxBytes: 2_000)
        library.saveWord("sea", learned: false)
        XCTAssertEqual(try Data(contentsOf: url("words.json.corrupt")), large)
        XCTAssertNotNil(FileStorage(directory: directory).read("words.json"))
    }

    /// iOS can start the app before the first unlock after a restart, and the learner then opens that same process.
    func testALockedFileIsNotWrittenOverAndIsReadWhenItCanBe() {
        let storage = MemoryStorage()
        let before = Library(storage: storage)
        before.load()
        before.seedIfNeeded { Self.stories }
        before.saveWord("sea", learned: false)
        let mine = before.addBook(title: "Mine", author: "—", text: "Text.")
        let saved = storage.files

        // The mark of the stories too: it must not read as "never had them".
        storage.locked = ["books.json", "words.json", "seeded"]
        let library = Library(storage: storage)
        library.load()
        library.seedIfNeeded { Self.stories }
        library.addNewStoriesIfNeeded { Self.stories }
        XCTAssertTrue(library.hasLockedFiles)
        XCTAssertTrue(library.state.books.isEmpty, "no stories while what the library holds is not known")
        XCTAssertNil(library.beginCorrections(), "words that can't be read don't count as none left to correct")
        library.addBook(title: "Another", author: "—", text: "Text.")
        library.saveWord("boat", learned: false)
        library.updateSettings { $0.dailyGoalMinutes = 25 }
        XCTAssertEqual(storage.files["books.json"], saved["books.json"])
        XCTAssertEqual(storage.files["words.json"], saved["words.json"])
        XCTAssertNotEqual(storage.files["settings.json"], saved["settings.json"], "the files that can be read are saved")

        library.reloadIfLocked { Self.stories }
        XCTAssertTrue(library.hasLockedFiles, "still locked")
        XCTAssertNotNil(library.state.word("boat"), "what is on screen stays")
        storage.locked = []
        library.reloadIfLocked { Self.stories }
        XCTAssertFalse(library.hasLockedFiles)
        XCTAssertNotNil(library.state.books.first { $0.id == mine.id })
        XCTAssertEqual(library.state.books.count, Self.stories.count + 1, "each story once")
        XCTAssertEqual(library.state.words.map(\.word), ["sea"])
        XCTAssertEqual(library.state.settings.dailyGoalMinutes, 25)
        library.saveWord("boat", learned: false)
        library.reloadIfLocked { [] }
        XCTAssertEqual(library.state.words.count, 2, "with nothing locked it changes nothing")
        XCTAssertNotEqual(storage.files["words.json"], saved["words.json"])
    }

    func testAMarkThatCannotBeReadIsNotAFirstLaunch() {
        let storage = MemoryStorage()
        storage.files["seeded"] = "1"
        storage.locked = ["seeded"]
        let library = Library(storage: storage)
        library.load()
        library.seedIfNeeded { Self.stories }
        XCTAssertTrue(library.state.books.isEmpty)
    }

    func testUndoKeepsTheCorrectionsWhileTheWordsAreLocked() {
        let storage = MemoryStorage()
        storage.files["corrections.json"] = #"{"corrections": [{"from": "left", "to": "leave"}], "changes": []}"#
        storage.files["words.json"] = "[]"
        storage.locked = ["words.json"]
        let library = Library(storage: storage)
        library.load()
        XCTAssertTrue(library.state.corrections.isEmpty, "nothing on screen offers an Undo that can't work")
        XCTAssertEqual(library.undoCorrections(), 0)
        XCTAssertNotNil(storage.files["corrections.json"], "it can still be undone later")
        storage.locked = []
        library.reloadIfLocked { [] }
        XCTAssertFalse(library.state.corrections.isEmpty)
    }

    func testCorrectionsWaitWhileTheirMarkIsLocked() {
        let storage = MemoryStorage()
        storage.files[Library.correctionsDone] = "done"
        storage.locked = [Library.correctionsDone]
        let library = Library(storage: storage)
        library.load()
        library.saveWord("sea", learned: false)
        XCTAssertNil(library.beginCorrections())
        XCTAssertEqual(storage.files[Library.correctionsDone], "done")
    }

    func testOpeningABookNeverWritesOverAnotherFile() throws {
        let storage = MemoryStorage()
        let before = Library(storage: storage)
        before.load()
        before.saveWord("sea", learned: false, context: "The sea.")
        // Invisible formatting is what makes the app store a book's text again.
        let words = try XCTUnwrap(storage.files["words.json"]).replacingOccurrences(of: "The sea.", with: "The \u{200B}sea.")
        XCTAssertTrue(words.contains("\u{200B}"))
        storage.files["words.json"] = words
        storage.files["books.json"] = #"[{"id": "1", "title": "X", "author": "—", "fileName": "words.json", "paragraphCount": 1, "#
            + #""addedAt": "2026-10-01T10:00:00Z", "progressParagraph": 0}]"#
        let library = Library(storage: storage)
        library.load()
        XCTAssertFalse(library.openBook("1").isEmpty)
        XCTAssertEqual(storage.files["words.json"], words)
    }

    /// A folder at the name stands for a file that is there and can't be read (permissions don't stop root).
    func testTheFileStorageTellsWhatIsAtAName() throws {
        try FileManager.default.createDirectory(at: url("books.json"), withIntermediateDirectories: false)
        let files = FileStorage(directory: directory)
        guard case .locked = files.stored("books.json") else { return XCTFail("there, and can't be read") }
        guard case .none = files.stored("missing.json") else { return XCTFail("nothing there") }
        guard case .none = files.stored("../books.json") else { return XCTFail("not one of the app's names") }
        XCTAssertFalse(files.setAside("missing.json"))
        XCTAssertFalse(files.setAside("../books.json"))
    }

    func testAFileThatCannotBeSetAsideIsNotWrittenOver() throws {
        try Data("not json".utf8).write(to: url("words.json"))
        try FileManager.default.createDirectory(at: url("words.json.corrupt"), withIntermediateDirectories: false)
        let library = launch()
        XCTAssertTrue(library.hasLockedFiles)
        library.saveWord("sea", learned: false)
        XCTAssertEqual(try Data(contentsOf: url("words.json")), Data("not json".utf8))
    }

    // MARK: Grammar progress

    func testGrammarProgressThatCannotBeReadNowIsNotWrittenOver() throws {
        let rule = try XCTUnwrap(GrammarRules.shared.rule(id: "time-prepositions"))
        let store = GrammarStore(directory: directory)
        store.opened(rule)
        let saved = try Data(contentsOf: url("tips.json"))
        try FileManager.default.moveItem(at: url("tips.json"), to: url("kept"))
        try FileManager.default.createDirectory(at: url("tips.json"), withIntermediateDirectories: false)
        let early = GrammarStore(directory: directory)
        XCTAssertTrue(early.isLocked)
        early.opened(rule)
        XCTAssertFalse(early.save())
        early.reloadIfLocked()
        XCTAssertTrue(early.isLocked, "still locked")
        try FileManager.default.removeItem(at: url("tips.json"))
        try saved.write(to: url("tips.json"))
        early.reloadIfLocked()
        XCTAssertFalse(early.isLocked)
        XCTAssertEqual(early.progress, store.progress)
        XCTAssertTrue(early.save())
    }

    func testDamagedGrammarProgressIsSetAside() throws {
        try Data("not json".utf8).write(to: url("tips.json"))
        let store = GrammarStore(directory: directory)
        XCTAssertFalse(store.isLocked)
        XCTAssertEqual(try Data(contentsOf: url("tips.json.corrupt")), Data("not json".utf8))
        XCTAssertTrue(store.save())
    }

    func testAHostileBooksFileNeitherCrashesNorDeletesTheWords() {
        let storage = MemoryStorage()
        storage.files["words.json"] = "[]"
        storage.files["books.json"] = #"[{"id": "1", "title": "X", "author": "—", "fileName": "words.json", "paragraphCount": "#
            + "\(Int.min)" + #", "addedAt": "2026-10-01T10:00:00Z", "progressParagraph": 9, "furthestParagraph": 9}]"#
        let library = Library(storage: storage)
        library.load()
        XCTAssertEqual(library.state.books.first?.progressParagraph, 0)
        XCTAssertEqual(library.state.books.first?.furthestParagraph, 0)
        library.deleteBook("1")
        XCTAssertTrue(library.state.books.isEmpty)
        XCTAssertEqual(storage.files["words.json"], "[]")
    }
}
