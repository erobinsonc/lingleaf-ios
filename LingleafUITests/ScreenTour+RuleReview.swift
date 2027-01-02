import XCTest

/// The part of the tour on rule Review (SPEC S25).
extension ScreenTour {
    /// A rule in Review whose exercises are due today: its row in Words, the card on Grammar, the rule in its category, one
    /// exercise answered and the end of the session.
    func ruleReviewTour(_ labels: Labels) {
        launch(labels, ["-ui-testing", "-ui-testing-grammar-review-due"])
        tab(1)
        XCTAssertTrue(app.descendants(matching: .any)["words-review-rules"].waitForExistence(timeout: 10), "the row in Words")
        snap("64-words-review-rules-row")
        app.tabBars.buttons[labels.grammarTab].tap()
        let card = app.buttons["grammar-review-card"]
        XCTAssertTrue(card.waitForExistence(timeout: 10), "the card on Grammar")
        snap("65-grammar-review-card")
        app.openGrammarCategory(["Sentence building", "Armar oraciones"])
        XCTAssertTrue(app.grammarRuleRow(labels.grammarRule).exists, "the rule in its category")
        snap("66-grammar-category-in-review")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(card.waitForExistence(timeout: 10), "back on the list")
        card.tap()
        let notSure = app.buttons["grammar-not-sure"]
        let next = app.buttons["grammar-next"]
        let result = app.descendants(matching: .any)["grammar-review-result"]
        // Two exercises, and each miss comes back once.
        for number in 1...4 where !result.exists {
            guard notSure.waitForExistence(timeout: 5) else { break }
            notSure.tap()
            guard next.waitForExistence(timeout: 5) else { break }
            if number == 1 { snap("67-rule-review-answered") }
            next.tap()
        }
        XCTAssertTrue(result.waitForExistence(timeout: 5), "the end of the session")
        snap("68-rule-review-done")
    }
}
