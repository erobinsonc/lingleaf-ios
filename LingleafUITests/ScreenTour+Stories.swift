import XCTest

/// The parts of the tour on the app's own stories, the verb page their cards open, and the phrasal verbs.
extension ScreenTour {
    /// The app's own stories (SPEC S19): the Library rows, Discover's stories at a level, a story in the
    /// reader and the cards of a word with the story's sense and of a name.
    func storiesTour(_ labels: Labels, extra: [String] = []) {
        launch(labels, ["-ui-testing"] + extra)
        _ = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "The Red Boat")).firstMatch.waitForExistence(timeout: 10)
        snap("24-library-original-stories")
        openStory(labels, level: "A1", title: "A Shoe in the Fridge")
        snap("26-story-reader")
        scrollIntoReach(app.links["mom"].firstMatch)
        tapWord("mom", labels)
        snap("27-story-word-card")
        launch(labels, ["-ui-testing"] + extra)
        openStory(labels, level: "A2", title: "The Oven Next Door")
        scrollIntoReach(app.links["Blue"].firstMatch)
        tapWord("Blue", labels)
        snap("28-story-name-card")
        // S24: the card of an irregular form, and the verb page its forms open.
        launch(labels, ["-ui-testing"] + extra)
        let market = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "A Day at the Market")).firstMatch
        _ = market.waitForExistence(timeout: 10)
        scrollIntoReach(market)
        tapWhenHittable(market)
        XCTAssertTrue(app.links.firstMatch.waitForExistence(timeout: 10), "the story opens in the reader")
        scrollIntoReach(app.links["took"].firstMatch)
        tapWord("took", labels)
        let forms = app.buttons["card-verb-link"]
        XCTAssertTrue(forms.waitForExistence(timeout: 10), "the card shows the verb's forms")
        snap("29-word-card-verb-forms")
        tapWhenHittable(forms)
        XCTAssertTrue(app.buttons["verb-page-done"].waitForExistence(timeout: 5), "the forms open the verb page")
        snap("30-verb-page-from-card")
    }

    /// Discover at `level`, then Read on the story `title`.
    func openStory(_ labels: Labels, level: String, title: String) {
        tab(1)
        let chip = app.buttons["level-filter-\(level)"]
        XCTAssertTrue(chip.waitForExistence(timeout: 10), "the \(level) chip")
        // At the largest text sizes the chips start under the tab bar, and the last ones are beyond the right edge.
        scrollIntoReach(chip)
        let row = app.scrollViews.containing(.button, identifier: "level-filter-all").firstMatch
        for _ in 0..<6 where !chip.isHittable { row.swipeLeft(velocity: .slow) }
        tapWhenHittable(chip)
        snap("25-discover-original-stories-\(level)")
        let read = app.buttons["\(labels.read) \(title)"]
        _ = read.waitForExistence(timeout: 5)
        scrollIntoReach(read)
        tapWhenHittable(read)
        XCTAssertTrue(app.links.firstMatch.waitForExistence(timeout: 10), "\(title) opens in the reader")
    }

    /// The Phrasal verbs category and its first rule (its title starts the same in English and Spanish).
    func phrasalVerbsTour(_ labels: Labels) {
        launch(labels, ["-ui-testing"])
        app.tabBars.buttons[labels.grammarTab].tap()
        _ = app.buttons["grammar-irregular-verbs"].waitForExistence(timeout: 10)
        app.openGrammarCategory(["Phrasal verbs"])
        let rule = app.buttons.matching(NSPredicate(format: "label CONTAINS %@", "wake up, get up, put on")).firstMatch
        XCTAssertTrue(rule.waitForExistence(timeout: 5), "the first phrasal verbs rule")
        snap("62-grammar-phrasal-category")
        scrollIntoReach(rule)
        tapWhenHittable(rule)
        let skip = app.buttons["grammar-skip-pretest"]
        if skip.waitForExistence(timeout: 5) { skip.tap() }
        XCTAssertTrue(app.buttons["grammar-primary"].waitForExistence(timeout: 5), "the rule page")
        snap("63-grammar-phrasal-rule")
    }

    /// Scrolls down until the middle of `element` is between the bars.
    private func scrollIntoReach(_ element: XCUIElement) {
        let window = app.windows.firstMatch.frame
        for _ in 0..<12 where !element.exists || element.frame.midY > window.height - 120 { app.swipeUp(velocity: .slow) }
    }
}
