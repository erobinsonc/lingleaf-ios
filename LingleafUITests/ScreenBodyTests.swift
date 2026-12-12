import XCTest

/// The comparison that decides whether a screen stayed the same while it was audited (`ScreenBody`), on synthetic bitmaps.
final class ScreenBodyTests: XCTestCase {
    private func body(changing count: Int = 0, width: Int = 100, height: Int = 100) -> ScreenBody {
        var rgba = [UInt8](repeating: 255, count: width * height * 4)
        for pixel in 0..<count { rgba[pixel * 4] = 0 }
        return ScreenBody(rgba: rgba, width: width, height: height)
    }

    func testIdenticalScreensAreTheSame() {
        XCTAssertEqual(body().compare(with: body()).equalShare, 1)
        XCTAssertNil(body().compare(with: body()).differing)
        XCTAssertTrue(body().isSameScreen(as: body()))
    }

    func testAFewPixelsAreNotTheSameScreenAndTheirBoxIsReported() {
        // The comparison is exact: a handful of pixels is a difference (a screen that follows late looks like this).
        let result = body().compare(with: body(changing: 10))
        XCTAssertFalse(body().isSameScreen(as: body(changing: 10)))
        XCTAssertEqual(result.equalShare, 1 - 10.0 / 10_000, accuracy: 1e-9)
        XCTAssertEqual(result.differing, CGRect(x: 0, y: 0, width: 10, height: 1))
    }

    func testDifferentSizesAreNeverTheSameScreen() {
        XCTAssertEqual(body().compare(with: body(width: 90)).equalShare, 0)
        XCTAssertFalse(body().isSameScreen(as: body(height: 90)))
        XCTAssertNil(body().diff(against: body(width: 90)))
    }

    func testTheDiffMarksOnlyWhatChanged() throws {
        let diff = try XCTUnwrap(body().diff(against: body(changing: 5)))
        XCTAssertEqual(Int(diff.size.width), 100)
        XCTAssertEqual(Int(diff.size.height), 100)
    }

    // MARK: When a screen counts as still (`ScreenStability.outcome`)

    /// 100 wide, 100 rows (the body); `marks` are (row, x) pixels painted dark.
    private func screen(_ marks: [(row: Int, x: Int)] = []) -> ScreenBody {
        var rgba = [UInt8](repeating: 255, count: 100 * 100 * 4)
        for mark in marks { rgba[(mark.row * 100 + mark.x) * 4] = 0 }
        return ScreenBody(rgba: rgba, width: 100, height: 100)
    }

    private let glassRow = 80
    private func outcome(_ before: ScreenBody?, _ after: ScreenBody?, later: [ScreenBody?] = []) -> ScreenStability.Outcome {
        var queue = later
        return ScreenStability.outcome(
            before: before, after: after, glassRow: glassRow, maxCaptures: 10,
            capture: { queue.isEmpty ? self.screen([(99, 50)]) : queue.removeFirst() }, pause: {})
    }

    func testIdenticalScreensStayed() {
        XCTAssertEqual(outcome(screen([(10, 3)]), screen([(10, 3)])), .stayed)
    }

    func testAChangeInTheBodyOutsideTheGlassStripFailsAtOnce() {
        // Even when it would be back a moment later: the body is compared the moment the audit ends.
        XCTAssertEqual(outcome(screen([(10, 3)]), screen([(10, 4)]), later: [screen([(10, 3)])]), .bodyChanged)
        XCTAssertEqual(outcome(screen(), screen([(glassRow - 1, 0)])), .bodyChanged, "the last row above the glass is body")
    }

    func testAChangeInTheGlassStripThatNeverReturnsFails() {
        XCTAssertEqual(outcome(screen(), screen([(glassRow, 0)])), .glassNeverReturned, "the first glass row, still changed after 10 captures")
        XCTAssertEqual(outcome(screen(), screen([(95, 50)]), later: Array(repeating: screen([(95, 50)]), count: 20)), .glassNeverReturned)
    }

    func testATransientChangeInTheGlassStripThatReturnsPasses() {
        let moved = screen([(90, 5)])
        XCTAssertEqual(outcome(screen(), moved, later: [moved, moved, screen()]), .stayed)
    }

    func testTheGlassMustReturnToExactlyWhatItWasNotJustToSomethingStable() {
        let other = screen([(91, 5)])
        XCTAssertEqual(outcome(screen([(90, 5)]), other, later: [other, other, other]), .glassNeverReturned)
    }

    func testNoPictureIsNoProof() {
        XCTAssertEqual(outcome(nil, screen()), .bodyChanged)
        XCTAssertEqual(outcome(screen(), nil), .bodyChanged)
        XCTAssertEqual(outcome(screen(), screen(), later: []), .stayed)
        XCTAssertEqual(outcome(screen(), screen([(90, 1)]), later: [nil, nil, nil, nil, nil, nil, nil, nil, nil, nil]), .glassNeverReturned)
    }

    func testADifferentSizeIsABodyChange() {
        XCTAssertEqual(outcome(screen(), body(width: 90)), .bodyChanged)
    }

    func testTheGlassRectangleIsGlassZoneAndTheRowsFollowIt() {
        // The rectangle is `Glass.zone` (its top is the bar's top minus `Glass.reach`), converted to body rows exactly.
        let tabBar = CGRect(x: 0, y: 791, width: 402, height: 83)
        let zone = Glass.zone(above: tabBar)
        XCTAssertEqual(zone.minY, tabBar.minY - Glass.reach)
        // A 874 pt window screenshotted at 3x with a status bar of one twelfth: the body starts 218 px down.
        let body = ScreenBody(rgba: [UInt8](repeating: 0, count: 4 * 2404), width: 1, height: 2404, topOffset: 218, fullHeight: 2622)
        let row = body.row(ofScreenY: zone.minY, windowHeight: 874)
        XCTAssertEqual(row, Int(zone.minY * 3) - 218)
        let before = ScreenBody(rgba: [UInt8](repeating: 255, count: 4 * 2404), width: 1, height: 2404, topOffset: 218, fullHeight: 2622)
        func marked(_ y: Int) -> ScreenBody {
            var pixels = [UInt8](repeating: 255, count: 4 * 2404)
            pixels[y * 4] = 0
            return ScreenBody(rgba: pixels, width: 1, height: 2404, topOffset: 218, fullHeight: 2622)
        }
        func result(_ changed: ScreenBody) -> ScreenStability.Outcome {
            ScreenStability.outcome(before: before, after: changed, glassRow: row, maxCaptures: 2, capture: { changed }, pause: {})
        }
        XCTAssertEqual(result(marked(row)), .glassNeverReturned, "the row of minY is glass")
        XCTAssertEqual(result(marked(row - 1)), .bodyChanged, "one row above it is body")
    }

    func testTheGlassZoneIsTheTabBarsOnlyNotThePinnedBarAboveIt() {
        // The Grammar pinned bar (an opaque capsule sized by Dynamic Type) sits above the tab bar: its rows are body,
        // compared exactly at once, so a late follow of the capsule is a body change, not glass that may come back.
        let tabBar = CGRect(x: 0, y: 791, width: 402, height: 83)
        let pinned = CGRect(x: 0, y: 711, width: 402, height: 80)
        let before = ScreenBody(rgba: [UInt8](repeating: 255, count: 4 * 2404), width: 1, height: 2404, topOffset: 218, fullHeight: 2622)
        let glassRow = before.row(ofScreenY: Glass.zone(above: tabBar).minY, windowHeight: 874)
        let capsuleRow = before.row(ofScreenY: pinned.midY, windowHeight: 874)
        XCTAssertLessThan(capsuleRow, glassRow, "the capsule lies above the glass zone")
        var pixels = [UInt8](repeating: 255, count: 4 * 2404)
        pixels[capsuleRow * 4] = 0
        let changed = ScreenBody(rgba: pixels, width: 1, height: 2404, topOffset: 218, fullHeight: 2622)
        XCTAssertEqual(
            ScreenStability.outcome(before: before, after: changed, glassRow: glassRow, maxCaptures: 2, capture: { before }, pause: {}),
            .bodyChanged, "a change in the capsule fails at once, even if it is back a moment later")
    }

    func testAnAfterInTheMiddleOfALateDynamicTypeFollowStillFails() {
        // The text's pixels (body) differ the moment the audit ends and are back a moment later: waiting would hide it.
        let before = screen([(10, 3)]), duringFollow = screen([(10, 3), (30, 8), (30, 9)])
        XCTAssertEqual(outcome(before, duringFollow, later: [before, before]), .bodyChanged)
    }
}
