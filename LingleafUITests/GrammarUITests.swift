import XCTest

/// The Grammar tab (SPEC S20, S21): the list, "Recent", search, and the rule page. Rules and practice are bundled, so
/// nothing here depends on the network; progress comes from launch arguments (`GrammarSeeds`) in a fresh folder.
/// The default test setup has a Spanish translation language and an English interface, so the rule text starts in
/// Spanish ("Español" selected), as the SPEC's vector says.
final class GrammarUITests: XCTestCase {
    var app: XCUIApplication!

    /// Launches with the seeds, opens the Grammar tab.
    func launch(_ seeds: String..., language: String = "en") {
        continueAfterFailure = false
        app = XCUIApplication()
        let locale = language == "es" ? "es_CO" : "en_US"
        app.launchArguments = ["-ui-testing"] + seeds + ["-AppleLanguages", "(\(language))", "-AppleLocale", locale]
        app.launch()
        app.tabBars.buttons[language == "es" ? "Gramática" : "Grammar"].tap()
        XCTAssertTrue(app.navigationBars[language == "es" ? "Gramática" : "Grammar"].waitForExistence(timeout: 10))
    }

    /// A row of a rule: its label is "<title>, <level>", its value the state. From 13 rules the list shows categories (S20),
    /// so the rule is reached through its category page unless "Recent" or a search shows it.
    func row(_ title: String) -> XCUIElement { app.grammarRuleRow(title) }

    /// A list builds its rows as they scroll into view, so a row further down is not there until the list is scrolled.
    @discardableResult
    func reveal(_ element: XCUIElement) -> Bool {
        _ = element.waitForExistence(timeout: 3)
        for _ in 0..<8 where !element.exists || !element.isHittable { app.swipeUp() }
        return element.exists
    }

    /// Opens a rule and, when a question is offered first (a rule never answered or skipped), skips it: these tests are about
    /// the rule page. The pretest has its own tests (`GrammarPracticeUITests`).
    func openRule(_ title: String) {
        row(title).tap()
        let skip = app.buttons["grammar-skip-pretest"]
        if skip.waitForExistence(timeout: 3) { skip.tap() }
    }

    func header(_ text: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", text)).firstMatch
    }

    /// The Undo message that names the rule (as the page shows it: the page may be in Spanish, "His, her, its (posesivos)")
    /// and ends with `ending` is on screen. When it is not, the screen's tree goes to the log: a failure on a runner can
    /// then be read without the result bundle.
    func messageShows(containing name: String, ending: String) -> Bool {
        let message = app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@ AND label CONTAINS %@ AND label ENDSWITH %@",
                                                           "“", name, ending)).firstMatch
        if message.waitForExistence(timeout: 5) { return true }
        print("MESSAGE-MISSING '\(name)'\n\(app.debugDescription)")
        return false
    }

    func back() { app.navigationBars.buttons.element(boundBy: 0).tap() }

    /// The list keeps its scroll position when a page is closed: "Recent" is at the top.
    func scrollToTop() {
        for _ in 0..<8 { app.swipeDown() }
    }

    // MARK: The list

    func testTheListShowsTheCategoriesWithTheirRulesLevelsAndStates() {
        launch("-ui-testing-grammar-states")
        // 13 rules or more: one row per category (S20). With a Spanish translation language (the default test setup) Sounds and Words
        // come first and the core categories still start on the first screen, with no scrolling.
        let sentence = app.buttons["Sentence building"]
        XCTAssertTrue(sentence.waitForExistence(timeout: 5), "the first category of the file is on the first screen")
        XCTAssertTrue(sentence.isHittable, "…and is reachable without scrolling")
        XCTAssertTrue((sentence.value as? String)?.hasSuffix("rules") == true, "its count, and nothing practiced: no 'practiced' part")
        let verbs = app.buttons["Verbs and tenses"]
        let counted = "one Practiced, one In Review that earned Practiced: both count"
        XCTAssertTrue((verbs.value as? String)?.hasSuffix(", 2 practiced") == true, counted)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "en-light-grammar-list"
        shot.lifetime = .keepAlways
        add(shot)
        verbs.tap()
        XCTAssertEqual(row("Irregular past").value as? String, "Practiced")
        XCTAssertEqual(row("Irregular past").label, "Irregular past, A2, Elementary")
        XCTAssertEqual(row("The -s in the present").value as? String, "In Review", "In Review overrides Practiced (S20)")
        let page = XCTAttachment(screenshot: app.screenshot())
        page.name = "en-light-grammar-category"
        page.lifetime = .keepAlways
        add(page)
        back()
        sentence.tap()
        XCTAssertEqual(row("His, her, its").label, "His, her, its, A1, Beginner", "commas, no dot, in what a screen reader says")
        XCTAssertEqual(row("His, her, its").value as? String, "New", "a New rule draws no state, VoiceOver says New")
    }

    func testRecentShowsOnlyOnceThreeRulesHaveBeenOpened() {
        launch()
        XCTAssertFalse(header("Recent").exists, "no rule opened yet")
        for title in ["His, her, its", "Irregular past", "Questions and negatives"] {
            openRule(title)
            XCTAssertTrue(app.buttons["Try it"].waitForExistence(timeout: 5), "\(title) opened")
            back()
            XCTAssertTrue(row(title).waitForExistence(timeout: 5), "back on its category page")
            back()
            XCTAssertTrue(app.buttons["grammar-irregular-verbs"].waitForExistence(timeout: 5), "back on the list")
            scrollToTop()
            if title != "Questions and negatives" { XCTAssertFalse(header("Recent").exists, "after fewer than 3 openings") }
        }
        XCTAssertTrue(header("Recent").waitForExistence(timeout: 5), "3 rules opened")
    }

    func testRecentListsTheLastOpenedFirst() {
        launch("-ui-testing-grammar-recent")
        XCTAssertTrue(header("Recent").exists)
        let rows = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@ OR label BEGINSWITH %@ OR label BEGINSWITH %@",
                                                    "His, her, its", "Irregular past", "Questions and negatives"))
        // The seed opened his-her-its, irregular-past, do-does-did (oldest first): Recent shows the newest first.
        XCTAssertTrue(rows.element(boundBy: 0).label.hasPrefix("Questions and negatives"), "newest first")
        rows.element(boundBy: 0).tap()
        let skip = app.buttons["grammar-skip-pretest"]
        if skip.waitForExistence(timeout: 3) { skip.tap() }
        XCTAssertTrue(app.buttons["Try it"].waitForExistence(timeout: 5) || app.buttons["Practice"].exists, "a Recent row opens its rule")
        back()
        XCTAssertTrue(app.navigationBars["Grammar"].waitForExistence(timeout: 5), "back to the list it came from")
    }

    // MARK: Search

    func testSearchFindsRulesInBothLanguagesAndSaysWhenNothingMatches() {
        launch()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("pasado")
        XCTAssertTrue(header("Rules").waitForExistence(timeout: 5), "the section header is always there")
        XCTAssertTrue(row("Irregular past").waitForExistence(timeout: 5), "found by its Spanish word")
        XCTAssertFalse(app.buttons["Sentence building"].exists, "the categories give way to the results")
        app.buttons["Clear text"].tap()
        search.typeText("zzz")
        XCTAssertTrue(
            app.staticTexts["Nothing matches. Try a shorter word, like in, on or at, or a verb, like go or ir."]
                .waitForExistence(timeout: 5), "one message that names both kinds of example"
        )
        XCTAssertTrue(header("Rules").exists)
    }

    // MARK: The rule page

    func testARulePageShowsTheRuleItsExamplesAndTheButton() {
        launch()
        openRule("His, her, its")
        XCTAssertTrue(app.buttons["Try it"].waitForExistence(timeout: 5), "a rule whose items were never shown starts with Try it")
        XCTAssertTrue(header("Examples").exists)
        XCTAssertTrue(header("Don't mix up").exists)
        XCTAssertTrue(header("If you speak Spanish").exists)
        XCTAssertTrue(app.staticTexts["Practiced: right answers on 2 different days."].exists)
        let inReview = "In Review: this rule's questions will come back when you review."
        XCTAssertFalse(app.staticTexts[inReview].exists, "only for a rule In Review")
        XCTAssertTrue(app.buttons["Add to Review"].exists, "a rule not in Review can be added (S25)")
        XCTAssertFalse(app.buttons["Remove from Review"].exists)
        XCTAssertFalse(app.staticTexts["In your books"].exists, "In your books comes later: nothing stands in its place")
        XCTAssertTrue(app.staticTexts["The prince lost his shoe."].exists, "the example in English")
        XCTAssertTrue(app.staticTexts["El príncipe perdió su zapato."].exists, "its bundled translation (translation language Spanish)")
        let listen = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Listen, The prince lost his shoe."))
        XCTAssertEqual(listen.count, 1, "Listen says which sentence it reads")
        XCTAssertGreaterThanOrEqual(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Listen, ")).count, 3)
        XCTAssertGreaterThanOrEqual(listen.firstMatch.frame.width, 44)
        XCTAssertGreaterThanOrEqual(listen.firstMatch.frame.height, 44)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "en-light-grammar-rule"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testTheRuleLanguageStartsInSpanishForASpanishTranslationAndTheChoiceSwitchesIt() {
        launch()
        openRule("His, her, its")
        let picker = app.segmentedControls.firstMatch
        XCTAssertTrue(picker.waitForExistence(timeout: 5))
        XCTAssertEqual(picker.label, "Rule language")
        XCTAssertTrue(picker.buttons["Español"].isSelected, "translation Spanish, interface English: the rule is in Spanish")
        XCTAssertTrue(app.staticTexts["His, her, its (posesivos)"].exists, "the title in Spanish")
        picker.buttons["English"].tap()
        XCTAssertTrue(app.staticTexts["His, her, its"].waitForExistence(timeout: 5), "the rule switched to English at once")
        XCTAssertFalse(app.staticTexts["His, her, its (posesivos)"].exists)
        XCTAssertTrue(picker.buttons["English"].isSelected)
        // The choice is kept for every rule: the next rule opens in English too.
        back()
        openRule("Irregular past")
        XCTAssertTrue(app.segmentedControls.firstMatch.buttons["English"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.segmentedControls.firstMatch.buttons["English"].isSelected, "a choice, once made, is never absent again")
        app.segmentedControls.firstMatch.buttons["Español"].tap()
        XCTAssertTrue(app.segmentedControls.firstMatch.buttons["Español"].isSelected)
    }

    func testARuleInReviewSaysSoAndCanBeRemovedWithUndo() {
        launch("-ui-testing-grammar-states")
        openRule("The -s in the present")
        XCTAssertTrue(app.staticTexts["In Review: this rule's questions will come back when you review."].waitForExistence(timeout: 5))
        let remove = app.buttons["Remove from Review"]
        XCTAssertTrue(reveal(remove))
        remove.tap()
        XCTAssertTrue(messageShows(containing: "-s", ending: "” removed from Review"))
        XCTAssertTrue(app.buttons["Add to Review"].waitForExistence(timeout: 5))
        app.buttons["Undo"].tap()
        XCTAssertTrue(app.buttons["Remove from Review"].waitForExistence(timeout: 5), "Undo puts the rule back in Review")
    }

    // MARK: Review (S25)

    func testAddingARuleToReviewSaysWhenItStartsAndUndoTakesItOut() {
        launch()
        openRule("His, her, its")
        let add = app.buttons["Add to Review"]
        XCTAssertTrue(reveal(add))
        add.tap()
        XCTAssertTrue(messageShows(containing: "His, her, its", ending: "” added to Review. Starts tomorrow."))
        XCTAssertTrue(app.buttons["Remove from Review"].waitForExistence(timeout: 5))
        app.buttons["Undo"].tap()
        XCTAssertTrue(app.buttons["Add to Review"].waitForExistence(timeout: 5))
    }

    func testNoReviewCardWhenNothingIsDue() {
        launch("-ui-testing-grammar-states")
        XCTAssertTrue(app.buttons["grammar-irregular-verbs"].waitForExistence(timeout: 5), "the list is on screen")
        XCTAssertTrue(app.buttons["Sentence building"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.descendants(matching: .any)["grammar-review-card"].exists, "added today: due tomorrow, no card")
    }

    func testAReviewSessionAsksTheDueExercisesAndRepeatsAMiss() {
        launch("-ui-testing-grammar-review-due")
        let card = app.descendants(matching: .any)["grammar-review-card"]
        XCTAssertTrue(card.waitForExistence(timeout: 5), "a rule exercise is due: the card shows")
        XCTAssertEqual(card.label, "Review rules")
        XCTAssertTrue((card.value as? String)?.hasSuffix("exercises due") == true)
        card.tap()
        XCTAssertTrue(app.staticTexts["Exercise 1 of 2"].waitForExistence(timeout: 5), "2 items of the one rule")
        app.buttons["grammar-not-sure"].tap()
        app.buttons["grammar-next"].tap()
        XCTAssertTrue(app.staticTexts["Exercise 2 of 3"].waitForExistence(timeout: 5), "a miss is asked once more: M grows by 1")
        let result = app.descendants(matching: .any)["grammar-review-result"]
        for _ in 0..<3 where !result.exists {
            let notSure = app.buttons["grammar-not-sure"]
            if notSure.waitForExistence(timeout: 5) { notSure.tap() }
            let next = app.buttons["grammar-next"]
            if next.waitForExistence(timeout: 5) { next.tap() }
        }
        XCTAssertTrue(result.waitForExistence(timeout: 5), "the end screen")
        XCTAssertTrue(result.label.hasPrefix("Done for now."), "missed items are due again now")
        XCTAssertTrue(app.buttons["Back to Grammar"].exists, "back names where the session started")
        XCTAssertTrue(app.buttons["Keep going"].exists)
        app.buttons["Back to Grammar"].tap()
        XCTAssertTrue(card.waitForExistence(timeout: 5))
    }

    func testTheWordsTabHasARowForDueRuleExercises() {
        launch("-ui-testing-grammar-review-due")
        app.tabBars.buttons["Words"].tap()
        let row = app.descendants(matching: .any)["words-review-rules"]
        XCTAssertTrue(row.waitForExistence(timeout: 5), "one secondary row under the words card")
        XCTAssertEqual(row.label, "Review rules")
        row.tap()
        XCTAssertTrue(app.buttons["grammar-not-sure"].waitForExistence(timeout: 5), "the same session")
    }

    func testTheButtonSaysPracticeOnceAnItemAfterTheFirstWasShown() {
        launch("-ui-testing-grammar-seen")
        openRule("His, her, its")
        XCTAssertTrue(app.buttons["Practice"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["Try it"].exists)
    }

    func testAtSixItemsAnsweredTodayTheButtonGivesWayToTheLimitText() {
        launch("-ui-testing-grammar-limit")
        openRule("In, on, at: time")
        XCTAssertTrue(
            app.staticTexts["You've finished today's practice for this rule. Try another rule, or come back tomorrow."]
                .waitForExistence(timeout: 5)
        )
        XCTAssertFalse(app.buttons["Try it"].exists)
        XCTAssertFalse(app.buttons["Practice"].exists)
        app.buttons["See other rules"].tap()
        XCTAssertTrue(app.navigationBars["Prepositions"].waitForExistence(timeout: 5), "back to the page of the rule's category")
    }

    func testWithFourAnsweredTodayThereIsStillARoundOfTwo() {
        launch("-ui-testing-grammar-answered-4")
        openRule("In, on, at: time")
        XCTAssertTrue(app.buttons["Practice"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["You've finished today's practice for this rule. Try another rule, or come back tomorrow."].exists)
    }

    // MARK: Spanish

    func testTheTabTheListAndTheRulePageAreInSpanish() {
        launch("-ui-testing-grammar-states", "-ui-testing-grammar-recent", language: "es")
        XCTAssertTrue(header("Recientes").exists)
        let verbs = app.buttons["Verbos y tiempos"]
        XCTAssertTrue(verbs.waitForExistence(timeout: 5), "a category row, in Spanish")
        XCTAssertTrue((verbs.value as? String)?.hasSuffix(", 2 practicadas") == true, "the count in Spanish")
        let words = app.buttons["Palabras y partes de palabras"]
        XCTAssertTrue(words.waitForExistence(timeout: 5), "the longest title, first for a Spanish speaker")
        XCTAssertLessThan(words.frame.height, 80, "its title and count are two short lines, not a wrapped block")
        verbs.tap()
        let practiced = app.buttons.matching(NSPredicate(format: "value == %@", "Practicada")).firstMatch
        XCTAssertTrue(reveal(practiced), "the state word in Spanish")
        XCTAssertTrue(reveal(app.buttons.matching(NSPredicate(format: "value == %@", "Nueva")).firstMatch))
        XCTAssertTrue(reveal(app.buttons.matching(NSPredicate(format: "value == %@", "En el Repaso")).firstMatch), "In Review in Spanish")
        practiced.tap()
        let skip = app.buttons["grammar-skip-pretest"]
        if skip.waitForExistence(timeout: 3) { skip.tap() }
        XCTAssertTrue(app.buttons["Pruébalo"].waitForExistence(timeout: 5) || app.buttons["Practicar"].exists)
        XCTAssertEqual(app.segmentedControls.firstMatch.label, "Idioma de la regla")
        XCTAssertTrue(app.staticTexts["Practicada: respuestas correctas en 2 días distintos."].exists)
        XCTAssertTrue(header("Ejemplos").exists)
    }
}
