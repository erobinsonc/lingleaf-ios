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
        XCTAssertTrue(app.staticTexts["/test/"].waitForExistence(timeout: 10))
        assertReadFromHereIsWhole("en-light-card-height-after-the-ipa")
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
