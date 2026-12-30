import XCTest

/// Words' "Review N words": the button is drawn as one, with a label that can be read on it.
@MainActor
final class WordsReviewButtonUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
    }

    func testTheLabelReadsOnTheButtonInLight() throws {
        try checkTheButton(.light)
    }

    func testTheLabelReadsOnTheButtonInDark() throws {
        try checkTheButton(.dark)
    }

    private func checkTheButton(_ appearance: XCUIDevice.Appearance) throws {
        XCUIDevice.shared.appearance = appearance
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-ui-testing-due", "-AppleLanguages", "(en)", "-AppleLocale", "en"]
            + (appearance == .dark ? ["-dark-mode"] : [])
        app.launch()
        app.tabBars.buttons["Words"].tap()
        let review = app.buttons["words-review"]
        XCTAssertTrue(review.waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        let pixels = try XCTUnwrap(Pixels(app: app))
        // Inside the button's rounded ends: only its fill and its label.
        let inside = review.frame.insetBy(dx: 24, dy: 8)
        let label = try XCTUnwrap(pixels.textContrast(in: inside), "the label is drawn on one background")
        print("REVIEWBUTTON \(review.frame) label \(label):1")
        XCTAssertGreaterThanOrEqual(label, Glass.minimumContrast, "the label on the button")
        // And it looks like a button: its fill stands out from the page beside it (WCAG 1.4.11).
        func drawn(_ x: CGFloat) -> Double {
            pixels.luminance(Int((x - pixels.origin.x) * pixels.scale), Int((review.frame.midY - pixels.origin.y) * pixels.scale))
        }
        let fill = Pixels.ratio(drawn(review.frame.minX + 24), drawn(review.frame.minX - 8))
        XCTAssertGreaterThanOrEqual(fill, 3, "the button's fill on the page")
        XCTAssertGreaterThanOrEqual(review.frame.height, 44)
        review.tap()
        XCTAssertTrue(app.buttons["Show meaning"].waitForExistence(timeout: 5), "the button opens Review")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(review.waitForExistence(timeout: 5), "and Back returns to Words")
    }
}
