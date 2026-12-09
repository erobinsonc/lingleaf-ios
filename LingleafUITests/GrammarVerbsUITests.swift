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

    /// 0.5.0 holds back the sentences, Save word and Review (SPEC, Grammar tab): nothing of them shows or stands in their place.
    func testTheVerbPageShowsNothingThatIsHeldBackForNow() {
        openVerbs()
        verbRow("lie, lay, lain").tap()
        XCTAssertTrue(app.navigationBars["lie"].waitForExistence(timeout: 5))
        for held in ["In sentences", "Save word", "Add to Review", "In your books"] {
            XCTAssertFalse(app.staticTexts[held].exists || app.buttons[held].exists, "\(held) comes in 0.5.1")
        }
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
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "His, her, its")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        row.tap()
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
    }
}
