import XCTest
@testable import LingleafCore

/// The "Review rules" session (SPEC S25, Grammar rules data "Review selection") on the bundled rules.
/// The selection's independent reference and its abstract vectors are in `GrammarRulesFileTests`.
final class GrammarReviewTests: XCTestCase {
    private var grammar: GrammarRules { GrammarRules.shared }
    private func rule(_ id: String) -> GrammarRule { grammar.rule(id: id)! }
    private var time: GrammarRule { rule("time-prepositions") }

    private func session(_ progress: GrammarProgress, today: Int, spanish: Bool = true) -> [GrammarReviewCard] {
        GrammarReview.session(grammar, progress: progress, today: today, spanish: spanish)
    }

    // MARK: Selection

    func testANewlyAddedRuleIsDueTomorrowWithItsFirstTwoItems() {
        var progress = GrammarProgress()
        progress.addToReview(time, today: 10)
        XCTAssertEqual(session(progress, today: 10), [], "added today: due the next review day")
        XCTAssertEqual(GrammarReview.tomorrowCount(grammar, progress: progress, today: 10, spanish: true), time.practice.count)
        XCTAssertEqual(session(progress, today: 11).map(\.itemID), [time.practice[0].id, time.practice[1].id])
        XCTAssertEqual(GrammarReview.dueCount(grammar, progress: progress, today: 11, spanish: true), time.practice.count,
                       "every candidate counts, not only the session's")
        XCTAssertTrue(GrammarReview.hasRulesInReview(progress))
        XCTAssertFalse(GrammarReview.hasRulesInReview(GrammarProgress()))
    }

    func testAtMostOneNewRuleASession() {
        var progress = GrammarProgress()
        for id in ["his-her-its", "irregular-past", "do-does-did"] { progress.addToReview(rule(id), today: 10) }
        XCTAssertEqual(Set(session(progress, today: 11).map(\.ruleID)), ["his-her-its"], "the first in file order; the others wait")
        // A rule with a reviewed item is not new.
        progress.scheduled("irregular-past", item: rule("irregular-past").practice[0].id, box: 0, due: 11)
        XCTAssertEqual(Set(session(progress, today: 11).map(\.ruleID)), ["his-her-its", "irregular-past"])
    }

    func testFirstItemsOfEachRuleThenTheSecondOnes() {
        var progress = GrammarProgress()
        let ids = ["his-her-its", "irregular-past"]
        for id in ids {
            progress.addToReview(rule(id), today: 10)
            progress.scheduled(id, item: rule(id).practice[5].id, box: 1, due: 30)
        }
        let cards = session(progress, today: 11)
        XCTAssertEqual(cards.map(\.ruleID), ["his-her-its", "irregular-past", "his-her-its", "irregular-past"])
        XCTAssertEqual(cards.map(\.itemID), [rule(ids[0]).practice[0].id, rule(ids[1]).practice[0].id,
                                             rule(ids[0]).practice[1].id, rule(ids[1]).practice[1].id])
    }

    func testAtMostFiveRulesAndTenItems() {
        var progress = GrammarProgress()
        for rule in grammar.rules {
            progress.addToReview(rule, today: 10)
            progress.scheduled(rule.id, item: rule.practice.last!.id, box: 1, due: 40)
        }
        let cards = session(progress, today: 11)
        XCTAssertEqual(cards.count, GrammarReview.maxItems)
        XCTAssertEqual(Set(cards.map(\.ruleID)).count, GrammarReview.maxRules)
    }

    func testTheSamePairIsNotAskedTwiceInARow() {
        var progress = GrammarProgress()
        progress.addToReview(time, today: 10)
        let items = time.practice.map(\.id)
        progress.setLastPair(time.id, ItemPair(items[1], items[0]))
        XCTAssertEqual(session(progress, today: 11).map(\.itemID), [items[0], items[2]])
    }

    func testAFlaggedItemOfAnEarlierDayComesFirstAndTodaysFlagDoesNot() {
        var progress = GrammarProgress()
        progress.addToReview(time, today: 10)
        let item = time.practice[4].id
        progress.answered(time, item: item, right: false, day: 11, in: .tryIt)
        XCTAssertEqual(session(progress, today: 11).first?.itemID, time.practice[0].id, "a flag of today counts as none")
        XCTAssertEqual(session(progress, today: 12).first?.itemID, item, "flagged on day 11: same day as the others, flagged first")
    }

    func testTheSpanishFilter() {
        let ages = rule("age-and-feelings")
        var progress = GrammarProgress()
        progress.addToReview(ages, today: 10)
        let english = ages.practice.filter { $0.textLang != "es" }.count
        XCTAssertEqual(GrammarReview.dueCount(grammar, progress: progress, today: 11, spanish: false), english)
        XCTAssertEqual(GrammarReview.dueCount(grammar, progress: progress, today: 11, spanish: true), ages.practice.count)
        XCTAssertFalse(session(progress, today: 11, spanish: false).contains { card in
            ages.practice.first { $0.id == card.itemID }?.textLang == "es"
        })
    }

    // MARK: Answers

    private func check(_ result: (box: Int, due: Int?), _ box: Int, _ due: Int?, _ message: String = "",
                       line: UInt = #line) {
        XCTAssertEqual(result.box, box, message, line: line)
        XCTAssertEqual(result.due, due, message, line: line)
    }

    func testBoxesFollowTheWordIntervals() {
        check(GrammarReview.next(box: 0, due: 11, right: true, today: 11), 1, 12)
        check(GrammarReview.next(box: 1, due: 12, right: true, today: 12), 2, 15)
        check(GrammarReview.next(box: 2, due: 15, right: true, today: 15), 3, 22)
        check(GrammarReview.next(box: 3, due: 22, right: true, today: 22), 4, 36)
        check(GrammarReview.next(box: 4, due: 36, right: true, today: 36), 5, 66, "box 5: the 30-day interval still to pass")
        check(GrammarReview.next(box: 5, due: 66, right: true, today: 66), 5, nil, "right in box 5: passed")
        check(GrammarReview.next(box: 9, due: 66, right: true, today: 66), 5, nil, "a box out of range is clamped")
        check(GrammarReview.next(box: -3, due: 5, right: true, today: 5), 1, 6, "and so is a negative one")
        check(GrammarReview.next(box: 3, due: 22, right: false, today: 22), 0, 22, "wrong: the first box, due now")
        check(GrammarReview.next(box: 2, due: 30, right: true, today: 20), 2, 30, "flagged, not due: kept")
        check(GrammarReview.next(box: 5, due: nil, right: true, today: 20), 5, nil, "flagged at box 5: kept")
    }

    func testAnAnswerSchedulesTheItemAndClearsItsFlag() {
        var progress = GrammarProgress()
        progress.addToReview(time, today: 10)
        let item = time.practice[0].id
        progress.answered(time, item: item, right: false, day: 10, in: .tryIt)
        GrammarReview.answer(&progress, rule: time, item: item, right: true, today: 11, spanish: true)
        let entry = progress[time.id].items[item]
        XCTAssertEqual(entry?.box, 1)
        XCTAssertEqual(entry?.due, 12)
        XCTAssertNil(entry?.tryMiss)
        XCTAssertEqual(entry?.reviewed, true)
        GrammarReview.answer(&progress, rule: time, item: item, right: false, today: 12, spanish: true)
        XCTAssertEqual(progress[time.id].items[item]?.box, 0)
        XCTAssertEqual(progress[time.id].items[item]?.due, 12)
        GrammarReview.answer(&progress, rule: time, item: "not-an-item", right: true, today: 12, spanish: true)
        XCTAssertNil(progress[time.id].items["not-an-item"])
    }

    func testARuleLeavesReviewWhenEveryEligibleItemPassedItsLastBox() {
        let ages = rule("age-and-feelings")
        var progress = GrammarProgress()
        progress.addToReview(ages, today: 10)
        let english = ages.practice.filter { $0.textLang != "es" }
        // Box 5, due: the 30-day interval has run. Passing needs a right answer there, not just reaching box 5.
        for item in english { progress.scheduled(ages.id, item: item.id, box: 5, due: 20) }
        for item in english.dropLast() {
            GrammarReview.answer(&progress, rule: ages, item: item.id, right: true, today: 20, spanish: false)
            XCTAssertTrue(progress[ages.id].inReview)
            XCTAssertNil(progress[ages.id].items[item.id]?.due, "passed: no due day")
        }
        GrammarReview.answer(&progress, rule: ages, item: english.last!.id, right: true, today: 20, spanish: false)
        XCTAssertFalse(progress[ages.id].inReview, "the Spanish items are not this learner's")
        XCTAssertNil(progress[ages.id].lastPair)
        progress.leaveReview(ages.id)
        XCTAssertFalse(progress[ages.id].inReview, "leaving twice changes nothing")
    }

    func testAVisitSetsOrClearsTheLastPairOnlyOnceItsItemsAreAnswered() {
        var progress = GrammarProgress()
        let other = rule("his-her-its")
        progress.setLastPair(other.id, ItemPair(other.practice[0].id, other.practice[1].id))
        let cards = [GrammarReviewCard(ruleID: time.id, itemID: "a"), GrammarReviewCard(ruleID: other.id, itemID: other.practice[2].id),
                     GrammarReviewCard(ruleID: time.id, itemID: "b"), GrammarReviewCard(ruleID: time.id, itemID: "a", isRepeat: true)]
        var answered: Set<String> = ["\(time.id)/a"]
        GrammarReview.recordVisit(&progress, rule: time.id, cards: cards, answered: answered)
        XCTAssertNil(progress[time.id].lastPair, "only the first card answered: nothing recorded yet")
        answered.insert("\(time.id)/b")
        GrammarReview.recordVisit(&progress, rule: time.id, cards: cards, answered: answered)
        XCTAssertEqual(progress[time.id].lastPair, ItemPair("a", "b"), "a repeat is not one of the visit's items")
        GrammarReview.recordVisit(&progress, rule: other.id, cards: cards, answered: [])
        XCTAssertNotNil(progress[other.id].lastPair, "not answered: kept")
        GrammarReview.recordVisit(&progress, rule: other.id, cards: cards, answered: ["\(other.id)/\(other.practice[2].id)"])
        XCTAssertNil(progress[other.id].lastPair, "a visit of one item clears it")
        GrammarReview.recordVisit(&progress, rule: "no-cards", cards: cards, answered: answered)
        XCTAssertNil(progress["no-cards"].lastPair)
    }

    func testAnItemInReviewWithNoDueDayIsDueToday() {
        // A damaged file or a clock that went back: box below 5, no due day. It must not leave the rule stuck.
        var progress = GrammarProgress()
        progress.addToReview(time, today: 10)
        let stuck = time.practice[0].id
        progress.scheduled(time.id, item: stuck, box: 2, due: nil)
        XCTAssertTrue(session(progress, today: 5).map(\.itemID).contains(stuck), "due today although the day is before its due day")
        GrammarReview.answer(&progress, rule: time, item: stuck, right: true, today: 5, spanish: true)
        XCTAssertEqual(progress[time.id].items[stuck]?.box, 3)
        XCTAssertEqual(progress[time.id].items[stuck]?.due, 12, "box 2 goes to box 3, 7 days on")
        let passedItem = time.practice[1].id
        progress.scheduled(time.id, item: passedItem, box: 5, due: nil)
        XCTAssertFalse(session(progress, today: 50).map(\.itemID).contains(passedItem), "a passed item is not asked again")
    }

    func testARepeatComesAtLeastThreeCardsLater() {
        XCTAssertEqual(GrammarReview.repeatPosition(after: 0, count: 10), 4)
        XCTAssertEqual(GrammarReview.repeatPosition(after: 8, count: 10), 10, "at the end when fewer remain")
        XCTAssertEqual(GrammarReviewCard(ruleID: "r", itemID: "i").id, "r/i")
        XCTAssertEqual(GrammarReviewCard(ruleID: "r", itemID: "i", isRepeat: true).id, "r/i/again")
    }
}
