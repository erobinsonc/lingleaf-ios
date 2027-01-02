import XCTest

/// The screens the accessibility audit covers, opened by one walk that the audit and the Dynamic Type measurement both
/// use, so the two can never cover different screens; and the measurement of the elements on a screen.
extension LingleafUITests {
    /// Every audited screen, in the order the walk opens them.
    static let auditedScreens = [
        "Library", "Words", "Grammar", "Settings", "Grammar category", "Grammar pretest", "Grammar rule", "Verb page",
        "Reader", "Word card (half height)", "Word card", "Reader with a learning word and the Undo message",
        "Words with a word", "Words with a word due", "Review", "Review with the meaning",
        "Library with own books", "Your books", "Removed stories",
    ]

    /// Element types whose text is measured: texts, words in the reader (links) and buttons.
    static let measuredTypes: Set<XCUIElement.ElementType> = [.staticText, .link, .button]
    /// System controls whose text size is iOS's own, not the app's: never measured (the audit still checks them).
    static let systemChrome: Set<XCUIElement.ElementType> = [
        .tabBar, .navigationBar, .toolbar, .statusBar, .keyboard, .stepper, .segmentedControl, .searchField,
    ]
    /// Elements learners see but that are not text to read: the initial on a book's generated cover (part of a fixed-size
    /// cover image, hidden from VoiceOver, `BookCover`), and the sheet's grabber (UIKit's own, like the bars). Never
    /// measured; the audit still checks them, and a finding on one is never refuted, so it counts.
    static let notText: Set<String> = ["book-cover-initial"]
    static let systemLabels: Set<String> = ["Sheet Grabber"]
    /// The most drags a scrolling screen gets to reach its end (each moves about a third of the screen): Library's rows at
    /// the largest size take about one drag each. A screen that does not reach its end fails: the rest was not measured.
    static let maxDrags = 90
    /// How many times a button's first line of ink is measured (on different elements with its label, or as it scrolls).
    static let inkSamples = 4

    /// Opens every audited screen in turn and calls `visit` on each, with whether the screen scrolls (a list whose rows
    /// exist only while on screen, or a page longer than the screen at the largest size). The word card (a sheet: a drag
    /// changes its height or closes it), the reader (a whole book) and Review are not scrolled: what lies beyond their
    /// first screen is not measured, so an audit finding there is never refuted and counts. `launch` starts the app afresh
    /// with the given arguments; the walk launches it three times (a word due for review, and own books with a removed story, need
    /// their own launch arguments).
    func walkAuditedScreens(launch: ([String]) -> Void, visit: (_ screen: String, _ scrolls: Bool) throws -> Void) rethrows {
        launch(["-ui-testing"])
        for tab in ["Library", "Words", "Grammar", "Settings"] {
            app.returnToFront(before: "the \(tab) tab")
            app.tabBars.buttons[tab].tap()
            // The tab's own screen is there (its title), then still: another screen must not be audited in its place.
            if !app.navigationBars[tab].waitForExistence(timeout: 10) {
                app.logWhatIsInFront("the \(tab) tab did not open")
                XCTFail("the \(tab) tab did not open, so it was not audited")
            }
            try visit(tab, true)
        }
        app.tabBars.buttons["Grammar"].tap()
        // A category page (S20: the list shows one row per category), then one of its rules (its pretest first, then the rule
        // with its button pinned to the bottom edge).
        let list = app.navigationBars["Grammar"], category = app.navigationBars["Sentence building"]
        app.openGrammarCategory(["Sentence building", "Armar oraciones"])
        XCTAssertTrue(category.waitForExistence(timeout: 10))
        try visit("Grammar category", true)
        app.grammarRuleRow("His, her, its").tap()
        XCTAssertTrue(app.buttons["grammar-skip-pretest"].waitForExistence(timeout: 10))
        try visit("Grammar pretest", true)
        app.buttons["grammar-skip-pretest"].tap()
        XCTAssertTrue(app.buttons["Try it"].waitForExistence(timeout: 10))
        try visit("Grammar rule", true)
        // Back to the category page, then to the list.
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(button(startingWith: "His, her, its").waitForExistence(timeout: 10), "back on the category page")
        XCTAssertTrue(category.exists, "the row is the category page's, not one in Recent")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        XCTAssertTrue(list.waitForExistence(timeout: 10), "back on the Grammar list")
        // At the largest size the list was scrolled to reach the category: its first row exists only at the top.
        let verbs = app.buttons["grammar-irregular-verbs"]
        for _ in 0..<8 where !verbs.exists || !verbs.isHittable { app.swipeDown() }
        verbs.tap()
        let verb = app.descendants(matching: .any)["grammar-verb-row"].firstMatch
        XCTAssertTrue(verb.waitForExistence(timeout: 10))
        verb.tap()
        XCTAssertTrue(app.staticTexts["In sentences"].waitForExistence(timeout: 10))
        try visit("Verb page", true)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.tabBars.buttons["Library"].tap()
        button(startingWith: "The Red Boat").tap()
        XCTAssertTrue(app.links["beach"].firstMatch.waitForExistence(timeout: 10))
        try visit("Reader", false)
        // The audit has just changed the text size and put it back: the page can still be moving (run 52895005228).
        app.tapAtRest(app.links["beach"].firstMatch)
        let cardOpened = app.buttons["Save word"].waitForExistence(timeout: 10)
        if !cardOpened {
            app.logWhatIsInFront("no word card after tapping \"beach\"")
            // Cause unknown (0 in 146 tries, twice in CI). For the log only, the test fails all the same: was one tap lost, or
            // does the page no longer answer?
            let beach = app.links["beach"].firstMatch
            print("LOSTTAP frame \(beach.frame), hittable \(beach.isHittable)")
            beach.tap()
            print("LOSTTAP a second tap opens the card: \(app.buttons["Save word"].waitForExistence(timeout: 10))")
        }
        XCTAssertTrue(cardOpened, "the word card opens")
        // The card as learners first see it: half height, on iOS 26 a glass sheet over the book.
        try visit("Word card (half height)", false)
        // Then at full height, where text clipping is checked too.
        dragWordCardToFullHeight()
        try visit("Word card", false)

        // Populated states: save the word, then every screen that shows it.
        app.buttons["Save word"].tap()
        XCTAssertTrue(app.buttons["Save word"].waitForNonExistence(timeout: 10), "the card closes after Save word")
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5))
        try visit("Reader with a learning word and the Undo message", false)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.tabBars.buttons["Words"].tap()
        XCTAssertTrue(element(labelled: "beach").waitForExistence(timeout: 5))
        try visit("Words with a word", true)
        // New words are first due tomorrow: a word due now comes from the test launch argument.
        launch(["-ui-testing", "-ui-testing-due"])
        app.tabBars.buttons["Words"].tap()
        let review = reviewButton()
        try visit("Words with a word due", false)
        review.tap()
        XCTAssertTrue(app.buttons["Show meaning"].waitForExistence(timeout: 5))
        try visit("Review", false)
        app.buttons["Show meaning"].tap()
        XCTAssertTrue(app.staticTexts["ES: sea"].waitForExistence(timeout: 5))
        try visit("Review with the meaning", false)
        // The Library of a learner with books of their own who removed a story. Its rows are measured on "Your books" and
        // "Library": here only the first screen.
        launch(["-ui-testing", "-ui-testing-own-books", "-ui-testing-removed-story"])
        app.tabBars.buttons["Library"].tap()
        let all = app.buttons["library-see-all"]
        app.scroll(to: all)
        try visit("Library with own books", false)
        app.tapAtRest(all)
        XCTAssertTrue(app.navigationBars["Your books"].waitForExistence(timeout: 10))
        try visit("Your books", true)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        // The shortest level: the link is below the stories.
        let level = app.buttons["library-level"].firstMatch
        dragDown(to: level)
        app.tapAtRest(level)
        app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "A1 ")).firstMatch.tap()
        let removed = app.buttons["library-removed-stories"]
        dragDown(to: removed)
        app.tapAtRest(removed)
        XCTAssertTrue(app.navigationBars["Removed stories"].waitForExistence(timeout: 10))
        try visit("Removed stories", true)
    }

    /// Goes down a list to an element below, a third of a screen at a time and held so it does not glide: at the largest size a
    /// flick carried the level menu from below the screen to above it, each way, and it was never seen (run 53236226302).
    private func dragDown(to element: XCUIElement) {
        for _ in 0..<40 where !element.exists { drag(from: 0.7, to: 0.4, held: true) }
    }

    /// Drags the open word card to full height. A slow drag, not a swipe: the card's ScrollView takes a swipe as a scroll
    /// and bounces back. A drag that the ScrollView took anyway leaves the card at half height (run 47603908809 and
    /// 77f8b0c3: phonetic at 488.64 both times), so the drag is repeated, from the top edge of the card on the later tries,
    /// until the card really is at full height: waited for as a condition (polled), never as a fixed time. A card that
    /// never gets there fails.
    private func dragWordCardToFullHeight() {
        let phonetic = app.staticTexts["/test/"]
        // The one place of the full-height limit (points from the top of the screen) and of the grip offset above the text.
        let fullHeightLimit: CGFloat = 300, gripOffset: CGFloat = 60
        func isAtFullHeight() -> Bool { phonetic.exists && phonetic.frame.minY < fullHeightLimit }
        let window = app.windows.firstMatch
        let top = window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.02))
        for attempt in 1...3 where !isAtFullHeight() {
            let start = attempt == 1
                ? phonetic.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                : window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: max(0.1, (phonetic.frame.minY - gripOffset) / window.frame.height)))
            start.press(forDuration: 0.2, thenDragTo: top)
            let deadline = Date().addingTimeInterval(5)
            while Date() < deadline && !isAtFullHeight() {
                RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            }
            print("WORDCARD drag attempt \(attempt): phonetic at \(phonetic.exists ? phonetic.frame.minY : -1)")
        }
        XCTAssertTrue(isAtFullHeight(), "The word card should be at full height")
    }

    /// Measures every labelled text, link and button of the screen now showing, outside system controls (tab bar,
    /// navigation bar, stepper, segmented control, search field) and the UI-test probes. A screen that `scrolls` is
    /// measured in parts, dragged a third of a screen at a time until it stops moving (its end), then dragged back to the
    /// top, so a row that exists only while on screen, or text below the fold, is measured too.
    func measureScreen(scrolls: Bool) -> TypeSizes {
        var sizes = TypeSizes()
        _ = waitUntilSettled()
        var seen = collectMeasures(into: &sizes)
        // Rows that scroll sideways are measured to their end first, at the top of the screen.
        if scrolls { measureSideways(into: &sizes) }
        var drags = 0
        while scrolls, drags < Self.maxDrags {
            drag(from: 0.6, to: 0.3, held: true)
            drags += 1
            _ = waitUntilSettled()
            let now = collectMeasures(into: &sizes)
            // Nothing moved: the end of the screen.
            if now == seen { break }
            seen = now
        }
        if scrolls, drags == Self.maxDrags {
            attachEvidence("type-measure-end-not-reached")
            XCTFail("the end of the screen was not reached after \(drags) drags, so not all of it was measured")
        }
        // Back to the top, for the next step of the walk: drags twice as long, a few more than half as many as went down.
        for _ in 0..<(drags > 0 ? drags / 2 + 3 : 0) { drag(from: 0.2, to: 0.85) }
        if drags > 0 { _ = waitUntilSettled() }
        return sizes
    }

    /// The most drags a row that scrolls sideways gets to reach its end.
    static let maxSideDrags = 20

    /// Measures the rows that run off the right edge of the window (buttons cut off or beyond it, on screen vertically):
    /// each is dragged sideways until it stops moving, then dragged back.
    private func measureSideways(into sizes: inout TypeSizes) {
        guard let root = try? app.snapshot() else { return }
        let window = app.windows.firstMatch.frame
        var rows = Set<Int>()
        func visit(_ node: XCUIElementSnapshot) {
            if Self.systemChrome.contains(node.elementType) { return }
            let frame = node.frame
            if node.elementType == .button, !node.label.isEmpty, frame.maxX > window.maxX + 1,
               frame.midY > window.minY, frame.midY < window.maxY {
                rows.insert(Int(frame.midY))
            }
            for child in node.children { visit(child) }
        }
        visit(root)
        for row in rows.sorted() {
            let dy = (CGFloat(row) - window.minY) / window.height
            var seen = collectMeasures(into: &sizes)
            var drags = 0
            while drags < Self.maxSideDrags {
                drag(atHeight: dy, from: 0.75, to: 0.35)
                drags += 1
                _ = waitUntilSettled()
                let now = collectMeasures(into: &sizes)
                if now == seen { break }
                seen = now
            }
            if drags == Self.maxSideDrags {
                XCTFail("the end of the row at \(row) pt was not reached after \(drags) drags, so not all of it was measured")
            }
            for _ in 0..<(drags + 2) { drag(atHeight: dy, from: 0.35, to: 0.75) }
            _ = waitUntilSettled()
        }
    }

    /// A slow horizontal drag at a height given as a share of the window, between two shares of its width, held at its end
    /// so the row does not glide on: it moves by the drag's length exactly. A step of 40% of the width (157 pt on an
    /// iPhone 16) is shorter than the window less the widest chip, so each chip is wholly on screen at some step, where
    /// its first line is read; a flick's glide could carry a chip from beyond one edge to beyond the other (Level B1 at the
    /// largest size).
    private func drag(atHeight dy: CGFloat, from start: CGFloat, to end: CGFloat) {
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: start, dy: dy))
            .press(forDuration: 0.1, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: end, dy: dy)),
                   withVelocity: .slow, thenHoldForDuration: 0.3)
    }

    /// A slow vertical drag between two heights given as shares of the window, near the left edge (6% of the width): left of
    /// the sliders and steppers of Settings, whose value a drag starting on them would change. A drag that starts on a
    /// list row or an option button scrolls; it does not tap it. `held` (the measuring steps down) stops the content where
    /// the finger stops, with no glide, so it moves by 30% of the window: less than the visible height less the tallest
    /// element, so each element is wholly on screen at some step, where its first line is read. The drags back to the top
    /// glide.
    func drag(from start: CGFloat, to end: CGFloat, held: Bool = false) {
        let window = app.windows.firstMatch
        let from = window.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: start))
        let to = window.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: end))
        if held {
            from.press(forDuration: 0.1, thenDragTo: to, withVelocity: .slow, thenHoldForDuration: 0.3)
        } else {
            from.press(forDuration: 0.1, thenDragTo: to)
        }
    }

    /// Adds what the screen shows now to `sizes`: each element's frame height, and, for a button or a text whose frame is
    /// not surely one line of a style (a minimum height) lying fully on screen and clear of the bars, its first line of ink,
    /// from a screenshot, a few times per key. Returns where each element is, to tell whether a drag moved anything.
    private func collectMeasures(into sizes: inout TypeSizes) -> Set<String> {
        guard let root = try? app.snapshot() else { return [] }
        let window = app.windows.firstMatch.frame
        let tabBar = app.tabBars.firstMatch.exists ? app.tabBars.firstMatch.frame : CGRect.null
        // Pixels under the bars are not the element's own. In the strip above the tab bar scrolling content is blurred and
        // dimmed, which changes a line of ink by a fraction of a point: what is read there is kept apart and used only for
        // an element never read clear of it (the answers pinned above the tab bar in Review, which do not scroll).
        // A navigation bar behind a sheet covers nothing: none of its buttons can be touched. (At the largest size the word
        // card fills the screen, and its Listen button stands where the reader's bar is, behind it.)
        let bars = app.navigationBars.allElementsBoundByIndex.filter { bar in
            let buttons = bar.buttons.allElementsBoundByIndex
            return buttons.isEmpty || buttons.contains(where: \.isHittable)
        }
        let covered = bars.map(\.frame) + [tabBar]
        let strip = Glass.zone(above: tabBar)
        let pinned = app.otherElements["grammar-bottom-bar"]
        let pinnedFrame = pinned.exists ? pinned.frame : CGRect.null
        var pixels: Pixels?
        var found = sizes
        var positions = Set<String>()
        func visit(_ node: XCUIElementSnapshot) {
            if Self.systemChrome.contains(node.elementType) { return }
            let type = node.elementType, label = node.label, frame = node.frame
            if Self.measuredTypes.contains(type), !label.isEmpty, frame.height > 0, !Self.systemLabels.contains(label),
               ![Self.lastSpokenID, Self.spokenLogID].contains(node.identifier), !Self.notText.contains(node.identifier) {
                let key = Self.typeKey(type, label)
                positions.insert("\(key)@\(Int(frame.minX)),\(Int(frame.minY))")
                if found[key] == nil {
                    let texts = type == .button ? Self.texts(in: node) : []
                    found[key] = TypeMeasure(type: type, label: label, height: frame.height, holdsTexts: !texts.isEmpty)
                    found[key]?.texts = texts
                } else if found[key]?.heights.contains(frame.height) == false {
                    found[key]?.heights.append(frame.height)
                }
                let inPinned = !pinnedFrame.isNull && pinnedFrame.contains(frame)
                let clear = window.contains(frame) && !covered.contains { !$0.isNull && $0.intersects(frame) }
                    && (inPinned || pinnedFrame.isNull || !pinnedFrame.intersects(frame))
                let padded = type == .staticText && TypeGrowth.mayBePadded(frame.height)
                let inStrip = !strip.isNull && strip.intersects(frame)
                let taken = inStrip ? found[key]?.stripInks.count : found[key]?.inks.count
                if type == .button || padded, (taken ?? 0) < Self.inkSamples, clear {
                    if pixels == nil { pixels = Pixels(app: app) }
                    if let ink = pixels?.firstLineInkHeight(in: frame, shaped: type == .button) {
                        if inStrip { found[key]?.stripInks.append(ink) } else { found[key]?.inks.append(ink) }
                    }
                    if type == .button, found[key]?.holdsTexts == false, (found[key]?.extents.count ?? 0) < Self.inkSamples,
                       let extent = pixels?.inkExtent(in: frame) {
                        found[key]?.extents.append(extent)
                    }
                }
            }
            for child in node.children { visit(child) }
        }
        visit(root)
        sizes = found
        return positions
    }

    /// The keys of the labelled texts a button holds of its own (a list row combining its title and details), measured
    /// one by one; decorative ones left out.
    private static func texts(in node: XCUIElementSnapshot) -> [String] {
        node.children.flatMap { child -> [String] in
            let own = child.elementType == .staticText && !child.label.isEmpty && !notText.contains(child.identifier)
            return (own ? [typeKey(.staticText, child.label)] : []) + texts(in: child)
        }
    }
}
