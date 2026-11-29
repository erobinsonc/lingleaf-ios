import XCTest

/// How far the last text of a Grammar screen rests from the bottom bar after scrolling to the end, measured on the screenshot
/// (the nearest line of ink above the bar). The scroll-edge effect dims text up to about 25 pt above the bar (measured, run
/// 46218529062: grey text on the rule page 2.5:1 at 16.7 pt, unchanged at 24.7 pt; on the list 8.0 at 26.7 pt and 8.06 at
/// 30.7 pt of a nominal 8.45), so at rest the last line must be clear of it: `GrammarBottomClearance` (32 pt).
final class GrammarBottomClearanceTests: XCTestCase {
    private var app: XCUIApplication!

    private func launch() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-ui-testing-grammar-states", "-ui-testing-grammar-recent",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.tabBars.buttons["Grammar"].tap()
        XCTAssertTrue(app.navigationBars["Grammar"].waitForExistence(timeout: 10))
    }

    /// Distance in points from the bottom of the lowest ink above the bars to the top of the bars; nil without a picture.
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
        return 80
    }

    private func scrollToEnd() {
        for _ in 0..<12 { app.swipeUp() }
        Thread.sleep(forTimeInterval: 1)
    }

    func testTheListEndsClearOfTheBar() throws {
        launch()
        scrollToEnd()
        let distance = try XCTUnwrap(restDistance(columns: 24...(app.windows.firstMatch.frame.width * 0.6)))
        print("CLEARANCE list \(distance)")
        XCTAssertGreaterThanOrEqual(distance, 32, "the last line of the list rests clear of the bar's scroll-edge effect")
    }

    func testTheRulePageEndsClearOfTheBars() throws {
        launch()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "His, her, its")).firstMatch
        _ = row.waitForExistence(timeout: 5)
        for _ in 0..<8 where !row.isHittable { app.swipeUp() }
        row.tap()
        let skip = app.buttons["grammar-skip-pretest"]
        if skip.waitForExistence(timeout: 3) { skip.tap() }
        XCTAssertTrue(app.buttons["Try it"].waitForExistence(timeout: 10))
        scrollToEnd()
        let distance = try XCTUnwrap(restDistance(columns: 16...(app.windows.firstMatch.frame.width * 0.8)))
        print("CLEARANCE rule \(distance)")
        XCTAssertGreaterThanOrEqual(distance, 32, "the last line of the rule page rests clear of the bars' scroll-edge effect")
    }
}
