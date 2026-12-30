import XCTest

/// The buttons in a list that start a review, "Review N words" in Words and "Review now" on Grammar's "Review rules" card: each
/// is drawn as a button, with a label that can be read on it.
@MainActor
final class WordsReviewButtonUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
    }

    private struct Case {
        let tab: String
        let seed: String
        let button: String
        /// A button of the session it opens.
        let opens: String
    }

    private static let words = Case(tab: "Words", seed: "-ui-testing-due", button: "words-review", opens: "Show meaning")
    private static let rules = Case(
        tab: "Grammar", seed: "-ui-testing-grammar-review-due", button: "grammar-review-card", opens: "grammar-not-sure"
    )

    func testTheLabelReadsOnTheButtonInLight() throws {
        try check(Self.words, .light)
    }

    func testTheLabelReadsOnTheButtonInDark() throws {
        try check(Self.words, .dark)
    }

    func testTheRuleReviewButtonReadsInLight() throws {
        try check(Self.rules, .light)
    }

    func testTheRuleReviewButtonReadsInDark() throws {
        try check(Self.rules, .dark)
    }

    private func check(_ one: Case, _ appearance: XCUIDevice.Appearance) throws {
        XCUIDevice.shared.appearance = appearance
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", one.seed, "-AppleLanguages", "(en)", "-AppleLocale", "en"]
            + (appearance == .dark ? ["-dark-mode"] : [])
        app.launch()
        app.tabBars.buttons[one.tab].tap()
        let review = app.buttons[one.button]
        XCTAssertTrue(review.waitForExistence(timeout: 10))
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        let pixels = try XCTUnwrap(Pixels(app: app))
        // Inside the button's rounded ends: only its fill and its label.
        let inside = review.frame.insetBy(dx: 24, dy: 8)
        let label = try XCTUnwrap(pixels.textContrast(in: inside), "the label is drawn on one background")
        print("REVIEWBUTTON \(one.button) \(review.frame) label \(label):1")
        XCTAssertGreaterThanOrEqual(label, Glass.minimumContrast, "the label on the button")
        // And it looks like a button: its fill stands out from the page beside it (WCAG 1.4.11).
        func drawn(_ x: CGFloat) -> Double {
            pixels.luminance(Int((x - pixels.origin.x) * pixels.scale), Int((review.frame.midY - pixels.origin.y) * pixels.scale))
        }
        let fill = Pixels.ratio(drawn(review.frame.minX + 24), drawn(review.frame.minX - 8))
        XCTAssertGreaterThanOrEqual(fill, 3, "the button's fill on the page")
        XCTAssertGreaterThanOrEqual(review.frame.height, 44)
        review.tap()
        XCTAssertTrue(app.buttons[one.opens].waitForExistence(timeout: 5), "the button opens its session")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(review.waitForExistence(timeout: 5), "and Back returns to the list")
    }
}
