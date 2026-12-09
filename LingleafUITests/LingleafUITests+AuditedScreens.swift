import XCTest

/// The screens the accessibility audit covers, opened by one walk that the audit and the Dynamic Type measurement both
/// use, so the two can never cover different screens; and the measurement of the elements on a screen.
extension LingleafUITests {
    /// Every audited screen, in the order the walk opens them.
    static let auditedScreens = [
        "Library", "Discover", "Words", "Grammar", "Settings", "Grammar pretest", "Grammar rule", "Reader",
        "Word card (half height)", "Word card", "Reader with a learning word and the Undo message", "Words with a word",
        "Review", "Review with the meaning",
    ]

    /// Element types whose text is measured: texts, words in the reader (links) and buttons.
    static let measuredTypes: Set<XCUIElement.ElementType> = [.staticText, .link, .button]
    /// System controls whose text size is iOS's own, not the app's: never measured (the audit still checks them).
    static let systemChrome: Set<XCUIElement.ElementType> = [
        .tabBar, .navigationBar, .toolbar, .statusBar, .keyboard, .stepper, .segmentedControl, .searchField,
    ]
    /// The most drags a scrolling screen gets to reach its end (each moves about a third of the screen): Library's rows at
    /// the largest size take about one drag each. A screen that does not reach its end fails: the rest was not measured.
    static let maxDrags = 60
    /// How many times a button's first line of ink is measured (on different elements with its label, or as it scrolls).
    static let inkSamples = 4

    /// Opens every audited screen in turn and calls `visit` on each, with whether the screen scrolls (a list whose rows
    /// exist only while on screen, or a page longer than the screen at the largest size). The word card (a sheet: a drag
    /// changes its height or closes it), the reader (a whole book) and Review are not scrolled: what lies beyond their
    /// first screen is not measured, so an audit finding there is never refuted and counts. `launch` starts the app afresh
    /// with the given arguments; the walk launches it twice (a word due for review needs its own launch argument).
    func walkAuditedScreens(launch: ([String]) -> Void, visit: (_ screen: String, _ scrolls: Bool) throws -> Void) rethrows {
        launch(["-ui-testing"])
        for tab in ["Library", "Discover", "Words", "Grammar", "Settings"] {
            app.tabBars.buttons[tab].tap()
            // The tab's own screen is there (its title), then still.
            _ = app.navigationBars[tab].waitForExistence(timeout: 10)
            try visit(tab, true)
        }
        app.tabBars.buttons["Grammar"].tap()
        // A Grammar rule page (its pretest first, then the rule with its button pinned to the bottom edge).
        button(startingWith: "His, her, its").tap()
        XCTAssertTrue(app.buttons["grammar-skip-pretest"].waitForExistence(timeout: 10))
        try visit("Grammar pretest", true)
        app.buttons["grammar-skip-pretest"].tap()
        XCTAssertTrue(app.buttons["Try it"].waitForExistence(timeout: 10))
        try visit("Grammar rule", true)
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.tabBars.buttons["Library"].tap()
        button(startingWith: "The Red Boat").tap()
        XCTAssertTrue(app.links["beach"].firstMatch.waitForExistence(timeout: 10))
        try visit("Reader", false)
        app.links["beach"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Save word"].waitForExistence(timeout: 10))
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
        button(startingWith: "Review now").tap()
        XCTAssertTrue(app.buttons["Show meaning"].waitForExistence(timeout: 5))
        try visit("Review", false)
        app.buttons["Show meaning"].tap()
        XCTAssertTrue(app.staticTexts["ES: sea"].waitForExistence(timeout: 5))
        try visit("Review with the meaning", false)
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
        var drags = 0
        while scrolls, drags < Self.maxDrags {
            drag(from: 0.6, to: 0.3)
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

    /// A slow vertical drag between two heights given as shares of the window, near the left edge (6% of the width): left of
    /// the sliders and steppers of Settings, whose value a drag starting on them would change. A drag that starts on a
    /// list row or an option button scrolls; it does not tap it.
    private func drag(from start: CGFloat, to end: CGFloat) {
        let window = app.windows.firstMatch
        window.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: start))
            .press(forDuration: 0.1, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: end)))
    }

    /// Adds what the screen shows now to `sizes`: each element's frame height, and for a button lying fully on screen
    /// (clear of the bars) its first line of ink, from a screenshot, a few times per key. Returns where each element is,
    /// to tell whether a drag moved anything.
    private func collectMeasures(into sizes: inout TypeSizes) -> Set<String> {
        guard let root = try? app.snapshot() else { return [] }
        let window = app.windows.firstMatch.frame
        let tabBar = app.tabBars.firstMatch.exists ? app.tabBars.firstMatch.frame : CGRect.null
        // Pixels under the bars or the blur above the tab bar are not the button's own.
        let covered = app.navigationBars.allElementsBoundByIndex.map(\.frame) + [tabBar, Glass.zone(above: tabBar)]
        let pinned = app.otherElements["grammar-bottom-bar"]
        let pinnedFrame = pinned.exists ? pinned.frame : CGRect.null
        var pixels: Pixels?
        var found = sizes
        var positions = Set<String>()
        func visit(_ node: XCUIElementSnapshot) {
            if Self.systemChrome.contains(node.elementType) { return }
            let type = node.elementType, label = node.label, frame = node.frame
            if Self.measuredTypes.contains(type), !label.isEmpty, frame.height > 0,
               ![Self.lastSpokenID, Self.spokenLogID].contains(node.identifier) {
                let key = Self.typeKey(type, label)
                positions.insert("\(key)@\(Int(frame.minX)),\(Int(frame.minY))")
                if found[key] == nil {
                    found[key] = TypeMeasure(type: type, label: label, height: frame.height)
                } else if found[key]?.heights.contains(frame.height) == false {
                    found[key]?.heights.append(frame.height)
                }
                let inPinned = !pinnedFrame.isNull && pinnedFrame.contains(frame)
                let clear = window.contains(frame) && !covered.contains { !$0.isNull && $0.intersects(frame) }
                    && (inPinned || pinnedFrame.isNull || !pinnedFrame.intersects(frame))
                if type == .button, (found[key]?.inks.count ?? 0) < Self.inkSamples, clear {
                    if pixels == nil { pixels = Pixels(app: app) }
                    if let ink = pixels?.firstLineInkHeight(in: frame) { found[key]?.inks.append(ink) }
                }
            }
            for child in node.children { visit(child) }
        }
        visit(root)
        sizes = found
        return positions
    }
}
