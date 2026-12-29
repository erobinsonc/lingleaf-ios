import XCTest

/// The word card opens at the height that shows everything down to "Read from here" (SPEC S3): the edge above the card's
/// buttons never cuts it.
final class WordCardHeightUITests: XCTestCase {
    private var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
    }

    func testReadFromHereIsWholeWhenTheCardOpens() {
        open("beach", in: "The Red Boat")
        assertReadFromHereIsWhole("en-light-card-height-beach")
    }

    /// The line of an irregular verb's forms stands above the sentence.
    func testReadFromHereIsWholeForAnIrregularForm() {
        open("took", in: "A Day at the Market")
        XCTAssertTrue(app.buttons["card-verb-link"].waitForExistence(timeout: 10))
        assertReadFromHereIsWhole("en-light-card-height-took")
    }

    /// The dictionary answers after the card took its height: the IPA pushes the content down and the sheet follows.
    func testTheCardFollowsALateDictionary() {
        app.launchArguments.append("-ui-testing-slow-dictionary")
        open("beach", in: "The Red Boat")
        assertReadFromHereIsWhole("en-light-card-height-before-the-ipa")
        XCTAssertFalse(app.staticTexts["/test/"].exists, "the card did not wait for the dictionary")
        XCTAssertTrue(app.staticTexts["/test/"].waitForExistence(timeout: 30))
        assertReadFromHereIsWhole("en-light-card-height-after-the-ipa")
    }

    /// The largest text that still opens at part height: what must show can be more than the card may cover. Then the edge
    /// falls above the button, which is whole after a short scroll; it never falls through it.
    func testTheEdgeNeverCutsReadFromHereInLargeText() {
        app.launchArguments += ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXXXL"]
        open("took", in: "A Day at the Market")
        let button = app.buttons["Read from here"], save = app.buttons["Save word"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        // The buttons' own padding stands between the edge and Save word.
        func isWhole() -> Bool { button.frame.maxY <= save.frame.minY || button.frame.minY >= save.frame.minY - 16 }
        let deadline = Date().addingTimeInterval(3)
        while Date() < deadline { RunLoop.current.run(until: Date().addingTimeInterval(0.5)) }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "en-light-card-height-xxxl"
        shot.lifetime = .keepAlways
        add(shot)
        print("CARDHEIGHT xxxl: Read from here \(button.frame), Save word \(save.frame)")
        XCTAssertTrue(isWhole(), "the edge cuts the button: \(button.frame), Save word \(save.frame)")
        // A drag from the middle of what shows: the learner's thumb, whichever text is there.
        let window = app.windows.firstMatch
        func at(_ y: CGFloat) -> XCUICoordinate {
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y / window.frame.height))
        }
        for _ in 0..<3 where button.frame.maxY > save.frame.minY {
            at(save.frame.minY - 60).press(forDuration: 0.1, thenDragTo: at(save.frame.minY - 260))
            RunLoop.current.run(until: Date().addingTimeInterval(1))
        }
        let after = XCTAttachment(screenshot: app.screenshot())
        after.name = "en-light-card-height-xxxl-scrolled"
        after.lifetime = .keepAlways
        add(after)
        print("CARDHEIGHT xxxl after the drag: Read from here \(button.frame), Save word \(save.frame)")
        XCTAssertLessThanOrEqual(button.frame.maxY, save.frame.minY, "a short scroll shows it whole")
    }

    /// A word whose sentence doesn't tell: its card shows both readings whole, and the reader brings the word above it.
    func testTheTallerCardOfTwoReadingsLeavesItsWordInView() throws {
        app.launchArguments.append("-ui-testing-low-word")
        open("left", in: "Low Word")
        let reading = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'the left'")).firstMatch
        XCTAssertTrue(reading.waitForExistence(timeout: 10))
        let listen = app.buttons["Listen"].firstMatch, save = app.buttons["Save word"]
        for chosen in [false, true] {
            if chosen { reading.tap() }
            RunLoop.current.run(until: Date().addingTimeInterval(2))
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = chosen ? "en-light-card-two-readings-chosen" : "en-light-card-two-readings"
            shot.lifetime = .keepAlways
            add(shot)
            // The word's marker as drawn: with a sheet open the reader's own elements may not be listed.
            let marker = try XCTUnwrap(Pixels(app: app)).markerHeight(above: listen.frame.minY - 24)
            print("CARDHEIGHT two readings, chosen \(chosen): marker \(marker) pt, Listen \(listen.frame), Save word \(save.frame)")
            XCTAssertLessThanOrEqual(reading.frame.maxY, save.frame.minY, "both readings are whole")
            XCTAssertGreaterThanOrEqual(marker, 18, "the tapped word is whole above the card")
        }
    }

    private func open(_ word: String, in story: String) {
        app.launch()
        app.tabBars.buttons["Library"].tap()
        let book = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", story)).firstMatch
        for _ in 0..<12 where !book.exists || !book.isHittable { app.swipeUp() }
        book.tap()
        let link = app.links[word].firstMatch
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        link.tap()
        let translated = app.descendants(matching: .any).matching(NSPredicate(format: "label BEGINSWITH 'ES: '")).firstMatch
        XCTAssertTrue(translated.waitForExistence(timeout: 10), "the translation is on the card")
    }

    /// Waits for the sheet to settle, then checks that the button ends above the card's buttons, and close to them: a card
    /// left at the system's half height would show part of the definition.
    private func assertReadFromHereIsWhole(_ name: String) {
        let button = app.buttons["Read from here"], save = app.buttons["Save word"]
        XCTAssertTrue(button.waitForExistence(timeout: 10))
        func gap() -> CGFloat { save.frame.minY - button.frame.maxY }
        let deadline = Date().addingTimeInterval(3)
        while Date() < deadline, !(0...48).contains(gap()) { RunLoop.current.run(until: Date().addingTimeInterval(0.2)) }
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = name
        shot.lifetime = .keepAlways
        add(shot)
        print("CARDHEIGHT \(name): Read from here \(button.frame), Save word \(save.frame)")
        XCTAssertGreaterThanOrEqual(gap(), 0, "cut by the edge")
        XCTAssertLessThanOrEqual(gap(), 48, "the card is taller than what it must show")
    }
}
