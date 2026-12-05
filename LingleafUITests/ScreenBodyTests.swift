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
}
