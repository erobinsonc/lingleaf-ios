import XCTest

/// How far the last text of a Grammar screen rests from the bottom bar after scrolling to the end, measured on the screenshot
/// (the nearest line of ink above the bar). The scroll-edge effect dims text up to about 25 pt above the bar (measured, run
/// 46218529062: grey text on the rule page 2.5:1 at 16.7 pt, unchanged at 24.7 pt; on the list 8.0 at 26.7 pt and 8.06 at
/// 30.7 pt of a nominal 8.45), so at rest the last line must be clear of it: `GrammarBottomClearance` (32 pt).
final class GrammarBottomClearanceTests: XCTestCase {
    private var app: XCUIApplication!

    private func launch(_ extra: String..., size: String? = nil) {
        continueAfterFailure = false
        app = XCUIApplication()
        let text = size.map { ["-UIPreferredContentSizeCategoryName", $0] } ?? []
        app.launchArguments = ["-ui-testing", "-ui-testing-grammar-states", "-ui-testing-grammar-recent"] + text + extra + [
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.tabBars.buttons["Grammar"].tap()
        XCTAssertTrue(app.navigationBars["Grammar"].waitForExistence(timeout: 10))
    }

    /// Distance in points from the bottom of the lowest ink above the bars to the top of the bars (within 80 pt); nil without a
    /// picture or when there is no ink in that window.
    private func restDistance(columns: ClosedRange<CGFloat>) -> CGFloat? {
        let tabBar = app.tabBars.firstMatch
        let pinned = app.otherElements["grammar-bottom-bar"]
        var barTop = tabBar.exists ? tabBar.frame.minY : .infinity
        if pinned.exists { barTop = min(barTop, pinned.frame.minY) }
        guard barTop.isFinite, let pixels = Pixels(app: app) else { return nil }
        let scale = pixels.scale
        let bottom = min(pixels.height, Int(((barTop - pixels.origin.y) * scale).rounded(.down)))
        let x0 = max(0, Int(((columns.lowerBound - pixels.origin.x) * scale).rounded()))
        let x1 = min(pixels.width, Int(((columns.upperBound - pixels.origin.x) * scale).rounded()))
        guard x1 > x0 else { return nil }
        var y = bottom - 1
        while y > bottom - Int(80 * scale) {
            let row = (x0..<x1).map { pixels.luminance($0, y) }
            if Pixels.ratio(row.min() ?? 1, row.sorted()[row.count / 2]) >= 1.12 { return CGFloat(bottom - 1 - y) / scale }
            y -= 1
        }
        // No ink in the whole window: nothing was measured (the content may not reach the bar), which is not a pass.
        return nil
    }

    private func scrollToEnd() {
        for _ in 0..<12 { app.swipeUp() }
        Thread.sleep(forTimeInterval: 1)
    }

    /// From 13 rules the list is one row per category (SPEC S20), which fits the screen at the default size: an accessibility size
    /// makes it taller than the screen on every device, so there is always something to scroll to the bar.
    func testTheListEndsClearOfTheBar() throws {
        launch(size: "UICTContentSizeCategoryAccessibilityM")
        scrollToEnd()
        let distance = try XCTUnwrap(restDistance(columns: 24...(app.windows.firstMatch.frame.width * 0.6)))
        print("CLEARANCE list \(distance)")
        XCTAssertGreaterThanOrEqual(distance, 32, "the last line of the list rests clear of the bar's scroll-edge effect")
    }

    /// A category page (the seven rules of Words) has the same bottom clearance as the list.
    func testACategoryPageEndsClearOfTheBar() throws {
        launch(size: "UICTContentSizeCategoryAccessibilityM")
        let words = app.grammarCategoryRow(["Words and word parts", "Palabras y partes de palabras"])
        _ = words.waitForExistence(timeout: 10)
        for _ in 0..<8 where !words.isHittable { app.swipeUp() }
        words.tap()
        XCTAssertTrue(app.navigationBars["Words and word parts"].waitForExistence(timeout: 10))
        scrollToEnd()
        let distance = try XCTUnwrap(restDistance(columns: 24...(app.windows.firstMatch.frame.width * 0.6)))
        print("CLEARANCE category \(distance)")
        XCTAssertGreaterThanOrEqual(distance, 32, "the last line of a category page rests clear of the bar's scroll-edge effect")
    }

    func testTheRulePageEndsClearOfTheBars() throws {
        launch()
        app.grammarRuleRow("His, her, its").tap()
        let skip = app.buttons["grammar-skip-pretest"]
        if skip.waitForExistence(timeout: 3) { skip.tap() }
        XCTAssertTrue(app.buttons["Try it"].waitForExistence(timeout: 10))
        scrollToEnd()
        let distance = try XCTUnwrap(restDistance(columns: 16...(app.windows.firstMatch.frame.width * 0.8)))
        print("CLEARANCE rule \(distance)")
        XCTAssertGreaterThanOrEqual(distance, 32, "the last line of the rule page rests clear of the bars' scroll-edge effect")
    }

    /// Opens the rule and leaves its pretest. A tap that opens nothing fails here, and the log says where it fell and what was on
    /// the screen (seen once in 8 rounds: run 52623016924, where the log could not tell why).
    private func openRule(startingWith title: String) {
        let row = app.grammarRuleRow(title)
        let place = "row \(row.frame), tab bar \(app.tabBars.firstMatch.frame), window \(app.windows.firstMatch.frame)"
        row.tap()
        let skip = app.buttons["grammar-skip-pretest"]
        if skip.waitForExistence(timeout: 3) { return skip.tap() }
        // Without a pretest the page shows one of these.
        let page = app.buttons.matching(NSPredicate(format: "label IN %@", ["Try it", "Practice", "See other rules"])).firstMatch
        if page.waitForExistence(timeout: 10) { return }
        let screen = XCTAttachment(screenshot: app.screenshot())
        screen.name = "rule-page-did-not-open"
        screen.lifetime = .keepAlways
        add(screen)
        print("RULEPAGE not opened by the tap: \(place)\n\(app.debugDescription)")
        XCTFail("the tap on \"\(title)\" did not open its rule page: \(place)")
    }

    /// The finished-today card (about 130 to 150 pt) floats over the bottom of the rule page: the column's padding is its measured
    /// height, so the last progress line still rests clear of it.
    func testTheRulePageEndsClearOfTheFinishedTodayCard() throws {
        try finishedCard(size: nil)
    }

    /// The same at the largest of the regular sizes, where the card is taller and wraps.
    func testTheRulePageEndsClearOfTheFinishedTodayCardAtTheLargestRegularSize() throws {
        try finishedCard(size: "UICTContentSizeCategoryXXXL")
    }

    private func finishedCard(size: String?) throws {
        launch("-ui-testing-grammar-limit", size: size)
        openRule(startingWith: "In, on, at: time")
        XCTAssertTrue(app.buttons["See other rules"].waitForExistence(timeout: 10), "the finished-today card")
        scrollToEnd()
        let distance = try XCTUnwrap(restDistance(columns: 16...(app.windows.firstMatch.frame.width * 0.8)))
        print("CLEARANCE finished \(distance)")
        XCTAssertGreaterThanOrEqual(distance, 32, "the last line rests clear of the finished-today card")
    }

    /// The practice session keeps its pinned bar (`PinnedBar`): after an answer, scrolled to the end, the why rests clear of it.
    func testThePracticeSessionEndsClearOfItsBar() throws {
        // At the largest regular size the item is taller than the screen, so there is ink to measure above the bar.
        launch(size: "UICTContentSizeCategoryXXXL")
        openRule(startingWith: "His, her, its")
        XCTAssertTrue(app.buttons["Try it"].waitForExistence(timeout: 10))
        app.buttons["Try it"].tap()
        let option = app.buttons["grammar-option-0"]
        XCTAssertTrue(option.waitForExistence(timeout: 10))
        option.tap()
        XCTAssertTrue(app.buttons["grammar-next"].waitForExistence(timeout: 5))
        scrollToEnd()
        // Measured on the frames, not on ink: the last thing of the item (the why, or the button under it after a right
        // answer) against the top of the session's bar.
        let why = app.descendants(matching: .any)["grammar-feedback"]
        XCTAssertTrue(why.exists, "the why is on the screen")
        var lastBottom = why.frame.maxY
        let others = app.buttons["Why not the others?"]
        if others.exists { lastBottom = max(lastBottom, others.frame.maxY) }
        let bar = app.otherElements["grammar-bottom-bar"]
        XCTAssertTrue(bar.exists)
        let distance = bar.frame.minY - lastBottom
        print("CLEARANCE session \(distance)")
        XCTAssertGreaterThanOrEqual(distance, 32, "the last line of a practice item rests clear of the session's bar")
    }
}
