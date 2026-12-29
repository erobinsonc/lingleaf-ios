import XCTest
@testable import LingleafCore

final class CardHeightTests: XCTestCase {
    func testACardThatFitsOpensAtItsOwnHeight() {
        XCTAssertEqual(CardHeight.opening(essentials: 423, reader: 724), 423)
        XCTAssertEqual(CardHeight.opening(essentials: 700, reader: 1000), 700, "exactly the most it may cover")
    }

    func testAnEdgeNeverCutsReadFromHere() {
        // A little too long: the edge moves above the button.
        XCTAssertEqual(CardHeight.opening(essentials: 710, reader: 1000), 710 - CardHeight.readFromHere)
        // Far too long: the sentence is cut, and the button is further down.
        XCTAssertEqual(CardHeight.opening(essentials: 900, reader: 1000), 700)
        for essentials in stride(from: 100.0, through: 1500, by: 1) {
            let height = CardHeight.opening(essentials: essentials, reader: 724) ?? 0
            XCTAssertTrue(height == essentials || height <= essentials - CardHeight.readFromHere, "\(essentials)")
            XCTAssertLessThanOrEqual(height, 724 * CardHeight.largestShare + 0.001)
        }
    }

    func testNothingMeasuredIsNoHeight() {
        XCTAssertNil(CardHeight.opening(essentials: 0, reader: 724))
        XCTAssertNil(CardHeight.opening(essentials: 423, reader: 0))
        XCTAssertNil(CardHeight.opening(essentials: .nan, reader: 724))
        XCTAssertNil(CardHeight.opening(essentials: 423, reader: .infinity))
    }

    func testAWordThatStaysPutIsClearOfTheHighestCard() {
        XCTAssertEqual(CardHeight.lowestWord(reader: 900, textSize: 14), 225, accuracy: 0.001, "a quarter of the reader")
        for reader in stride(from: 450.0, through: 900, by: 50) {
            for textSize in stride(from: 14.0, through: 34, by: 2) {
                let line = 1.35 * textSize
                let word = CardHeight.lowestWord(reader: reader, textSize: textSize)
                XCTAssertGreaterThan(word, 0)
                XCTAssertLessThanOrEqual(word + 2 * line, reader * (1 - CardHeight.largestShare) + 0.001)
            }
        }
    }

    func testAWordIsPutHigherThanWhereItMayStay() {
        for tall in [false, true] {
            XCTAssertLessThan(
                CardHeight.wordPlace(reader: 724, tall: tall), CardHeight.lowestWord(reader: 724, textSize: 17, tall: tall)
            )
        }
        XCTAssertLessThan(CardHeight.wordPlace(reader: 724, tall: true), CardHeight.wordPlace(reader: 724), "a taller card")
    }
}
