import XCTest
@testable import LingleafCore

/// The app's own stories in the library: given once, removed and put back (SPEC S1, S9).
final class OwnStoriesTests: XCTestCase {
    private final class MemoryStorage: Storage {
        var files: [String: String] = [:]
        func read(_ name: String) -> String? { files[name] }
        func write(_ name: String, _ content: String) { files[name] = content }
        func delete(_ name: String) { files[name] = nil }
    }

    private let storage = MemoryStorage()
    private var now = Date(timeIntervalSince1970: 1_800_000_000)
    private let titles = BundledStory.shelf.map(\.title)

    private func library() -> Library {
        let library = Library(storage: storage, now: { self.now })
        library.load()
        return library
    }

    /// A library that got every story.
    private func seeded() -> Library {
        let library = library()
        library.addNewStories { _ in "One.\n\nTwo.\n\nThree." }
        return library
    }

    private func story(_ title: String) throws -> ShelfStory { try XCTUnwrap(BundledStory.shelf.first { $0.title == title }) }

    private func copy(_ title: String, in library: Library) throws -> Book {
        try XCTUnwrap(BundledStory.libraryCopy(of: title, in: library.state.books))
    }

    func testTheShelfIsInOrderOfLevelAndNamesEachStoryOnce() {
        let order = BundledStory.shelf.map { BundledStory.levels.firstIndex(of: $0.level) ?? -1 }
        XCTAssertEqual(order, order.sorted(), "A1 to C2")
        XCTAssertFalse(order.contains(-1), "a level the app knows")
        XCTAssertEqual(Set(order).count, BundledStory.levels.count, "every level has a story")
        XCTAssertEqual(Set(BundledStory.shelf.map(\.resource)).count, BundledStory.shelf.count)
        XCTAssertEqual(Set(titles).count, titles.count)
        XCTAssertEqual(BundledStory.shelf(level: nil), BundledStory.shelf)
        XCTAssertTrue(BundledStory.shelf(level: "C3").isEmpty)
        XCTAssertTrue(BundledStory.offeredBefore.isSubset(of: BundledStory.shelf.map(\.resource)))
        XCTAssertEqual(BundledStory.offeredBefore.count, 21, "what 0.5.1 shipped")
    }

    func testAFirstLaunchGivesEveryStoryOnce() {
        let first = seeded()
        XCTAssertEqual(first.state.stories(level: nil).map(\.title), titles)
        XCTAssertEqual(first.state.stories(level: "A1").first?.title, "The Red Boat")
        XCTAssertEqual(first.state.stories(level: "C2").map(\.title), BundledStory.shelf(level: "C2").map(\.title))
        XCTAssertEqual(Set(first.state.books.map(\.id)).count, titles.count, "each book has its own id")
        XCTAssertEqual(first.state.books.first?.paragraphCount, 3)
        XCTAssertTrue(first.state.ownBooks.isEmpty)
        XCTAssertTrue(first.state.removedStories.isEmpty)
        let again = library()
        again.addNewStories { _ in XCTFail("nothing new to read"); return nil }
        XCTAssertEqual(again.state.books, first.state.books)
    }

    func testAStoryThatCannotBeReadIsTriedAgainAtTheNextLaunch() {
        let first = library()
        first.addNewStories { $0.title == "Lane Four" ? nil : "Text." }
        XCTAssertEqual(first.state.books.count, titles.count - 1)
        XCTAssertTrue(first.state.removedStories.isEmpty, "never given, so not removed")
        let next = library()
        next.addNewStories { _ in "Text." }
        XCTAssertEqual(next.state.stories(level: nil).map(\.title), titles)
    }

    /// An install of 0.5.1 or older has marks instead of a record.
    private func oldInstall(_ stories: [ShelfStory], v2: Bool, without: [String] = []) {
        let old = library()
        for story in stories.reversed() where !without.contains(story.title) {
            old.addBook(title: story.title, author: BundledStory.author, text: "One.\n\nTwo.", level: story.level)
        }
        storage.files["seeded"] = "1"
        if v2 { storage.files["seeded-stories-v2"] = "1" }
    }

    func testAnUpdateGivesOnlyTheStoriesTheInstallNeverHad() throws {
        let had = BundledStory.shelf.filter { BundledStory.offeredBefore.contains($0.resource) }
        oldInstall(had, v2: true, without: ["The Red Boat", "Lane Four"])
        let before = library()
        let mine = before.addBook(title: "My Book", author: "—", text: "Hello.")
        let updated = library()
        updated.addNewStories { _ in "Text." }
        XCTAssertEqual(updated.state.removedStories.map(\.title), ["The Red Boat", "Lane Four"], "deleted ones stay out")
        XCTAssertEqual(updated.state.books.count, titles.count - 2 + 1)
        XCTAssertEqual(updated.state.ownBooks.map(\.id), [mine.id])
        XCTAssertTrue(before.state.books.allSatisfy { updated.state.books.contains($0) }, "every book is as it was")
        // One deleted before removed stories kept their place starts again at its beginning.
        let back = updated.restoreStory(try story("The Red Boat")) { "One." }
        XCTAssertEqual(back?.title, "The Red Boat")
        XCTAssertEqual(back?.progressParagraph, 0)
        XCTAssertEqual(updated.state.removedStories.map(\.title), ["Lane Four"])
    }

    func testAnInstallFromBeforeTheStoriesWithSensesGetsAllButTheFirstThree() {
        oldInstall(BundledStory.shelf.filter { BundledStory.firstThree.contains($0.resource) }, v2: false, without: ["The Lighthouse Keeper"])
        let updated = library()
        updated.addNewStories { _ in "Text." }
        XCTAssertEqual(updated.state.removedStories.map(\.title), ["The Lighthouse Keeper"])
        XCTAssertEqual(updated.state.stories(level: nil).count, titles.count - 1)
    }

    func testARemovedStoryKeepsItsPlaceAndComesBack() throws {
        let library = seeded()
        let boat = try copy("The Red Boat", in: library)
        _ = library.openBook(boat.id)
        library.updateProgress(boat.id, paragraph: 2)
        let read = try copy("The Red Boat", in: library)
        library.deleteBook(boat.id)
        XCTAssertNil(library.state.books.first { $0.id == boat.id })
        XCTAssertNil(library.state.lastOpened, "a removed story is not offered under Continue reading")
        XCTAssertEqual(library.state.removedStories.map(\.title), ["The Red Boat"])
        XCTAssertNotNil(storage.files[boat.fileName], "its text stays: its place is a place in it")

        let restarted = self.library()
        restarted.addNewStories { _ in XCTFail("it was given already"); return nil }
        XCTAssertEqual(restarted.state.removedStories.map(\.title), ["The Red Boat"], "it does not come back by itself")
        let back = restarted.restoreStory(try story("The Red Boat")) { XCTFail("its own copy is still there"); return nil }
        XCTAssertEqual(back, read, "same id, same place")
        XCTAssertEqual(self.library().state.books.last, read)
        XCTAssertTrue(self.library().state.removedStories.isEmpty)
        XCTAssertEqual(restarted.restoreStory(try story("The Red Boat")) { nil }, read, "putting it back twice changes nothing")
        XCTAssertEqual(restarted.state.books.count, titles.count)
    }

    func testAStoryWhoseTextIsLostComesBackFromTheAppOrStaysRemoved() throws {
        let library = seeded()
        let boat = try copy("The Red Boat", in: library)
        library.deleteBook(boat.id)
        storage.files[boat.fileName] = nil
        XCTAssertNil(library.restoreStory(try story("The Red Boat")) { nil })
        XCTAssertEqual(library.state.removedStories.map(\.title), ["The Red Boat"])
        XCTAssertEqual(library.restoreStory(try story("The Red Boat")) { "One." }?.paragraphCount, 1)
    }

    func testALearnersBookIsDeletedForGoodWhateverItsTitle() throws {
        let library = seeded()
        let imported = library.addBook(title: "The Red Boat", author: "—", text: "Text.")
        let second = library.addBook(title: "The Red Boat", author: BundledStory.author, text: "Text.")
        XCTAssertNil(BundledStory.shelfStory(for: imported), "an import with a story's title is not the story")
        XCTAssertEqual(Set(library.state.ownBooks.map(\.id)), [imported.id, second.id], "a second copy is not hidden either")
        XCTAssertEqual(library.state.books.filter(library.state.isOwnStory).count, titles.count - 1,
                       "with two copies of a story, removing one is for good")
        XCTAssertFalse(library.state.isOwnStory(second))
        for book in [imported, second] {
            library.deleteBook(book.id)
            XCTAssertNil(storage.files[book.fileName])
        }
        XCTAssertTrue(library.state.removedStories.isEmpty)
        XCTAssertEqual(library.state.stories(level: nil).count, titles.count)
        library.deleteBook("no such book")
        XCTAssertEqual(library.state.books.count, titles.count)
    }

    /// Books downloaded by 0.5.1 or older stay, open without a connection and are the learner's own.
    func testADownloadedClassicStaysWithItsPlace() throws {
        storage.files["books.json"] = """
        [{"id": "1-0", "title": "Ozma of Oz", "author": "L. Frank Baum", "fileName": "book-1-0.txt", "paragraphCount": 3,
          "level": "B1", "gutenbergID": 486, "addedAt": "2026-10-01T10:00:00Z", "lastOpenedAt": "2026-10-02T10:00:00Z",
          "progressParagraph": 1}]
        """
        storage.files["book-1-0.txt"] = "One.\n\nTwo.\n\nThree."
        storage.files["seeded"] = "1"
        storage.files["seeded-stories-v2"] = "1"
        let library = library()
        library.addNewStories { _ in "Text." }
        let classic = try XCTUnwrap(library.state.ownBooks.first)
        XCTAssertEqual(library.state.ownBooks.count, 1)
        XCTAssertEqual(classic.gutenbergID, 486)
        XCTAssertEqual(classic.progressParagraph, 1)
        XCTAssertNil(BundledStory.shelfStory(for: classic))
        XCTAssertEqual(library.openBook(classic.id), ["One.", "Two.", "Three."])
        XCTAssertEqual(self.library().state.ownBooks.first?.gutenbergID, 486, "saved again as it was")
    }

    func testTheLearnersBooksAreListedByLastUse() {
        let library = seeded()
        let old = library.addBook(title: "Old", author: "—", text: "Text.")
        now += 60
        let new = library.addBook(title: "New", author: "—", text: "Text.")
        let twin = library.addBook(title: "Twin", author: "—", text: "Text.")
        XCTAssertEqual(library.state.ownBooks.map(\.title), ["Twin", "New", "Old"], "added at the same time: the later one first")
        now += 60
        _ = library.openBook(old.id)
        XCTAssertEqual(library.state.ownBooks.map(\.id), [old.id, twin.id, new.id])
    }

    func testAnOddRecordOfRemovedStoriesIsBroughtIntoLine() throws {
        let library = seeded()
        let boat = try copy("The Red Boat", in: library)
        // Cut short between the two files: the story is in both, and the library's copy counts.
        storage.files["removed-stories.json"] = storage.files["books.json"]
        storage.files["offered-stories.json"] = #"["the-red-boat", "../secret", "no-such-story"]"#
        let loaded = self.library()
        XCTAssertTrue(loaded.state.removedBooks.isEmpty)
        XCTAssertEqual(loaded.state.offeredStories, ["the-red-boat"])
        loaded.addNewStories { _ in "Text." }
        XCTAssertEqual(loaded.state.books.count, titles.count, "none is given twice")
        XCTAssertEqual(try copy("The Red Boat", in: loaded).id, boat.id)
        // A record that can't be read is kept aside, and the marks say what the install had.
        storage.files["offered-stories.json"] = "not json"
        storage.files["seeded-stories-v2"] = "1"
        let recovered = self.library()
        recovered.addNewStories { _ in "Text." }
        XCTAssertEqual(recovered.state.books.count, titles.count)
        XCTAssertEqual(storage.files["offered-stories.json.corrupt"], "not json")
    }

    func testTheChosenLevelIsKeptAndOnlyARealLevelCounts() {
        let library = library()
        library.updateSettings { $0.storyLevel = "B2" }
        XCTAssertEqual(self.library().state.settings.storyLevel, "B2")
        for odd in [#"{"storyLevel": "Z9"}"#, #"{"storyLevel": 3}"#, "{}"] {
            storage.files["settings.json"] = odd
            XCTAssertNil(self.library().state.settings.storyLevel, odd)
        }
    }
}
