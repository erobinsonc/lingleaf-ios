import XCTest
@testable import LingleafCore

final class CoverInitialTests: XCTestCase {
    func testALeadingArticleIsSkipped() {
        XCTAssertEqual(CoverInitial.of("The Railway Children"), "R")
        XCTAssertEqual(CoverInitial.of("A Shoe in the Fridge"), "S")
        XCTAssertEqual(CoverInitial.of("An Empty Apartment"), "E")
        XCTAssertEqual(CoverInitial.of("the secret garden"), "S")
    }

    func testOtherTitlesKeepTheirFirstLetter() {
        XCTAssertEqual(CoverInitial.of("Nour's Long Race"), "N")
        XCTAssertEqual(CoverInitial.of("Theodore"), "T", "only a whole word is an article")
        XCTAssertEqual(CoverInitial.of("Anne of Green Gables"), "A")
        XCTAssertEqual(CoverInitial.of("The"), "T", "an article alone is the title")
        XCTAssertEqual(CoverInitial.of("  Emma"), "E")
        XCTAssertEqual(CoverInitial.of(""), "")
    }

    func testMarksAreSkippedAndTheLetterIsUpperCase() {
        XCTAssertEqual(CoverInitial.of("\"Captains Courageous\""), "C")
        XCTAssertEqual(CoverInitial.of("The \"Lost\" Road"), "L")
        XCTAssertEqual(CoverInitial.of("1984"), "1")
        XCTAssertEqual(CoverInitial.of("émile"), "É")
        XCTAssertEqual(CoverInitial.of("ßtraße"), "ß", "one character on the cover")
        XCTAssertEqual(CoverInitial.of("…"), "", "no letter, no initial")
    }
}
