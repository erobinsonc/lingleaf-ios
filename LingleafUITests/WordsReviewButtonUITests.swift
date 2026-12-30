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
        /// From the element's left edge to what the button is drawn on: the page beside it, or the card inside the element (the
        /// card's title is hidden from a screen reader, so its button's frame is the whole card).
        let toTheBackground: CGFloat
        /// A button of the session it opens.
        let opens: String
    }

    private static let words = Case(
        tab: "Words", seed: "-ui-testing-due", button: "words-review", toTheBackground: -8, opens: "Show meaning"
    )
    private static let rules = Case(
        tab: "Grammar", seed: "-ui-testing-grammar-review-due", button: "grammar-review-card", toTheBackground: 8,
        opens: "grammar-not-sure"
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
        // It looks like a button: 44 pt or more of a fill that stands out from what is around it (WCAG 1.4.11, 2.5.5).
        let drawn = drawnButton(in: review.frame, background: review.frame.minX + one.toTheBackground, pixels: pixels)
        print("REVIEWBUTTON \(one.button) element \(review.frame) drawn \(drawn)")
        XCTAssertGreaterThanOrEqual(drawn.height, 44, "the height of the button's fill")
        // And its label reads on that fill.
        let label = try XCTUnwrap(pixels.textContrast(in: drawn.insetBy(dx: 0, dy: 8)), "the label is drawn on one background")
        print("REVIEWBUTTON \(one.button) label \(label):1")
        XCTAssertGreaterThanOrEqual(label, Glass.minimumContrast, "the label on the button")
        review.tap()
        XCTAssertTrue(app.buttons[one.opens].waitForExistence(timeout: 5), "the button opens its session")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(review.waitForExistence(timeout: 5), "and Back returns to the list")
    }

    /// The tallest band of `frame` whose fill has 3:1 or more against the colour at `background`, read down a column between the
    /// button's rounded end and its label; as wide as the button without its ends. Empty when nothing is filled.
    private func drawnButton(in frame: CGRect, background: CGFloat, pixels: Pixels) -> CGRect {
        func luminance(_ x: CGFloat, _ y: CGFloat) -> Double {
            pixels.luminance(Int((x - pixels.origin.x) * pixels.scale), Int((y - pixels.origin.y) * pixels.scale))
        }
        let column = frame.minX + 48
        let around = luminance(background, frame.midY)
        var best: ClosedRange<CGFloat>?
        var start: CGFloat?
        for y in stride(from: frame.minY, to: frame.maxY, by: 1 / pixels.scale) {
            guard Pixels.ratio(luminance(column, y), around) >= 3 else {
                start = nil
                continue
            }
            let first = start ?? y
            start = first
            if y - first > (best.map { $0.upperBound - $0.lowerBound } ?? 0) { best = first...y }
        }
        guard let best else { return .zero }
        return CGRect(x: column, y: best.lowerBound, width: frame.width - 96, height: best.upperBound - best.lowerBound + 1 / pixels.scale)
    }
}
