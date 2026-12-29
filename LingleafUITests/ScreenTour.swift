import XCTest

/// Walks every main screen and attaches a screenshot of each one, in light
/// and dark mode and in English and Spanish. CI exports the attachments and
/// publishes them to the `screenshots` branch, so the app can be looked at
/// without running it. The tour asserts little on purpose: its job is to
/// capture what is on screen, the other UI tests check behaviour.
///
/// Shot numbers: the tour owns 01-79; the behaviour tests in `LingleafUITests` own 81-99 (their
/// names never collide with the tour's).
final class ScreenTour: XCTestCase {
    private struct Labels {
        let language: String
        let saveWord: String
        let undo: String
        let reviewNow: String
        let showMeaning: String
        let remembered: String
        let knowIt: String
        let privacyPolicy: String
        let get: String
        let read: String
        let listen: String
        /// A rule of the Grammar list, by the start of its row's label.
        let grammarRule: String
        let grammarTab: String
    }

    private static let english = Labels(
        language: "en", saveWord: "Save word", undo: "Undo", reviewNow: "Review now", showMeaning: "Show meaning",
        remembered: "I remembered", knowIt: "I know it", privacyPolicy: "Privacy policy",
        get: "Get", read: "Read", listen: "Listen", grammarRule: "His, her, its", grammarTab: "Grammar"
    )
    private static let spanish = Labels(
        language: "es", saveWord: "Guardar palabra", undo: "Deshacer", reviewNow: "Repasar ahora", showMeaning: "Mostrar significado",
        remembered: "Lo recordé", knowIt: "Ya la sé", privacyPolicy: "Política de privacidad",
        get: "Obtener", read: "Leer", listen: "Escuchar", grammarRule: "His, her, its", grammarTab: "Gramática"
    )
    /// The largest accessibility text size (AX5).
    private static let largestText = ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"]

    private var app: XCUIApplication!
    private var prefix = ""

    override func setUp() {
        continueAfterFailure = true
    }

    override func tearDown() {
        XCUIDevice.shared.appearance = .light
    }

    func testTourEnglishLight() { tour(Self.english, dark: false) }
    func testTourEnglishDark() { tour(Self.english, dark: true) }
    func testTourSpanishLight() { tour(Self.spanish, dark: false) }

    /// The largest text size (AX5) on the screens where words wrap the most.
    func testTourEnglishLargestText() { largestText(Self.english) }
    func testTourSpanishLargestText() { largestText(Self.spanish) }

    private func largestText(_ labels: Labels) {
        XCUIDevice.shared.appearance = .light
        prefix = "\(labels.language)-light-ax5"
        readingsTour(labels, extra: Self.largestText, unsureChosen: true, expression: true)
        reviewUnsure(labels, extra: Self.largestText)
        correctionsTour(labels, count: 1, extra: Self.largestText, undo: false)
        // Discover and About at the largest size: the screens whose rows wrap the most.
        launch(labels, ["-ui-testing"] + Self.largestText)
        tab(1)
        _ = app.buttons["level-filter-all"].waitForExistence(timeout: 10)
        snap("48-discover-ax5")
        tab(4)
        let privacy = app.buttons[labels.privacyPolicy].exists ? app.buttons[labels.privacyPolicy] : app.links[labels.privacyPolicy]
        for _ in 0..<12 where !privacy.isHittable { app.swipeUp() }
        snap("49-settings-about-ax5")
        // Grammar at the largest size: the list, and the question first (Skip moves to the navigation bar).
        launch(labels, ["-ui-testing"] + Self.largestText)
        tab(3)
        _ = app.buttons["grammar-irregular-verbs"].waitForExistence(timeout: 10)
        snap("60-grammar-list-ax5")
        // The rule is on its category page: this snapshot is that page, not the list.
        let first = app.grammarRuleRow(labels.grammarRule)
        snap("60b-grammar-category-ax5")
        if first.exists {
            first.tap()
            _ = app.buttons["grammar-skip-pretest"].waitForExistence(timeout: 10)
            snap("61-grammar-pretest-ax5")
        }
        storiesTour(labels, extra: Self.largestText)
        app.terminate()
    }

    /// Review of a word saved unsure: both readings and, below, the answers.
    private func reviewUnsure(_ labels: Labels, extra: [String]) {
        launch(labels, ["-ui-testing", "-ui-testing-due-unsure"] + extra)
        tab(2)
        // The word saved unsure as Words lists it: both readings in its row.
        snap("40-words-unsure-row")
        startReview(labels)
        if app.buttons[labels.showMeaning].waitForExistence(timeout: 5) { tapWhenHittable(app.buttons[labels.showMeaning]) }
        snap("22-review-unsure-meaning")
    }

    private func launch(_ labels: Labels, _ arguments: [String]) {
        app?.terminate()
        app = XCUIApplication()
        app.launchArguments = arguments + ["-AppleLanguages", "(\(labels.language))", "-AppleLocale", labels.language]
            + (XCUIDevice.shared.appearance == .dark ? ["-dark-mode"] : [])
        app.launch()
    }

    private func tour(_ labels: Labels, dark: Bool) {
        XCUIDevice.shared.appearance = dark ? .dark : .light
        prefix = "\(labels.language)-\(dark ? "dark" : "light")"
        launch(labels, ["-ui-testing", "-ui-testing-due"])

        let book = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "The Red Boat")).firstMatch
        _ = book.waitForExistence(timeout: 10)
        snap("01-library")

        tapWhenHittable(book)
        let word = app.links["beach"].firstMatch
        _ = word.waitForExistence(timeout: 10)
        snap("02-reader")

        tapWhenHittable(word)
        _ = app.buttons[labels.saveWord].waitForExistence(timeout: 10)
        snap("03-word-card")
        tapWhenHittable(app.buttons[labels.saveWord])
        // The reader confirms the save with an Undo message for a few seconds.
        let undo = app.buttons[labels.undo]
        if undo.waitForExistence(timeout: 5) {
            snap("04-undo-message")
            _ = undo.waitForNonExistence(timeout: 15)
        }
        _ = word.waitForExistence(timeout: 5)
        snap("05-reader-with-marked-word")
        goBack()

        tab(2)
        snap("06-words")
        let review = app.buttons["words-review"]
        if review.waitForExistence(timeout: 5) {
            tapWhenHittable(review)
            snap("07-review")
            tapWhenHittable(app.buttons[labels.showMeaning])
            snap("08-review-meaning")
            tapWhenHittable(app.buttons[labels.remembered])
            snap("09-review-done")
            goBack()
        }

        tab(1)
        _ = app.buttons["level-filter-all"].waitForExistence(timeout: 10)
        snap("10-discover")
        // A downloaded book: Get turns into the Read pill (the fake catalog answers at once).
        let get = app.buttons["\(labels.get) Little Wizard Stories of Oz"]
        if get.waitForExistence(timeout: 5) {
            tapWhenHittable(get)
            _ = app.buttons["\(labels.read) Little Wizard Stories of Oz"].waitForExistence(timeout: 10)
            snap("10b-discover-downloaded-book")
        }
        tapWhenHittable(app.buttons["level-filter-A2"])
        snap("11-discover-level-filter")
        tapWhenHittable(app.buttons["level-filter-all"])
        // A search (the fake catalog answers any query): results end with the public-domain notice.
        let search = app.searchFields.firstMatch
        if search.waitForExistence(timeout: 5) {
            tapWhenHittable(search)
            search.typeText("oz\n")
            _ = app.staticTexts["The Marvelous Land of Oz"].waitForExistence(timeout: 10)
            snap("11b-discover-search-results")
        }
        tab(4)
        snap("12-settings")
        let privacy = app.buttons[labels.privacyPolicy].exists ? app.buttons[labels.privacyPolicy] : app.links[labels.privacyPolicy]
        for _ in 0..<6 where !privacy.isHittable { app.swipeUp() }
        snap("13-settings-about")
        longDefinitions(labels)
        readingsTour(labels, extra: [], unsureChosen: true, expression: true)
        // Offline: the sentence has no translation, so the guide asks (SPEC S3).
        launch(labels, ["-ui-testing-offline", "-ui-testing-tour"])
        openTestStory()
        tapWord("left", labels)
        snap("16-word-card-unsure-offline")
        reviewUnsure(labels, extra: [])
        // No translation language yet: the language choice right below the sentence, then the guide.
        launch(labels, ["-ui-testing", "-ui-testing-tour", "-ui-testing-no-language"])
        openTestStory()
        tapWord("left", labels)
        snap("23-word-card-unsure-no-language")
        correctionsTour(labels, count: 1, extra: [], undo: true)
        correctionsTour(labels, count: 5, extra: [], undo: false)
        storiesTour(labels)
        moreScreens(labels)
        grammarTour(labels)
        app.terminate()
    }

    /// The Grammar tab (SPEC S20, S21): the list with two rules Practiced (one is In Review in the data) and "Recent", a rule page, and
    /// a rule at the daily limit.
    private func grammarTour(_ labels: Labels) {
        launch(labels, ["-ui-testing", "-ui-testing-grammar-states", "-ui-testing-grammar-recent"])
        app.tabBars.buttons[labels.grammarTab].tap()
        _ = app.buttons["grammar-irregular-verbs"].waitForExistence(timeout: 10)
        snap("50-grammar-list")
        // 13 rules or more: the list is one row per category (S20); the rule is on its category page.
        let rule = app.grammarRuleRow(labels.grammarRule)
        snap("50b-grammar-category")
        if rule.exists {
            rule.tap()
            // A rule never answered or skipped starts with a question; the rule is under it.
            if app.buttons["grammar-skip-pretest"].waitForExistence(timeout: 10) {
                snap("51-grammar-pretest")
                app.buttons["grammar-option-0"].tap()
                if app.buttons["grammar-see-rule"].waitForExistence(timeout: 5) {
                    snap("52-grammar-pretest-answered")
                    app.buttons["grammar-see-rule"].tap()
                }
            }
            snap("53-grammar-rule")
            if app.buttons["grammar-primary"].waitForExistence(timeout: 5) {
                app.buttons["grammar-primary"].tap()
                if app.buttons["grammar-option-0"].waitForExistence(timeout: 5) {
                    snap("54-grammar-item")
                    for number in 1...3 {
                        if number > 1 { _ = app.buttons["grammar-option-0"].waitForExistence(timeout: 5) }
                        app.buttons["grammar-option-0"].tap()
                        if number == 1 { snap("55-grammar-feedback") }
                        let next = app.buttons["grammar-next"]
                        if next.waitForExistence(timeout: 5) { next.tap() }
                    }
                    snap("56-grammar-result")
                }
            }
        }
        launch(labels, ["-ui-testing"])
        app.tabBars.buttons[labels.grammarTab].tap()
        let verbs = app.buttons["grammar-irregular-verbs"]
        if verbs.waitForExistence(timeout: 10) {
            verbs.tap()
            let row = app.descendants(matching: .any)["grammar-verb-row"].firstMatch
            if row.waitForExistence(timeout: 10) {
                snap("57-grammar-verbs")
                row.tap()
                RunLoop.current.run(until: Date().addingTimeInterval(1))
                snap("58-grammar-verb-page")
                let save = app.buttons["verb-save-0"]
                for _ in 0..<8 where !(save.exists && save.isHittable) { app.swipeUp() }
                if save.exists { save.tap() }
                RunLoop.current.run(until: Date().addingTimeInterval(1))
                snap("60-grammar-verb-saved")
            }
        }
        launch(labels, ["-ui-testing", "-ui-testing-grammar-limit"])
        app.tabBars.buttons[labels.grammarTab].tap()
        _ = app.buttons["grammar-irregular-verbs"].waitForExistence(timeout: 10)
        // The first rule of Prepositions, on its category page; its title starts the same in English and Spanish.
        let limited = app.grammarRuleRow("In, on, at")
        XCTAssertTrue(limited.exists, "the rule of the daily-limit screenshot is on its category page")
        if limited.exists {
            limited.tap()
            if app.buttons["grammar-skip-pretest"].waitForExistence(timeout: 5) { app.buttons["grammar-skip-pretest"].tap() }
            RunLoop.current.run(until: Date().addingTimeInterval(1))
            snap("59-grammar-rule-daily-limit")
        }
    }

    /// The app's own stories (SPEC S19): the Library rows, Discover's stories at a level, a story in the
    /// reader and the cards of a word with the story's sense and of a name.
    private func storiesTour(_ labels: Labels, extra: [String] = []) {
        launch(labels, ["-ui-testing"] + extra)
        _ = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "The Red Boat")).firstMatch.waitForExistence(timeout: 10)
        snap("24-library-original-stories")
        openStory(labels, level: "A1", title: "A Shoe in the Fridge")
        snap("26-story-reader")
        tapWord("mom", labels)
        snap("27-story-word-card")
        launch(labels, ["-ui-testing"] + extra)
        openStory(labels, level: "A2", title: "The Oven Next Door")
        tapWord("Blue", labels)
        snap("28-story-name-card")
    }

    /// Discover at `level`, then Read on the story `title`.
    private func openStory(_ labels: Labels, level: String, title: String) {
        tab(1)
        let chip = app.buttons["level-filter-\(level)"]
        if chip.waitForExistence(timeout: 10) { tapWhenHittable(chip) }
        snap("25-discover-original-stories-\(level)")
        let read = app.buttons["\(labels.read) \(title)"]
        if read.waitForExistence(timeout: 5) { tapWhenHittable(read) }
    }

    /// Screens the main tour doesn't reach: Words with nothing saved, Discover offline and with a
    /// download that fails, a library of long titles, resuming a book, and where the privacy link goes.
    private func moreScreens(_ labels: Labels) {
        launch(labels, ["-ui-testing"])
        tab(2)
        snap("41-words-empty")
        launch(labels, ["-ui-testing-offline"])
        tab(1)
        snap("42-discover-offline")
        // The fake catalog has one book that is "not available right now": its row says so.
        launch(labels, ["-ui-testing"])
        tab(1)
        let unavailable = app.buttons["\(labels.get) The Marvelous Land of Oz"]
        if unavailable.waitForExistence(timeout: 10) {
            tapWhenHittable(unavailable)
            RunLoop.current.run(until: Date().addingTimeInterval(2))
            snap("43-discover-download-failed")
        }
        launch(labels, ["-ui-testing", "-ui-testing-long-titles"])
        _ = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "The Extraordinary")).firstMatch.waitForExistence(timeout: 10)
        snap("44-library-long-titles")
        // Resuming: leave a book part-way and open it again.
        launch(labels, ["-ui-testing"])
        let book = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "A Day at the Market")).firstMatch
        if book.waitForExistence(timeout: 10) {
            tapWhenHittable(book)
            // Scroll only once the text is up and the saved position restored (the reader restores it
            // 0.5 s after it appears): a swipe during the restore fought the reader's own scroll on CI
            // (run 42519053992: the app never went idle and the next tap timed out for minutes).
            _ = app.links.firstMatch.waitForExistence(timeout: 10)
            RunLoop.current.run(until: Date().addingTimeInterval(2))
            app.swipeUp()
            RunLoop.current.run(until: Date().addingTimeInterval(1))
            goBack()
            snap("45-library-resume-row")
            if book.waitForExistence(timeout: 10) {
                tapWhenHittable(book)
                RunLoop.current.run(until: Date().addingTimeInterval(1.5))
                snap("46-reader-resumed")
            }
        }
        privacyPolicyPage(labels)
    }

    /// The privacy link opens the policy in the app's browser view, at the Spanish summary in Spanish.
    private func privacyPolicyPage(_ labels: Labels) {
        launch(labels, ["-ui-testing"])
        tab(4)
        let privacy = app.buttons[labels.privacyPolicy].exists ? app.buttons[labels.privacyPolicy] : app.links[labels.privacyPolicy]
        for _ in 0..<12 where !privacy.isHittable { app.swipeUp() }
        guard privacy.exists else { return }
        tapWhenHittable(privacy)
        // The page comes from the network: give it a moment, and keep whatever it shows.
        RunLoop.current.run(until: Date().addingTimeInterval(6))
        snap("47-privacy-policy-page")
    }

    /// The test story's unsure "left" and expression "bound for", the senses in Words and a verb
    /// with a regular twin in Review.
    private func readingsTour(_ labels: Labels, extra: [String], unsureChosen: Bool, expression: Bool) {
        launch(labels, ["-ui-testing", "-ui-testing-tour", "-ui-testing-due-lie"] + extra)
        openTestStory()
        tapWord("left", labels)
        snap("14-word-card-unsure")
        if unsureChosen {
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "the left")).firstMatch
            if row.waitForExistence(timeout: 5) { tapWhenHittable(row) }
            _ = app.staticTexts.matching(NSPredicate(format: "label CONTAINS %@", "Definition of left")).firstMatch
                .waitForExistence(timeout: 10)
            snap("15-word-card-unsure-chosen")
        }
        if app.buttons[labels.saveWord].waitForExistence(timeout: 5) { tapWhenHittable(app.buttons[labels.saveWord]) }
        if expression {
            tapWord("bound", labels)
            snap("17-word-card-expression")
            if app.buttons[labels.saveWord].waitForExistence(timeout: 5) { tapWhenHittable(app.buttons[labels.saveWord]) }
        }
        goBack()
        tab(2)
        if expression { snap("18-words-senses") }
        startReview(labels)
        snap("21-review-prompt-sentence")
    }

    /// Words with the corrections card for `count` words; with `undo`, after Undo too.
    private func correctionsTour(_ labels: Labels, count: Int, extra: [String], undo: Bool) {
        launch(labels, ["-ui-testing", "-ui-testing-corrections-\(count)"] + extra)
        tab(2)
        let cardUndo = app.buttons[labels.undo].firstMatch
        _ = cardUndo.waitForExistence(timeout: 10)
        snap(count == 1 ? "19-words-corrections" : "19-words-corrections-\(count)")
        if undo, cardUndo.exists {
            tapWhenHittable(cardUndo)
            snap("20-words-corrections-undone")
        }
    }

    private func openTestStory() {
        let story = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Test Story")).firstMatch
        if story.waitForExistence(timeout: 10) { tapWhenHittable(story) }
    }

    /// Taps `word` in the reader and waits for its card.
    private func tapWord(_ word: String, _ labels: Labels) {
        let link = app.links[word].firstMatch
        if link.waitForExistence(timeout: 10) { tapWhenHittable(link, onFirstLineIfNeeded: true) }
        _ = app.buttons[labels.listen].firstMatch.waitForExistence(timeout: 10)
    }

    private func startReview(_ labels: Labels) {
        let review = app.buttons["words-review"]
        if review.waitForExistence(timeout: 10) { tapWhenHittable(review) }
        _ = app.buttons[labels.showMeaning].waitForExistence(timeout: 5)
    }


    /// The fake dictionary gives "sand" a definition of several lines and "waves" one over
    /// 500 characters, which the card cuts and marks as shortened.
    private func longDefinitions(_ labels: Labels) {
        tab(0)
        let book = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "The Red Boat")).firstMatch
        guard book.waitForExistence(timeout: 10) else { return }
        tapWhenHittable(book)
        for (word, name) in [("sand", "03b-word-card-long-definition"), ("waves", "03c-word-card-shortened-definition")] {
            let link = app.links[word].firstMatch
            guard link.waitForExistence(timeout: 10) else { continue }
            tapWhenHittable(link)
            _ = app.buttons[labels.knowIt].waitForExistence(timeout: 10)
            snap(name)
            tapWhenHittable(app.buttons[labels.knowIt])
            _ = app.buttons[labels.knowIt].waitForNonExistence(timeout: 10)
        }
    }

    /// Taps a tab. After going back from the reader (which hides the tab bar) the bar slides
    /// back in: wait for it, and keep evidence if it never comes back.
    private func tab(_ index: Int) {
        let bar = app.tabBars.firstMatch
        if !bar.waitForExistence(timeout: 10) {
            // The back tap did not land (the reader was still closing, or the tap hit mid-animation): the
            // action is repeated once, not the test. Evidence is kept either way.
            let back = app.navigationBars.buttons.element(boundBy: 0)
            if back.exists, back.isHittable { back.tap() }
            let shot = XCTAttachment(screenshot: app.screenshot())
            shot.name = "evidence-no-tab-bar"
            shot.lifetime = .keepAlways
            add(shot)
            let tree = XCTAttachment(string: app.debugDescription)
            tree.name = "evidence-no-tab-bar-hierarchy"
            tree.lifetime = .keepAlways
            add(tree)
            _ = bar.waitForExistence(timeout: 10)
        }
        tapWhenHittable(bar.buttons.element(boundBy: index))
    }

    /// Existing is not tappable: a sheet is still sliding in, the tab bar is still sliding back, a button is
    /// under a translucent layer. Waits (up to `timeout`) until the element can be hit, then taps. If it is still
    /// not hittable (off screen in a list: XCTest scrolls to it itself; a long word wrapped over lines at the largest
    /// text size: tapped on its first line), the tap is left to XCTest, which fails with its own message when it
    /// cannot. An element that does not exist fails here, named. Nothing is skipped.
    private func tapWhenHittable(_ element: XCUIElement, timeout: TimeInterval = 6, onFirstLineIfNeeded: Bool = false) {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if element.exists, element.isHittable {
                element.tap()
                return
            }
            RunLoop.current.run(until: Date().addingTimeInterval(0.25))
        }
        guard element.exists else {
            XCTFail("\(element) does not exist, so it cannot be tapped")
            return
        }
        if onFirstLineIfNeeded {
            element.coordinate(withNormalizedOffset: CGVector(dx: 0.15, dy: 0.15)).tap()
        } else {
            element.tap()
        }
    }

    private func goBack() {
        tapWhenHittable(app.navigationBars.buttons.element(boundBy: 0))
    }

    private func snap(_ name: String) {
        // Lets the screen settle (sheets, translations) before capturing.
        RunLoop.current.run(until: Date().addingTimeInterval(1))
        let attachment = XCTAttachment(screenshot: app.screenshot())
        attachment.name = "\(prefix)-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }
}
