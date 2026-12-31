import XCTest
@testable import LingleafCore

/// A file that can't be read is never lost: the app saves at launch when an update brings stories, before the learner
/// does anything.
final class StorageFailureTests: XCTestCase {
    private var directory = FileManager.default.temporaryDirectory

    override func setUpWithError() throws {
        directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    override func tearDownWithError() throws { try FileManager.default.removeItem(at: directory) }

    private func url(_ name: String) -> URL { directory.appendingPathComponent(name) }

    private func launch(maxBytes: Int = Limits.maxBytes) -> Library {
        let library = Library(storage: FileStorage(directory: directory, maxBytes: maxBytes))
        library.load()
        library.addNewStories { "The text of \($0.title)." }
        return library
    }

    func testABooksFileThatIsNotTextIsSetAsideBeforeTheNewStoriesAreSaved() throws {
        let damaged = Data([0x5B, 0xFF, 0xFE, 0x00])
        try Data("an older one".utf8).write(to: url("books.json.corrupt"))
        try damaged.write(to: url("books.json"))
        let library = launch()
        XCTAssertEqual(library.state.books.count, BundledStory.shelf.count)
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

    /// A folder at the name stands for any file that is there and can't be read (permissions don't stop root).
    func testAFileThatCannotBeReadNowIsNotWrittenOver() throws {
        let storage = LockedBooks()
        let library = Library(storage: storage)
        library.load()
        library.addNewStories { _ in "Text." }
        XCTAssertTrue(library.state.books.isEmpty, "no stories while what the library holds is not known")
        library.addBook(title: "Mine", author: "—", text: "Text.")
        library.saveWord("sea", learned: false)
        XCTAssertEqual(storage.files["books.json"], "[]", "left as it was")
        XCTAssertNotNil(storage.files["words.json"], "the other files are saved")
        storage.isLocked = false
        library.load()
        library.addNewStories { _ in "Text." }
        XCTAssertEqual(library.state.books.count, BundledStory.shelf.count, "the next launch gives them")

        try FileManager.default.createDirectory(at: url("books.json"), withIntermediateDirectories: false)
        let files = FileStorage(directory: directory)
        XCTAssertEqual(files.afterFailedRead("books.json"), .occupied)
        XCTAssertEqual(files.afterFailedRead("missing.json"), .free)
        XCTAssertEqual(files.afterFailedRead("../books.json"), .free)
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

    /// `books.json` is there and can't be read, as before the first unlock after a restart.
    private final class LockedBooks: Storage {
        var files = ["books.json": "[]"]
        var isLocked = true

        func read(_ name: String) -> String? { isLocked && name == "books.json" ? nil : files[name] }
        func write(_ name: String, _ content: String) { files[name] = content }
        func delete(_ name: String) { files[name] = nil }
        func afterFailedRead(_ name: String) -> FailedRead { isLocked && name == "books.json" ? .occupied : .free }
    }
}
