import XCTest

/// The parts of the tour on the app's own stories, the verb page their cards open, and the phrasal verbs.
extension ScreenTour {
    /// The app's own stories (SPEC S19): the Library rows, a story in the
    /// reader and the cards of a word with the story's sense and of a name.
    func storiesTour(_ labels: Labels, extra: [String] = []) {
        launch(labels, ["-ui-testing"] + extra)
        _ = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "The Red Boat")).firstMatch.waitForExistence(timeout: 10)
        snap("24-library-original-stories")
        openStory("A Shoe in the Fridge")
        snap("26-story-reader")
        scrollIntoReach(app.links["mom"].firstMatch)
        tapWord("mom", labels)
        snap("27-story-word-card")
        launch(labels, ["-ui-testing"] + extra)
        openStory("The Oven Next Door")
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

    /// Taps the Library row of `title`, scrolled to.
    private func openStory(_ title: String) {
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", title)).firstMatch
        _ = row.waitForExistence(timeout: 5)
        scrollIntoReach(row)
        tapWhenHittable(row)
        XCTAssertTrue(app.links.firstMatch.waitForExistence(timeout: 10), "\(title) opens in the reader")
    }

    /// The Library's level menu open, its hardest level, a story removed (the question, the row, the page), and the
    /// library of a learner who comes from an earlier version with books of their own (SPEC S13).
    func libraryTour(_ labels: Labels) {
        launch(labels, ["-ui-testing"])
        let menu = app.buttons["library-level"].firstMatch
        XCTAssertTrue(menu.waitForExistence(timeout: 10), "the level menu")
        snap("10-library-first-launch")
        tapWhenHittable(menu)
        let hardest = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "C2")).firstMatch
        XCTAssertTrue(hardest.waitForExistence(timeout: 5), "the menu lists the levels")
        snap("10b-library-level-menu")
        tapWhenHittable(hardest)
        let story = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "The Second Violin")).firstMatch
        XCTAssertTrue(story.waitForExistence(timeout: 5), "the C2 stories")
        snap("11-library-level-c2")
        story.swipeLeft()
        let remove = app.buttons[labels.remove].firstMatch
        XCTAssertTrue(remove.waitForExistence(timeout: 5), "the swipe offers to remove it")
        remove.tap()
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        snap("11b-library-remove-story")
        app.buttons.matching(identifier: labels.remove).allElementsBoundByIndex.last { $0.isHittable }?.tap()
        XCTAssertTrue(story.waitForNonExistence(timeout: 5), "the story left the library")
        let removed = app.buttons["library-removed-stories"]
        _ = removed.waitForExistence(timeout: 5)
        scrollIntoReach(removed)
        snap("11c-library-end")
        tapWhenHittable(removed)
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        snap("11d-library-removed-stories")
        launch(labels, ["-ui-testing", "-ui-testing-own-books"])
        let all = app.buttons["library-see-all"]
        XCTAssertTrue(all.waitForExistence(timeout: 10), "more than three own books")
        snap("11e-library-own-books")
        tapWhenHittable(all)
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        snap("11f-library-all-own-books")
        let classic = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Daisy Miller")).firstMatch
        scrollIntoReach(classic)
        classic.swipeLeft()
        let delete = app.buttons[labels.delete].firstMatch
        XCTAssertTrue(delete.waitForExistence(timeout: 5), "the swipe offers to delete it")
        delete.tap()
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        snap("11g-library-delete-classic")
        lockedDataTour(labels, shot: "11h")
    }

    /// A library that can't be read (SPEC, "Saved files that can't be read"): the alert, and the Library after "Continue".
    func lockedDataTour(_ labels: Labels, extra: [String] = [], shot: String) {
        launch(labels, ["-ui-testing", "-ui-testing-locked-books"] + extra)
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 10), "the app says that it can't read it")
        snap("\(shot)-locked-data-alert")
        app.alerts.buttons[labels.goOn].firstMatch.tap()
        XCTAssertTrue(app.buttons["locked-data-try-again"].waitForExistence(timeout: 5), "the Library says it too")
        snap("\(shot)2-locked-data-library")
        launch(labels, ["-ui-testing", "-ui-testing-locked-words"] + extra)
        XCTAssertTrue(app.alerts.firstMatch.waitForExistence(timeout: 10), "the app says that it can't read them")
        app.alerts.buttons[labels.goOn].firstMatch.tap()
        tab(1)
        snap("\(shot)3-locked-data-words")
    }

    /// The Library at the largest text size: its rows without covers, the level menu, own books and a removed story.
    func libraryLargestTour(_ labels: Labels, extra: [String]) {
        launch(labels, ["-ui-testing", "-ui-testing-own-books", "-ui-testing-removed-story"] + extra)
        let all = app.buttons["library-see-all"]
        app.scroll(to: all)
        snap("48c-library-own-books-ax5")
        app.tapAtRest(all)
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        snap("48d-library-all-own-books-ax5")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.tapAtRest(app.buttons["library-level"].firstMatch)
        let easiest = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "A1 ")).firstMatch
        XCTAssertTrue(easiest.waitForExistence(timeout: 5), "the menu lists the levels")
        snap("48e-library-level-menu-ax5")
        easiest.tap()
        let removed = app.buttons["library-removed-stories"]
        app.scroll(to: removed)
        snap("48f-library-end-ax5")
        app.tapAtRest(removed)
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        snap("48g-library-removed-stories-ax5")
        lockedDataTour(labels, extra: extra, shot: "48h-ax5")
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
