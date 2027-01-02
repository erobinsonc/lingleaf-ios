import XCTest

/// The Library's sections (SPEC S1, S9, S13): the app's own stories by level, removing one and putting it back, and the
/// learner's own books after an update.
final class LibraryStoriesUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
    }

    private func launch(_ arguments: [String] = []) {
        app.terminate()
        app.launchArguments = ["-ui-testing"] + arguments + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
    }

    /// The first row whose label starts with `title`, wherever it is in the list.
    private func row(_ title: String) -> XCUIElement {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
    }

    private func scroll(to element: XCUIElement) {
        _ = element.waitForExistence(timeout: 5)
        app.scroll(to: element, swipes: 20)
        XCTAssertTrue(element.waitForExistence(timeout: 5), "\(element) is in the list")
    }

    /// Opens the level menu and picks the entry whose label starts with `level`.
    private func choose(_ level: String) {
        let menu = app.buttons["library-level"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "the level menu is the first row of Our stories")
        app.scroll(to: menu, swipes: 4)
        menu.tap()
        let isEntry = NSPredicate(format: "label BEGINSWITH %@ AND NOT (identifier == %@)", level, "library-level")
        let entry = app.buttons.matching(isEntry).firstMatch
        XCTAssertTrue(entry.waitForExistence(timeout: 5), "\(level) is in the menu")
        entry.tap()
    }

    func testTheLevelMenuShowsTheStoriesOfThatLevel() {
        launch()
        XCTAssertTrue(row("The Red Boat").waitForExistence(timeout: 10))
        XCTAssertTrue(row("The Red Boat").label.contains("Beginner"), "a story says its level in words")
        XCTAssertFalse(app.tabBars.buttons["Discover"].exists)
        XCTAssertFalse(app.staticTexts["Your books"].exists, "no empty section for a learner without books")
        choose("C2")
        XCTAssertTrue(row("The Second Violin").waitForExistence(timeout: 5), "the C2 stories show")
        XCTAssertTrue(row("The Red Boat").waitForNonExistence(timeout: 5), "and only those")
        let notice = app.staticTexts[LingleafUITests.storiesNoticeText]
        scroll(to: notice)
        XCTAssertTrue(app.buttons["library-import"].exists, "importing a book is offered below the stories")
        choose("All levels")
        XCTAssertTrue(row("The Red Boat").waitForExistence(timeout: 5), "every level again")
        row("The Red Boat").tap()
        XCTAssertTrue(app.links.firstMatch.waitForExistence(timeout: 10), "a tap on the row opens the story")
    }

    func testARemovedStoryCanBePutBack() {
        launch()
        let boat = row("The Red Boat")
        XCTAssertTrue(boat.waitForExistence(timeout: 10))
        boat.swipeLeft()
        app.buttons["Remove"].firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Remove story?"].waitForExistence(timeout: 5), "it asks first")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "You can put it back")).firstMatch.exists)
        app.buttons.matching(identifier: "Remove").allElementsBoundByIndex.last { $0.isHittable }?.tap()
        XCTAssertTrue(boat.waitForNonExistence(timeout: 5), "the story left the list")

        choose("A1")
        let removed = app.buttons["library-removed-stories"]
        scroll(to: removed)
        removed.tap()
        XCTAssertTrue(app.navigationBars["Removed stories"].waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(app.buttons["Put back The Red Boat"].frame.height, 44)
        app.buttons["Put back The Red Boat"].tap()
        XCTAssertTrue(app.staticTexts["All our stories are in your library."].waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.swipeDown()
        XCTAssertTrue(boat.waitForExistence(timeout: 5), "it is back in its place")
        XCTAssertFalse(app.buttons["library-removed-stories"].exists)
    }

    /// A learner who comes from 0.5.1 with five downloaded classics and two imported books keeps them all.
    func testBooksFromAnEarlierVersionStay() {
        launch(["-ui-testing-own-books"])
        XCTAssertTrue(app.staticTexts["Your books"].waitForExistence(timeout: 10))
        XCTAssertTrue(row("Recipes").exists, "the last opened one shows")
        XCTAssertEqual(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Recipes")).count, 1,
                       "under Continue reading only, not twice in a row")
        app.buttons["library-see-all"].tap()
        for title in ["Ozma of Oz", "The Railway Children", "Alice's Adventures in Wonderland", "Daisy Miller", "The Turn of the Screw",
                      "My first letters", "Recipes"] {
            scroll(to: row(title))
        }
        let classic = row("Daisy Miller")
        app.swipeDown()
        scroll(to: classic)
        classic.swipeLeft()
        app.buttons["Delete"].firstMatch.tap()
        let warning = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "You can't download it again")).firstMatch
        XCTAssertTrue(warning.waitForExistence(timeout: 5), "a classic can't be downloaded again: the question says so")
        app.buttons.matching(identifier: "Delete").allElementsBoundByIndex.last { $0.isHittable }?.tap()
        XCTAssertTrue(classic.waitForNonExistence(timeout: 5))
        row("Ozma of Oz").tap()
        XCTAssertTrue(app.links.firstMatch.waitForExistence(timeout: 10), "a downloaded classic opens")
    }

    /// iOS closes an app in the background without a word (SPEC S2): the place reached is there when it opens again.
    func testThePlaceStaysWhenTheAppIsClosedInTheBackground() {
        let folder = "-ui-testing-folder=\(UUID().uuidString)"
        func openTheStory() {
            launch([folder])
            XCTAssertTrue(row("The Red Boat").waitForExistence(timeout: 10))
            row("The Red Boat").tap()
            XCTAssertTrue(app.links.firstMatch.waitForExistence(timeout: 10))
            // The reader goes to the saved place, and only then counts where the learner scrolls.
            RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        }
        /// How much has been read, in percent.
        func progress() -> Int {
            let value = app.progressIndicators["Reading progress"].firstMatch.value as? String ?? ""
            return Int(value.filter(\.isNumber)) ?? -1
        }
        /// A word that only the story's first paragraph has is on screen.
        func isAtTheBeginning() -> Bool {
            let word = app.links["brown"].firstMatch
            return word.exists && word.isHittable
        }
        openTheStory()
        XCTAssertTrue(isAtTheBeginning())
        let start = progress()
        XCTAssertGreaterThan(start, 0, "the bar says a percentage")
        XCTAssertLessThan(start, 100, "the end of the story is below the screen: not read yet")
        app.swipeUp()
        app.swipeUp()
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        let reached = progress()
        XCTAssertGreaterThan(reached, start, "the story is longer than the screen")
        XCUIDevice.shared.press(.home)
        let left = expectation(for: NSPredicate { app, _ in (app as? XCUIApplication)?.state != .runningForeground }, evaluatedWith: app)
        wait(for: [left], timeout: 10)
        openTheStory()
        XCTAssertGreaterThanOrEqual(progress(), reached)
        XCTAssertFalse(isAtTheBeginning(), "it opens where the learner was, not only with its bar as it was")
        for _ in 0..<4 { app.swipeUp() }
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        XCTAssertEqual(progress(), 100, "the last paragraph is on screen: the story is read")
    }

    /// A small scroll by hand leaves the sentence being read on screen: the reader goes on following the voice (SPEC S6).
    func testReadingAloudIsFollowedAfterASmallScroll() {
        // The largest text: the story's first two paragraphs fill the screen.
        launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"])
        scroll(to: row("The Red Boat"))
        row("The Red Boat").tap()
        // Near the start of the third, fourth and fifth paragraphs, and not before.
        let words = ["sees", "Look", "barks"]
        func isFurtherOn() -> Bool { words.contains { app.links[$0].firstMatch.exists && app.links[$0].firstMatch.isHittable } }
        let house = app.links["house"].firstMatch
        XCTAssertTrue(house.waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        XCTAssertFalse(isFurtherOn(), "the third paragraph is below the screen")
        app.buttons["Read aloud"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 5))
        let top = house.frame.minY
        let middle = app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
        middle.press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.46)),
                     withVelocity: .slow, thenHoldForDuration: 0.2)
        XCTAssertLessThan(house.frame.minY, top, "the hand moved the text")
        XCTAssertFalse(isFurtherOn(), "still below the screen: the scroll was a small one")
        let deadline = Date().addingTimeInterval(60)
        while Date() < deadline, !isFurtherOn() { RunLoop.current.run(until: Date().addingTimeInterval(0.5)) }
        XCTAssertTrue(isFurtherOn(), "the text went on with the voice")
    }

    /// Paused and scrolled away by hand: Play brings the sentence it reads back on screen (SPEC S6).
    func testPlayBringsTheSentenceBackOnScreen() {
        launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])
        scroll(to: row("The Red Boat"))
        row("The Red Boat").tap()
        // Words that only the story's first two paragraphs have.
        let words = ["ten", "brown", "morning", "warm", "blue", "waves"]
        func isAtTheVoice() -> Bool { words.contains { app.links[$0].firstMatch.exists && app.links[$0].firstMatch.isHittable } }
        XCTAssertTrue(app.links["brown"].firstMatch.waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        app.buttons["Read aloud"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 5))
        // Repeating, the voice stays on its sentence: only Play can bring the text back.
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Repeat sentence")).firstMatch.tap()
        XCTAssertTrue(app.staticTexts["Repeating 1 sentence"].waitForExistence(timeout: 5))
        app.buttons["Pause"].tap()
        XCTAssertTrue(app.buttons["Play"].waitForExistence(timeout: 5))
        for _ in 0..<3 { app.swipeUp() }
        XCTAssertFalse(isAtTheVoice(), "the paused sentence is off the screen")
        app.buttons["Play"].tap()
        let deadline = Date().addingTimeInterval(10)
        while Date() < deadline, !isAtTheVoice() { RunLoop.current.run(until: Date().addingTimeInterval(0.5)) }
        XCTAssertTrue(isAtTheVoice(), "Play shows the sentence it reads")
        // Once it went back to where the hand had left it, as soon as the scroll ended.
        RunLoop.current.run(until: Date().addingTimeInterval(2))
        XCTAssertTrue(isAtTheVoice(), "and the text stays there")
    }

    /// A word tapped while reading aloud moves up, clear of its card (SPEC S17), and the sentence being read doesn't bring it
    /// down again.
    func testAWordTappedWhileReadingAloudStaysAboveItsCard() {
        launch()
        scroll(to: row("The Red Boat"))
        row("The Red Boat").tap()
        let word = app.links["barks"].firstMatch
        XCTAssertTrue(word.waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        app.buttons["Read aloud"].tap()
        XCTAssertTrue(app.buttons["Pause"].waitForExistence(timeout: 5))
        let height = app.windows.firstMatch.frame.height
        XCTAssertGreaterThan(word.frame.midY, height * 0.45, "its card would cover it")
        word.tap()
        XCTAssertTrue(app.buttons["Save word"].waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(2))
        // The text is out of reach behind the card: it is measured once the card is closed, and nothing moves it then.
        app.buttons["I know it"].tap()
        XCTAssertTrue(app.buttons["I know it"].waitForNonExistence(timeout: 10), "the card closes")
        XCTAssertLessThan(word.frame.midY, height * 0.4, "the tapped word stayed above its card")
    }

    /// A library that can't be read looks like a lost one: the app says it isn't, and offers to read it again.
    func testALibraryThatCannotBeReadSaysSo() {
        launch(["-ui-testing-locked-books"])
        let alert = app.alerts["Some of your data can't be opened"]
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        alert.buttons["Try again"].tap()
        // Long enough for the first alert to be gone: the one seen after this is the second.
        RunLoop.current.run(until: Date().addingTimeInterval(3))
        XCTAssertTrue(alert.waitForExistence(timeout: 5), "still not readable: it says so again")
        alert.buttons["Continue"].tap()
        XCTAssertTrue(app.buttons["locked-data-try-again"].waitForExistence(timeout: 5), "the Library keeps saying it")
        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", "You removed")).firstMatch.exists)
        // Said before the learner looks for a file, not after.
        let notNow = app.alerts["Your library can't be opened right now. Import the book later."]
        app.buttons["library-import"].tap()
        XCTAssertTrue(notNow.waitForExistence(timeout: 5), "no file to choose: it says that it can't be imported now")
        notNow.buttons["OK"].tap()
        XCTAssertTrue(notNow.waitForNonExistence(timeout: 5))
        app.tabBars.buttons["Words"].tap()
        XCTAssertTrue(app.staticTexts["No words yet"].waitForExistence(timeout: 5), "the words can be read: nothing to say there")
        launch(["-ui-testing-locked-words"])
        XCTAssertTrue(alert.waitForExistence(timeout: 10))
        alert.buttons["Continue"].tap()
        XCTAssertTrue(row("The Red Boat").waitForExistence(timeout: 5), "the library is whole")
        app.tabBars.buttons["Words"].tap()
        XCTAssertTrue(app.buttons["locked-data-try-again"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["No words yet"].exists)
    }

    /// The minutes inside the goal's ring grow up to the last size that shows the ring. Above it a bar takes its place, and the
    /// text that says the same minutes stays.
    func testTheRingsMinutesGrowUntilTheBarTakesOver() {
        func minutes(_ size: String) -> XCUIElement {
            launch(["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategory\(size)"])
            XCTAssertTrue(app.navigationBars["Library"].waitForExistence(timeout: 10))
            return app.staticTexts["daily-goal-minutes"]
        }
        let normal = minutes("L")
        XCTAssertTrue(normal.waitForExistence(timeout: 10))
        let height = normal.frame.height
        let largestWithRing = minutes("XXXL")
        XCTAssertTrue(largestWithRing.waitForExistence(timeout: 10))
        // `.title2` goes from a line of 28 pt to one of 34 (Apple's Dynamic Type sizes).
        XCTAssertGreaterThanOrEqual(largestWithRing.frame.height, height * 1.15)
        XCTAssertFalse(minutes("AccessibilityXXXL").exists, "a bar instead of the ring")
        XCTAssertTrue(app.descendants(matching: .any).matching(NSPredicate(format: "label CONTAINS %@", "min today")).firstMatch.exists)
    }
}
