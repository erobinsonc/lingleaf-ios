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

    // MARK: When a screen counts as still (`ScreenStability`)

    /// 100 x 100 with `count` pixels dark from `start` on (row by row).
    private func marked(at start: Int, count: Int = 5) -> ScreenBody {
        var rgba = [UInt8](repeating: 255, count: 100 * 100 * 4)
        for pixel in start..<(start + count) { rgba[pixel * 4] = 0 }
        return ScreenBody(rgba: rgba, width: 100, height: 100)
    }

    private let sharpZone = 1_000  // a row of the page itself
    private let glassZone = 9_000  // a row in the glass strip at the bottom

    func testIdenticalScreensStayed() {
        XCTAssertTrue(ScreenStability.stayed(marked(at: sharpZone), marked(at: sharpZone)))
    }

    func testAChangeInTheSharpZoneIsNotTheSameScreen() {
        XCTAssertFalse(ScreenStability.stayed(marked(at: sharpZone), marked(at: sharpZone + 1)))
    }

    func testAChangeOnlyInTheGlassZoneIsNotTheSameScreenEither() {
        // No region is left out and there is no tolerance: the glass zone counts like the rest.
        XCTAssertFalse(ScreenStability.stayed(marked(at: glassZone), marked(at: glassZone + 1)))
        XCTAssertFalse(ScreenStability.stayed(marked(at: glassZone, count: 1), marked(at: glassZone, count: 2)))
    }

    func testNoPictureOrADifferentSizeIsNoProof() {
        XCTAssertFalse(ScreenStability.stayed(nil, marked(at: 0)))
        XCTAssertFalse(ScreenStability.stayed(marked(at: 0), nil))
        XCTAssertFalse(ScreenStability.stayed(nil, nil))
        XCTAssertFalse(ScreenStability.stayed(marked(at: 0), body(width: 90)))
    }

    func testTheScreenSettlesOnTwoEqualCapturesInARow() {
        var captures = [marked(at: 1), marked(at: 2), marked(at: 3), marked(at: 3), marked(at: 4)]
        var pauses = 0
        let settled = ScreenStability.settled(maxCaptures: 10, capture: { captures.removeFirst() }, pause: { pauses += 1 })
        XCTAssertTrue(settled?.isSameScreen(as: marked(at: 3)) == true)
        XCTAssertEqual(captures.count, 1, "it stops at the second equal capture")
        XCTAssertEqual(pauses, 3)
    }

    func testAGlassThatKeepsAlternatingNeverSettles() {
        var toggle = false
        var count = 0
        let settled = ScreenStability.settled(maxCaptures: 12, capture: {
            count += 1
            toggle.toggle()
            return self.marked(at: toggle ? self.glassZone : self.glassZone + 1)
        }, pause: {})
        XCTAssertNil(settled, "the real failure still fails: a screen that never stops changing is not audited")
        XCTAssertEqual(count, 12, "bounded by its captures")
    }

    func testCapturesWithoutAPictureNeverSettle() {
        XCTAssertNil(ScreenStability.settled(maxCaptures: 5, capture: { nil }, pause: {}))
    }

    func testAnAfterInTheMiddleOfALateDynamicTypeFollowStillFails() {
        // The screen before the audit (text at row 1000), the one captured the moment the audit ends (the text still at the
        // audit's size: other pixels), and the one a moment later (back as before). Only the immediate capture is compared.
        let before = marked(at: sharpZone), duringFollow = marked(at: sharpZone + 300, count: 40), caughtUp = marked(at: sharpZone)
        XCTAssertFalse(ScreenStability.stayed(before, duringFollow), "measured mid-transition: not a result")
        XCTAssertTrue(ScreenStability.stayed(before, caughtUp), "waiting would have hidden it, which is why the after is never waited for")
    }
}
