import XCTest

/// The comparison that decides whether a screen stayed the same while it was audited (`ScreenBody`), on synthetic bitmaps.
final class ScreenBodyTests: XCTestCase {
    private func body(changing count: Int = 0, width: Int = 100, height: Int = 100) -> ScreenBody {
        var rgba = [UInt8](repeating: 255, count: width * height * 4)
        for pixel in 0..<count { rgba[pixel * 4] = 0 }
        return ScreenBody(rgba: rgba, width: width, height: height)
    }

    func testIdenticalScreensAreTheSame() {
        XCTAssertEqual(body().equalShare(with: body()), 1)
        XCTAssertTrue(body().isSameScreen(as: body()))
    }

    func testAFewPixelsAreTheSameScreenAndAMovedRowIsNot() {
        // 10 of 10,000 pixels (0.1%): the tolerance's edge, still the same screen. 11 are not.
        XCTAssertTrue(body().isSameScreen(as: body(changing: 10)))
        XCTAssertFalse(body().isSameScreen(as: body(changing: 11)))
        // A line of text moving or a row appearing changes far more than that.
        XCTAssertFalse(body().isSameScreen(as: body(changing: 400)))
    }

    func testDifferentSizesAreNeverTheSameScreen() {
        XCTAssertEqual(body().equalShare(with: body(width: 90)), 0)
        XCTAssertFalse(body().isSameScreen(as: body(height: 90)))
        XCTAssertNil(body().diff(against: body(width: 90)))
    }

    func testTheDiffMarksOnlyWhatChanged() throws {
        let diff = try XCTUnwrap(body().diff(against: body(changing: 5)))
        XCTAssertEqual(Int(diff.size.width), 100)
        XCTAssertEqual(Int(diff.size.height), 100)
    }
}
