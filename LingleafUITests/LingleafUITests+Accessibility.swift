import XCTest

/// Apple's automated accessibility audit on every main screen, and what it needs. Kept apart from the
/// behaviour tests in `LingleafUITests.swift` (a class body may not grow past SwiftLint's limit).
extension LingleafUITests {
    /// Apple's automated accessibility audit (contrast, Dynamic Type, labels,
    /// hit areas…) on every main screen, empty and with a word being learned
    /// (marked word in the reader, a Words row, Review before and after the
    /// meaning). Collects every issue before failing, so one CI run shows the whole list.
    func testAccessibilityAudit() throws {
        var issues: [String] = []
        func audit(_ screen: String) throws { issues += try auditScreen(screen) }
        for tab in ["Library", "Discover", "Words", "Grammar", "Settings"] {
            app.tabBars.buttons[tab].tap()
            // The tab's own screen is there (its title), then still.
            _ = app.navigationBars[tab].waitForExistence(timeout: 10)
            try audit(tab)
        }
        app.tabBars.buttons["Grammar"].tap()
        // A Grammar rule page (its pretest first, then the rule with its button pinned to the bottom edge).
        button(startingWith: "His, her, its").tap()
        XCTAssertTrue(app.buttons["grammar-skip-pretest"].waitForExistence(timeout: 10))
        try audit("Grammar pretest")
        app.buttons["grammar-skip-pretest"].tap()
        XCTAssertTrue(app.buttons["Try it"].waitForExistence(timeout: 10))
        try audit("Grammar rule")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.tabBars.buttons["Library"].tap()
        button(startingWith: "The Red Boat").tap()
        XCTAssertTrue(app.links["beach"].firstMatch.waitForExistence(timeout: 10))
        try audit("Reader")
        app.links["beach"].firstMatch.tap()
        XCTAssertTrue(app.buttons["Save word"].waitForExistence(timeout: 10))
        // The card as learners first see it: half height, on iOS 26 a glass sheet over the book.
        try audit("Word card (half height)")
        // Then at full height, where text clipping is checked too.
        // A slow drag, not a swipe: the card's ScrollView takes a swipe as a scroll and bounces back. A drag that the
        // ScrollView took anyway leaves the card at half height (run 47603908809 and 77f8b0c3: phonetic at 488.64 both
        // times), so the drag is repeated, from the top edge of the card on the later tries, until the card really is at full
        // height: waited for as a condition (polled), never as a fixed time. A card that never gets there still fails below.
        let phonetic = app.staticTexts["/test/"]
        // The one place of the full-height limit (points from the top of the screen) and of the grip offset above the text.
        let fullHeightLimit: CGFloat = 300, gripOffset: CGFloat = 60
        func isAtFullHeight() -> Bool { phonetic.exists && phonetic.frame.minY < fullHeightLimit }
        let top = app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.02))
        for attempt in 1...3 where !isAtFullHeight() {
            let start = attempt == 1
                ? phonetic.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
                : app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: max(0.1, (phonetic.frame.minY - gripOffset) / app.windows.firstMatch.frame.height)))
            start.press(forDuration: 0.2, thenDragTo: top)
            let deadline = Date().addingTimeInterval(5)
            while Date() < deadline && !isAtFullHeight() {
                RunLoop.current.run(until: Date().addingTimeInterval(0.25))
            }
            print("WORDCARD drag attempt \(attempt): phonetic at \(phonetic.exists ? phonetic.frame.minY : -1)")
        }
        XCTAssertTrue(isAtFullHeight(), "The word card should be at full height before the audit")
        // Evidence for the audit result: the full-height card exactly as audited (exported with the tour).
        let fullHeight = XCTAttachment(screenshot: app.screenshot())
        fullHeight.name = "en-light-81-word-card-full-height"
        fullHeight.lifetime = .keepAlways
        add(fullHeight)
        try audit("Word card")

        // Populated states: save the word, then audit every screen that shows it.
        app.buttons["Save word"].tap()
        XCTAssertTrue(app.buttons["Save word"].waitForNonExistence(timeout: 10), "the card closes after Save word")
        XCTAssertTrue(app.buttons["Undo"].waitForExistence(timeout: 5))
        try audit("Reader with a learning word and the Undo message")
        app.navigationBars.buttons.element(boundBy: 0).tap()
        app.tabBars.buttons["Words"].tap()
        XCTAssertTrue(element(labelled: "beach").waitForExistence(timeout: 5))
        try audit("Words with a word")
        // New words are first due tomorrow: a word due now comes from the test launch argument.
        relaunch("-ui-testing", "-ui-testing-due")
        app.tabBars.buttons["Words"].tap()
        button(startingWith: "Review now").tap()
        XCTAssertTrue(app.buttons["Show meaning"].waitForExistence(timeout: 5))
        try audit("Review")
        app.buttons["Show meaning"].tap()
        XCTAssertTrue(app.staticTexts["ES: sea"].waitForExistence(timeout: 5))
        try audit("Review with the meaning")
        XCTAssertTrue(issues.isEmpty, "Accessibility issues:\n" + issues.joined(separator: "\n"))
    }

    /// Audits the screen now showing and returns every finding (empty when it is clean).
    func auditScreen(_ screen: String) throws -> [String] {
        var issues: [String] = []
        // The audit measures the pixels of one screenshot against the accessibility tree. A tab
        // switch cross-fades and a sheet slides, and on a loaded CI runner that takes much longer
        // than any fixed wait: audited mid-transition, black text on white failed contrast and
        // "inaccessible text" was found, run 41573071692 (it passed on the re-run of the same
        // tree). So wait until the screen itself has stopped changing, not for a fixed time.
        if !waitUntilSettled() {
            attachEvidence("audit-\(screen)-never-settled")
            // Auditing a screen that is still changing proves nothing: say so instead of going on.
            XCTFail("\(screen) never stopped changing within 30 s, so it was not audited")
        }
        // One audit that does not count, then the screen is waited for again: the audit itself leaves the glass tab bar and
        // the blur above it in another, stable state (measured in PR 99: every screen with a tab bar differed after its
        // first audit, 3% of the pixels, all in the bar's zone, then stayed equal for 8 captures). What is compared below is
        // the settled screen before an audit with the settled screen after it, exactly, glass included.
        _ = try? app.performAccessibilityAudit { _ in true }
        // The reader hides the tab bar; then nothing can sit under it.
        let tabBar = app.tabBars.firstMatch.exists ? app.tabBars.firstMatch.frame : .null
        // The Grammar rule page pins its button to the bottom edge: content scrolls under that bar as under the tab bar
        // and is judged the same way (its blur strip, the pixel rule). What the bar itself holds (its button, the limit
        // text) is found by label and still checked like the tab bar's own buttons.
        let pinned = app.otherElements["grammar-bottom-bar"]
        let pinnedFrame = pinned.exists ? pinned.frame : .null
        let pinnedOwn = Set(pinned.exists ? pinned.descendants(matching: .any).allElementsBoundByIndex.map(\.label) : [])
            .subtracting([""])
        // Both bars together (the pinned one sits directly above the tab bar).
        let bars = tabBar.union(pinnedFrame)
        let before = issues.count
        // A row half under the glass tab bar is measured against the bar's blur too, but
        // XCTest can't always resolve the element of a finding (in the same unchanged state it
        // does on some audits and not on others), and then the exemption below can't see where
        // it is. Such unresolved contrast findings are accepted only up to the number of elements
        // under the bar right now; any more still fail, with a screenshot. That allowance is not
        // raised by anything in the blur strip: resolved findings there are judged by the pixel rule.
        let underBar = Self.elementsUnder(bars, in: app)
        let strip = Glass.zone(above: bars)
        var unresolved: [String] = []
        // Dynamic Type findings wait for a second audit (`confirmedDynamicType`): the element's key and the line to report.
        var typeCandidates: [(key: String, line: String)] = []
        var lastPixels: Pixels?
        // The audit itself can time out (the first one after a cold simulator boot): that is
        // no result, so it runs again; the findings of an audit that completes always count.
        var measured = false
        var lastOutcome = ScreenStability.Outcome.bodyChanged
        for attempt in 1...3 {
            issues.removeSubrange(before...)
            unresolved = []
            typeCandidates = []
            // The screen as it is when the audit starts: if it differs when the audit ends, the audit measured a
            // screen that was changing (a loaded runner follows the audit's own text-size change late: run
            // 45055153258 flagged every label of the Words screen at once). That is no result, like a timeout.
            // No picture of the screen (nil) is no proof that it stayed the same: the attempt does not count.
            guard let shownBefore = settledScreen() else {
                attachEvidence("audit-\(screen)-never-settled")
                XCTFail("\(screen) never stopped changing within 30 s, so it was not audited")
                return issues
            }
            // A fresh screenshot for each audit: the pixels measured are the ones this audit saw.
            let pixels = bars.isNull ? nil : Pixels(app: app)
            lastPixels = pixels
            do {
                try app.performAccessibilityAudit { issue in
                    // Rows scrolled under the translucent tab bar are measured against
                    // the bar's blur; scrolled into view they read normally. The tab
                    // bar's own buttons are not exempt: their contrast is still checked.
                    if issue.auditType == .contrast, let flagged = issue.element, !Self.isTabBarButton(flagged, in: tabBar),
                       !pinnedOwn.contains(flagged.label) {
                        // Under the bar only what the blur covers is exempt; the part of the element above the
                        // strip is measured like any text (a grey line there is reported, wherever the row ends).
                        if flagged.frame.intersects(bars) {
                            if Glass.isExemptUnderBar(flagged.frame, strip: strip, pixels: pixels) { return true }
                        } else if Glass.isLegible(flagged.elementType, flagged.frame, strip: strip, pixels: pixels) {
                            // The blur above the bar: accepted only for a label whose own pixels measure at WCAG AA
                            // against its local background (a Library row measures 19:1).
                            return true
                        }
                    }
                    // The search field is UIKit's own (from `.searchable`); its clipping
                    // at large text sizes is iOS's to handle, not something the app can change.
                    if issue.auditType == .textClipped, issue.element?.elementType == .searchField { return true }
                    if Self.knownFalsePositive(issue, on: screen) { return true }
                    if issue.auditType == .contrast, issue.element == nil {
                        unresolved.append(
                            "[\(screen)] \(issue.compactDescription) — unresolved element — \(issue.detailedDescription)")
                        return true
                    }
                    if issue.auditType == .contrast, let flagged = issue.element {
                        let inside = flagged.frame.intersection(strip)
                        let ratio = pixels?.textContrast(in: flagged.frame, strict: false).map { String(format: "%.2f", $0) } ?? "nil"
                        print("AUDITCONTRAST [\(screen)] '\(flagged.label)' frame \(flagged.frame) strip \(strip) bars \(bars)"
                            + " overlap \(inside.isNull ? 0 : inside.height) pixels \(ratio) (not strict)")
                    }
                    if issue.auditType == .dynamicType, let flagged = issue.element {
                        typeCandidates.append((Self.typeKey(flagged.elementType, flagged.label), Self.describe(issue, on: screen)))
                        return true
                    }
                    issues.append(Self.describe(issue, on: screen))
                    return true
                }
                // Only the tab bar's glass gets the bounded wait (its re-render after an audit was measured in PR 99). The
                // Grammar pinned bar is an opaque capsule sized by Dynamic Type: a late follow there is a real failure, so it
                // is compared exactly with the body, at once.
                let glassTop = tabBar.isNull ? nil : Glass.zone(above: tabBar).minY
                lastOutcome = screenStayed(shownBefore, glassTop: glassTop, on: screen, attempt: attempt)
                if lastOutcome == .stayed {
                    measured = true
                    break
                }
            } catch let error as NSError where error.domain == "com.apple.xcode.xctest.accessibilityAudit"
                && error.code == -56 && attempt < 3 {
                RunLoop.current.run(until: Date().addingTimeInterval(2))
            }
        }
        // An unresolved finding cannot be tied to an element, so a row under the bar must not absorb it for
        // free: while one is open, every label clear of the bar and the strip is measured too (at its strongest
        // column, the most generous reading, so only text that is weak even then is reported) and any below 4.5.
        if !measured {
            attachEvidence("audit-\(screen)-screen-changed")
            if lastOutcome == .glassNeverReturned {
                XCTFail("\(screen): glass never returned to its pre-audit state (3 attempts), so it was not audited")
            } else {
                XCTFail("\(screen) kept changing while it was audited (3 attempts), so it was not audited")
            }
        }
        if measured, !typeCandidates.isEmpty {
            issues += confirmedDynamicType(typeCandidates, on: screen)
        }
        if !unresolved.isEmpty {
            issues += Self.weakLabels(above: strip, pixels: lastPixels, in: app, screen: screen)
        }
        if unresolved.count > underBar {
            issues.append("[\(screen)] \(unresolved.count) unresolved contrast findings, allowance \(underBar) (elements under the tab bar)")
            issues += unresolved
        }
        // Evidence for any finding: the screen as audited, kept with the test results, so a
        // finding without a resolvable element (a view that changed mid-audit) can be traced.
        if issues.count > before {
            let shot = XCTAttachment(screenshot: app.screenshot())
            // Named like the tour's shots, so CI exports and publishes it with them.
            let slug = screen.lowercased().split { !$0.isLetter }.joined(separator: "-")
            shot.name = "en-light-99-audit-\(slug)"
            shot.lifetime = .keepAlways
            add(shot)
        }
        return issues
    }

    /// One line per finding, the same in every audit of the same unchanged screen.
    private static func describe(_ issue: XCUIAccessibilityAuditIssue, on screen: String) -> String {
        let element = issue.element.map {
            "type \($0.elementType.rawValue) '\($0.label)' id '\($0.identifier)' frame \($0.frame)"
        } ?? "screen"
        return "[\(screen)] \(issue.compactDescription) — \(element) — \(issue.detailedDescription)"
    }

    /// The language row of Settings follows Dynamic Type: its label and its value ('Español') grow at the largest
    /// size. A measurement, so a row that stopped scaling fails here every time, not on some audits.
    func testSettingsLanguageRowScalesWithDynamicType() throws {
        func measure() throws -> (row: CGFloat, value: CGFloat, fits: Bool) {
            app.tabBars.buttons["Settings"].tap()
            _ = app.navigationBars["Settings"].waitForExistence(timeout: 10)
            let row = app.descendants(matching: .any).matching(identifier: "settings-language-picker").firstMatch
            let value = app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "Español")).firstMatch
            // Settings is three screens long (five at the largest size) and its rows are created as they scroll
            // in: scroll by a third of a screen at a time, so that no row can pass between two looks.
            let window = app.windows.firstMatch
            for _ in 0..<16 where !(row.exists && value.exists) {
                window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7))
                    .press(forDuration: 0.1, thenDragTo: window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)))
            }
            XCTAssertTrue(row.waitForExistence(timeout: 10) && value.waitForExistence(timeout: 10),
                          "the language row (settings-language-picker) and its value; on screen: "
                + app.descendants(matching: .any).allElementsBoundByIndex.map { "\($0.elementType.rawValue):\($0.label)" }
                    .filter { !$0.hasSuffix(":") }.prefix(80).joined(separator: " | "))
            // The value must not be cut off: it lies inside the window, side to side.
            let screen = window.frame
            let fits = value.frame.minX >= screen.minX && value.frame.maxX <= screen.maxX && row.frame.maxX <= screen.maxX
            return (row.frame.height, value.frame.height, fits)
        }
        let normal = try measure()
        relaunch("-ui-testing", "-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL")
        let large = try measure()
        XCTAssertGreaterThanOrEqual(large.row, normal.row * 2, "the row scales with Dynamic Type")
        XCTAssertGreaterThanOrEqual(large.value, normal.value * 2, "the row's value ('Español') scales with Dynamic Type")
        XCTAssertTrue(normal.fits, "the value fits the window at the normal size")
        XCTAssertTrue(large.fits, "the value fits the window at the largest size, not cut off")
    }

    /// The pixels of the screen without its status bar (the clock changes by itself), or nil.
    private func screenBody() -> ScreenBody? {
        guard let image = app.screenshot().image.cgImage else { return nil }
        return ScreenBody(image: image)
    }

    /// The screen once it has stopped changing: two complete captures in a row, 0.3 s apart, exactly equal (the wait is a
    /// condition, bounded at 30 s, never a fixed time). Nil when it never does.
    private func settledScreen() -> ScreenBody? {
        ScreenStability.settled(
            maxCaptures: 100, capture: { screenBody() }, pause: { RunLoop.current.run(until: Date().addingTimeInterval(0.3)) })
    }

    /// Whether the screen is still the one the audit started on: the body (above the glass zone) exactly equal the moment
    /// the audit ends, and the glass zone (the tab bar and the blur above it, `Glass.zone(above: tabBar)`; never the
    /// Grammar pinned bar) exactly equal again within about 3 s (up to 10 captures, 0.3 s apart: a condition, not a fixed
    /// wait). Any difference is reported (how much, and the box that holds it) and attached as a diff (changed pixels in
    /// red), so the cause is read, never guessed.
    private func screenStayed(_ before: ScreenBody, glassTop: CGFloat?, on screen: String, attempt: Int) -> ScreenStability.Outcome {
        let after = screenBody()
        let height = app.windows.firstMatch.frame.height
        let row = glassTop.map { before.row(ofScreenY: $0, windowHeight: height) } ?? before.height
        let outcome = ScreenStability.outcome(
            before: before, after: after, glassRow: row, maxCaptures: 10, capture: { screenBody() },
            pause: { RunLoop.current.run(until: Date().addingTimeInterval(0.3)) })
        guard outcome != .stayed else { return outcome }
        let last = screenBody() ?? after
        print("AUDITDIFF [\(screen)] attempt \(attempt): \(outcome)")
        if let after = last {
            let result = before.compare(with: after)
            let box = result.differing.map { "x \(Int($0.minX))-\(Int($0.maxX)) y \(Int($0.minY))-\(Int($0.maxY)) (px of the body)" }
                ?? "sizes differ"
            print("AUDITDIFF [\(screen)] attempt \(attempt): \(String(format: "%.5f", result.equalShare)) equal, in \(box), glass from row \(row)")
            if let diff = before.diff(against: after) {
                let slug = screen.lowercased().split { !$0.isLetter }.joined(separator: "-")
                let attachment = XCTAttachment(image: diff)
                attachment.name = "evidence-audit-\(slug)-diff-attempt-\(attempt)"
                attachment.lifetime = .keepAlways
                add(attachment)
            }
        }
        return outcome
    }

    /// Waits until the screen stops changing, for the first look at it (see `settledScreen`).
    @discardableResult
    func waitUntilSettled() -> Bool { settledScreen() != nil }

    /// XCTest's Dynamic Type audit changes the text size live, reads every text and restores the size before it returns, so
    /// the screen is the same before and after even when it followed the change late: on a loaded runner the audit then reads
    /// texts that have not grown yet (run 48186716547: every label of Words at once, the screen exactly equal before and
    /// after, so the screenshot guard could not see it; also runs 45055153258 and PR 100). A finding counts when a second,
    /// Dynamic-Type-only audit of the settled screen repeats it: a text that cannot scale is flagged every time (proved on
    /// `DynamicTypeFixture` by `testTheConfirmedAuditCatchesAFixedSizeText`). One it does not repeat is logged with
    /// evidence, and `testAuditedScreensScaleWithDynamicType` measures the same screens at the largest size on every run.
    private func confirmedDynamicType(_ candidates: [(key: String, line: String)], on screen: String) -> [String] {
        _ = waitUntilSettled()
        // No complete second audit is no proof: then every finding counts.
        guard let repeated = dynamicTypeFlagged() else { return candidates.map(\.line) }
        var confirmed: [String] = []
        for candidate in candidates {
            if repeated.contains(candidate.key) {
                confirmed.append(candidate.line)
            } else {
                print("AUDITDT [\(screen)] not repeated by a second Dynamic Type audit: \(candidate.line)")
            }
        }
        if confirmed.count < candidates.count { attachEvidence("audit-\(screen)-dynamic-type-not-repeated") }
        return confirmed
    }

    /// The elements a Dynamic-Type-only audit of the screen now flags, by `typeKey`. Nil when the audit did not complete or
    /// flagged something it could not tie to an element: then nothing may be dropped.
    func dynamicTypeFlagged() -> Set<String>? {
        var keys = Set<String>()
        var untied = false
        do {
            try app.performAccessibilityAudit(for: .dynamicType) { issue in
                if let element = issue.element {
                    keys.insert(Self.typeKey(element.elementType, element.label))
                } else {
                    untied = true
                }
                return true
            }
        } catch {
            return nil
        }
        return untied ? nil : keys
    }

    /// The same element in two audits: its type and its label.
    static func typeKey(_ type: XCUIElement.ElementType, _ label: String) -> String { "\(type.rawValue)|\(label)" }

    /// Audit findings checked by hand and found not to be real problems. Each
    /// one names the screen and the reason; anything else still fails the test.
    private static func knownFalsePositive(_ issue: XCUIAccessibilityAuditIssue, on screen: String) -> Bool {
        // The DEBUG-only element that exposes the last spoken text to UI tests
        // (1×1 pt, nearly transparent); users never see it and live builds don't have it.
        if [lastSpokenID, spokenLogID].contains(issue.element?.identifier ?? "") { return true }
        switch (screen, issue.auditType) {
        case ("Word card (half height)", .textClipped):
            // At half height the card's text continues in its ScrollView; iOS 26 draws the
            // medium sheet slightly scaled and reports all of it as clipped. The test drags
            // the card to full height and audits it again, where clipping still fails.
            return true
        case ("Settings", .contrast) where issue.element?.label.uppercased() == "VOICE":
            // The four section headers share one style and colour. Measured on the
            // screenshot tour all four are 7.58:1 (#4D4D4D on #F2F2F7), yet only
            // "Voice" is reported, run after run; the others pass. Only this header
            // is exempt, so a real regression in the shared style still fails.
            return true
        case ("Settings", .contrast):
            // On iOS 26 the audit reports contrast failures inside Form controls
            // without naming any element. Measured on the screenshot tour, every
            // text and icon there is ≥ 6:1 (headers 6.0, slider icons 6.7,
            // accent 6.2, stepper 18.1), above WCAG AA's 4.5:1. A failure that
            // names an element is still reported.
            return issue.element == nil
        case ("Settings", .dynamicType) where issue.element?.elementType == .staticText && issue.element?.label == "Español":
            // The value of the "Translate into" Picker in a Form is the system's own UILabel (SettingsView.swift sets no
            // font on it), and the audit reports it "partially unsupported" on some audits only, without the app
            // changing. Only this element is exempt; testSettingsLanguageRowScalesWithDynamicType measures that the
            // row's label and this value grow at least 2x at the largest text size, so a regression fails every time.
            return true
        case (_, .hitRegion):
            // Progress bars (reader, review) are read-only indicators, not touch
            // targets, so the minimum hit area does not apply (WCAG 2.5.8 covers targets).
            return issue.element?.elementType == .progressIndicator
        case ("Word card", .contrast) where issue.element?.label == Self.beachDefinitionLabel:
            // Measured on the screenshot taken right before this audit (en-light-81-word-card-full-height):
            // #4D4D4D on the card's opaque #F1F1F6 panel, 7.5:1. The same line in the same colours
            // passes at half height; only this line is exempt, so a real regression in the card still fails.
            return true
        case ("Word card", .elementDetection), ("Word card (half height)", .elementDetection):
            // The card is a sheet over the reader: the book's text shows behind
            // it, dimmed and correctly hidden from VoiceOver while the card is open.
            return issue.element == nil
        default:
            return false
        }
    }

    /// A tab bar button sits entirely inside the bar; rows scrolled under the bar only overlap it.
    /// Labelled elements of the screen (not the tab bar's own) that reach under the tab bar.
    private static func elementsUnder(_ tabBar: CGRect, in app: XCUIApplication) -> Int {
        guard !tabBar.isNull, let root = try? app.snapshot() else { return 0 }
        func count(_ node: XCUIElementSnapshot) -> Int {
            if node.elementType == .tabBar { return 0 }
            if node.children.isEmpty { return !node.label.isEmpty && node.frame.intersects(tabBar) ? 1 : 0 }
            return node.children.reduce(0) { $0 + count($1) }
        }
        return count(root)
    }

    /// The labels fully above `strip` (and on screen) whose text measures below 4.5:1, as issue lines.
    private static func weakLabels(above strip: CGRect, pixels: Pixels?, in app: XCUIApplication, screen: String) -> [String] {
        guard !strip.isNull, let pixels, let root = try? app.snapshot() else { return [] }
        let window = app.windows.firstMatch.frame
        var weak: [String] = []
        func visit(_ node: XCUIElementSnapshot) {
            guard node.children.isEmpty else { return node.children.forEach(visit) }
            let frame = node.frame
            guard !node.label.isEmpty, Glass.isTextLeaf(node.elementType, frame), frame.maxY <= strip.minY,
                  window.contains(frame),
                  let ratio = pixels.textContrast(in: frame, percentile: 1), ratio < Glass.minimumContrast else { return }
            let measured = String(format: "%.2f", ratio)
            weak.append("[\(screen)] label '\(node.label.prefix(40))' measures \(measured):1 while a finding is unresolved")
        }
        visit(root)
        return weak
    }

    private static func isTabBarButton(_ element: XCUIElement, in tabBar: CGRect) -> Bool {
        element.elementType == .button && tabBar.contains(element.frame)
    }
}
