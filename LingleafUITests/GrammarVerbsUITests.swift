import XCTest

/// The irregular verbs (SPEC S24): the first row of the Grammar list, the verb list and its search, Listen on a row, and a
/// verb page.
final class GrammarVerbsUITests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.tabBars.buttons["Grammar"].tap()
    }

    func openVerbs() {
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Irregular verbs")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10), "the first row of the list")
        row.tap()
        XCTAssertTrue(app.navigationBars["Irregular verbs"].waitForExistence(timeout: 5))
    }

    /// A list builds its rows as they scroll in: a verb further down is found by scrolling.
    func reveal(_ element: XCUIElement) -> XCUIElement {
        _ = element.waitForExistence(timeout: 3)
        for _ in 0..<12 where !element.exists || !element.isHittable { app.swipeUp() }
        return element
    }

    /// The top of a page, where Save word is.
    func revealUp(_ element: XCUIElement) -> XCUIElement {
        _ = element.waitForExistence(timeout: 3)
        for _ in 0..<6 where !element.isHittable { app.swipeDown() }
        return element
    }

    func verbRow(_ forms: String) -> XCUIElement {
        reveal(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", forms)).firstMatch)
    }

    func testTheFirstRowOpensTheVerbListWithTwoLineRows() {
        openVerbs()
        let take = verbRow("take, took, taken")
        XCTAssertTrue(take.exists, "every form of each slot")
        XCTAssertEqual(take.value as? String, "tomar, llevar; tardar", "the table's Spanish meanings for a Spanish translation language")
        XCTAssertTrue(verbRow("learn, learned / learnt, learned / learnt").exists, "a slot with two forms shows both")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "en-light-grammar-verbs"
        shot.lifetime = .keepAlways
        add(shot)
    }

    func testARowHasNoListenAndTheVerbPageHas() {
        openVerbs()
        XCTAssertFalse(app.buttons["Listen, take"].exists, "Listen is on the verb's page, not on every row")
        verbRow("take, took, taken").tap()
        let listen = app.buttons["Listen, took"]
        XCTAssertTrue(listen.waitForExistence(timeout: 5))
        XCTAssertGreaterThanOrEqual(listen.frame.width, 44)
        XCTAssertGreaterThanOrEqual(listen.frame.height, 44)
        listen.tap()
        XCTAssertTrue(app.navigationBars["take"].exists, "still on the page")
    }

    /// "In your books" is still held back (SPEC, Grammar tab): nothing of it shows or stands in its place.
    func testTheVerbPageShowsNothingThatIsHeldBackForNow() {
        openVerbs()
        verbRow("take, took, taken").tap()
        XCTAssertTrue(app.staticTexts["In sentences"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["In your books"].exists)
    }

    /// A sentence is one element: its label, the sentence, its translation.
    func sentence(_ label: String) -> XCUIElement {
        app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH %@", label + ". ")).firstMatch
    }

    /// S24: every sentence has its label, its Spanish line and its own Listen; Save word becomes a state with Undo.
    func testAVerbPageShowsItsSentencesAndSavesTheVerb() {
        openVerbs()
        verbRow("take, took, taken").tap()
        XCTAssertTrue(app.staticTexts["In sentences"].waitForExistence(timeout: 5))
        for label in ["Habits and facts", "Right now", "In the past", "Before now", "Should"] {
            XCTAssertTrue(sentence(label).exists, label)
        }
        XCTAssertGreaterThan(app.staticTexts["In sentences"].frame.minY, app.buttons["verb-save-0"].frame.maxY, "Save word comes first")
        let listen = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Listen, ' AND label ENDSWITH '.'"))
        XCTAssertEqual(listen.count, 10, "one Listen for each sentence")

        XCTAssertFalse(app.staticTexts.matching(NSPredicate(format: "label BEGINSWITH 'Will save'")).firstMatch.exists, "take is clear")
        revealUp(app.buttons["verb-save-0"]).tap()
        let saved = app.descendants(matching: .any)["verb-saved-0"]
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["verb-save-0"].exists)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "en-light-grammar-verb-saved"
        shot.lifetime = .keepAlways
        add(shot)
        XCTAssertGreaterThanOrEqual(app.buttons["verb-undo-0"].frame.height, 44)
        app.buttons["verb-undo-0"].tap()
        XCTAssertTrue(app.buttons["verb-save-0"].waitForExistence(timeout: 5), "Undo offers Save word again")

        // Saved again, then opened again: saved, with no Undo that would throw its review progress away.
        revealUp(app.buttons["verb-save-0"]).tap()
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        app.navigationBars.buttons.element(boundBy: 0).tap()
        verbRow("take, took, taken").tap()
        XCTAssertTrue(saved.waitForExistence(timeout: 5))
        XCTAssertFalse(app.buttons["verb-undo-0"].exists)
        app.tabBars.buttons["Words"].tap()
        XCTAssertTrue(app.staticTexts["take"].firstMatch.waitForExistence(timeout: 5), "the verb is in Words")
    }

    /// The two verbs spelled "lie" are saved apart, and each says which one it saves.
    func testAVerbWithATwinSavesEachSenseApart() {
        openVerbs()
        verbRow("lie, lay, lain").tap()
        XCTAssertTrue(app.navigationBars["lie"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Will save: to lie (estar acostado, tumbarse)"].exists)
        XCTAssertTrue(app.staticTexts["Will save: to lie (mentir)"].exists)
        reveal(app.buttons["verb-save-1"]).tap()
        XCTAssertTrue(app.descendants(matching: .any)["verb-saved-1"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["verb-save-0"].exists, "the other sense is not saved")
        XCTAssertEqual(app.buttons["verb-save-0"].label, "Save word, to lie (estar acostado, tumbarse)")
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "en-light-grammar-verb-twin-saved"
        shot.lifetime = .keepAlways
        add(shot)
    }

    /// S24: the card of an irregular form shows the verb's forms, which open its page over the card.
    func testTheCardOfAnIrregularFormOpensItsVerbPage() {
        app.tabBars.buttons["Library"].tap()
        reveal(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "A Day at the Market")).firstMatch).tap()
        let word = app.links["took"].firstMatch
        XCTAssertTrue(word.waitForExistence(timeout: 10))
        word.tap()
        let link = app.buttons["card-verb-link"]
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        XCTAssertEqual(link.label, "take, took, taken")
        XCTAssertEqual(link.value as? String, "In the text: took")
        XCTAssertFalse(app.staticTexts["In the text: took"].exists, "the line of forms already marks it")
        // At half height iOS 26 draws the card slightly smaller: what counts is the size on screen.
        XCTAssertGreaterThanOrEqual(link.frame.height, 44)
        for label in ["Listen", "Listen to the sentence", "Read from here", "I know it", "Save word"] {
            let control = app.buttons[label].firstMatch
            XCTAssertTrue(control.exists, "\(label) is on the card")
            XCTAssertGreaterThanOrEqual(control.frame.height, 44, label)
            XCTAssertGreaterThanOrEqual(control.frame.width, 44, label)
        }
        let language = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'Translation language'")).firstMatch
        XCTAssertTrue(language.exists, "the language menu is on the card")
        XCTAssertGreaterThanOrEqual(language.frame.height, 44)
        let shot = XCTAttachment(screenshot: app.screenshot())
        shot.name = "en-light-card-verb-link"
        shot.lifetime = .keepAlways
        add(shot)
        link.tap()
        XCTAssertTrue(app.staticTexts["In sentences"].waitForExistence(timeout: 5))
        let sheet = XCTAttachment(screenshot: app.screenshot())
        sheet.name = "en-light-card-verb-page"
        sheet.lifetime = .keepAlways
        add(sheet)
        revealUp(app.buttons["verb-save-0"]).tap()
        XCTAssertTrue(app.descendants(matching: .any)["verb-saved-0"].waitForExistence(timeout: 5))
        app.buttons["verb-page-done"].tap()
        XCTAssertTrue(link.waitForExistence(timeout: 5), "back on the card")
        XCTAssertTrue(app.buttons["Saved"].waitForExistence(timeout: 5), "the card knows the verb is saved")
    }

    private func relaunchWithVerbs(tab: String) {
        app.terminate()
        app.launchArguments.append("-ui-testing-verbs")
        app.launch()
        app.tabBars.buttons[tab].tap()
    }

    /// S24: from "lied" the page opens at "mentir" and its own Save word, not at the other verb.
    func testTheCardOfTheTwinOpensThePageAtTheTwin() {
        relaunchWithVerbs(tab: "Library")
        openTheTwinAndSaveIt(shotName: "en-light-card-verb-page-twin")
    }

    /// The same in a language whose translations arrive after the page and make it longer.
    func testThePageStaysAtTheTwinWhenTheTranslationsArrive() {
        app.launchArguments.append("-ui-testing-language-fr")
        relaunchWithVerbs(tab: "Library")
        openTheTwinAndSaveIt(shotName: nil)
    }

    private func openTheTwinAndSaveIt(shotName: String?) {
        reveal(app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Two Friends")).firstMatch).tap()
        let word = app.links["lied"].firstMatch
        XCTAssertTrue(word.waitForExistence(timeout: 10))
        word.tap()
        let link = app.buttons["card-verb-link"]
        XCTAssertTrue(link.waitForExistence(timeout: 10))
        link.tap()
        let save = app.buttons["verb-save-1"]
        XCTAssertTrue(save.waitForExistence(timeout: 5))
        let inView = XCTNSPredicateExpectation(predicate: NSPredicate(format: "isHittable == true"), object: save)
        XCTAssertEqual(XCTWaiter.wait(for: [inView], timeout: 5), .completed, "the twin's Save word is in view without scrolling")
        if let shotName {
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = shotName
            shot.lifetime = .keepAlways
            add(shot)
        }
        save.tap()
        XCTAssertTrue(app.descendants(matching: .any)["verb-saved-1"].waitForExistence(timeout: 5))
    }

    /// S24: a verb marked as known says so; Save word puts it in review and Undo makes it known again.
    func testAKnownVerbCanBeSavedForReviewAndUndone() {
        relaunchWithVerbs(tab: "Grammar")
        openVerbs()
        verbRow("take, took, taken").tap()
        let known = app.staticTexts["Marked as known"]
        XCTAssertTrue(known.waitForExistence(timeout: 5))
        app.buttons["verb-save-0"].tap()
        XCTAssertTrue(app.descendants(matching: .any)["verb-saved-0"].waitForExistence(timeout: 5))
        XCTAssertFalse(known.exists)
        app.buttons["verb-undo-0"].tap()
        XCTAssertTrue(known.waitForExistence(timeout: 5), "known again")
    }

    func testAVerbPageShowsItsLevelAndItsForms() {
        openVerbs()
        verbRow("take, took, taken").tap()
        XCTAssertTrue(app.navigationBars["take"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.staticTexts["Forms"].exists)
        XCTAssertTrue(app.staticTexts["took"].exists)
        XCTAssertTrue(app.staticTexts["have taken"].exists, "the hint under the past participle")
        XCTAssertTrue(app.buttons["Listen, took"].exists)
        XCTAssertTrue(app.staticTexts["A1 · Beginner"].exists || app.staticTexts["A1, Beginner"].exists)
    }

    func testSearchingTheVerbListFindsAFormAndAMeaning() {
        openVerbs()
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("took")
        XCTAssertTrue(verbRow("take, took, taken").waitForExistence(timeout: 5))
        app.buttons["Clear text"].tap()
        search.typeText("tomar")
        XCTAssertTrue(verbRow("take, took, taken").waitForExistence(timeout: 5), "found by its Spanish meaning")
    }

    func testTheGrammarSearchHasARulesAndAVerbsSectionAndSaysWhatToTry() {
        let search = app.searchFields.firstMatch
        XCTAssertTrue(search.waitForExistence(timeout: 5))
        search.tap()
        search.typeText("took")
        XCTAssertTrue(app.staticTexts.matching(NSPredicate(format: "label ==[c] %@", "Verbs")).firstMatch.waitForExistence(timeout: 5))
        XCTAssertTrue(verbRow("take, took, taken").exists)
        app.buttons["Clear text"].tap()
        search.typeText("zzz")
        let nothing = "Nothing matches. Try a shorter word, like in, on or at, or a verb, like go or ir."
        XCTAssertTrue(app.staticTexts[nothing].waitForExistence(timeout: 5))
        XCTAssertFalse(app.staticTexts["No rules match. Try a shorter word, like in, on or at."].exists, "one message, not two")
    }
}

/// A translation language other than Spanish (SPEC S21, S24): the examples and the verb meanings are translated on the
/// device. UI tests use the fake translator ("ES: " in front), so nothing depends on the language being installed.
final class GrammarTranslationUITests: XCTestCase {
    var app: XCUIApplication!

    override func setUp() {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-ui-testing-language-fr", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.tabBars.buttons["Grammar"].tap()
    }

    func testExamplesAreTranslatedOnTheDeviceAndTheBundledSpanishIsNotShown() {
        app.grammarRuleRow("His, her, its").tap()
        let skip = app.buttons["grammar-skip-pretest"]
        if skip.waitForExistence(timeout: 5) { skip.tap() }
        XCTAssertTrue(app.staticTexts["ES: The prince lost his shoe."].waitForExistence(timeout: 10), "translated on the device")
        XCTAssertFalse(app.staticTexts["El príncipe perdió su zapato."].exists)
        XCTAssertFalse(app.buttons["Download"].exists, "an installed language needs no download")
    }

    func testTheVerbListShowsTheTranslationOfToTakeAsItsMeaning() {
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Irregular verbs")).firstMatch.tap()
        let take = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "take, took, taken")).firstMatch
        for _ in 0..<12 where !take.exists || !take.isHittable { app.swipeUp() }
        XCTAssertEqual(take.value as? String, "ES: to take")
        take.tap()
        XCTAssertTrue(app.staticTexts["In sentences"].waitForExistence(timeout: 5))
        let isTranslated = NSPredicate(format: "label BEGINSWITH 'Right now. ' AND label CONTAINS 'ES: '")
        let translated = app.staticTexts.matching(isTranslated).firstMatch
        XCTAssertTrue(translated.waitForExistence(timeout: 5), "the sentences are translated on the device too")
    }
}
