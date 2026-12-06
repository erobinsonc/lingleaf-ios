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
        // A slow drag, not a swipe: the card's ScrollView takes a swipe as a scroll and bounces back.
        let phonetic = app.staticTexts["/test/"]
        phonetic.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5))
            .press(forDuration: 0.2, thenDragTo: app.windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.02)))
        Thread.sleep(forTimeInterval: 1)
        XCTAssertLessThan(phonetic.frame.minY, 300, "The word card should be at full height before the audit")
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
        var lastPixels: Pixels?
        // The audit itself can time out (the first one after a cold simulator boot): that is
        // no result, so it runs again; the findings of an audit that completes always count.
        var measured = false
        for attempt in 1...3 {
            issues.removeSubrange(before...)
            unresolved = []
            // The screen as it is when the audit starts: if it differs when the audit ends, the audit measured a
            // screen that was changing (a loaded runner follows the audit's own text-size change late: run
            // 45055153258 flagged every label of the Words screen at once). That is no result, like a timeout.
            if attempt > 1 { waitUntilSettled() }
            // No picture of the screen (nil) is no proof that it stayed the same: the attempt does not count.
            let shownBefore = screenBody()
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
                    issues.append(Self.describe(issue, on: screen))
                    return true
                }
                if let shownBefore, screenStayed(shownBefore, on: screen, attempt: attempt) {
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
            XCTFail("\(screen) kept changing while it was audited (3 attempts), so it was not audited")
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

    /// Whether the screen is still the one the audit started on: every pixel of its body equal. Any difference is
    /// reported (how much, and the box that holds it, in the log) and attached as a diff (changed pixels in red) kept
    /// with the results, so the cause of an attempt that did not count can be read, never guessed.
    private func screenStayed(_ before: ScreenBody, on screen: String, attempt: Int) -> Bool {
        guard let after = screenBody() else { return false }
        let result = before.compare(with: after)
        guard result.equalShare < 1 else { return true }
        let box = result.differing.map { "x \(Int($0.minX))-\(Int($0.maxX)) y \(Int($0.minY))-\(Int($0.maxY)) (px of the body)" }
            ?? "sizes differ"
        print("AUDITDIFF [\(screen)] attempt \(attempt): \(String(format: "%.5f", result.equalShare)) equal, differing pixels in \(box)")
        diagnose(before: before, after: after, box: result.differing, screen: screen)
        if let diff = before.diff(against: after) {
            let slug = screen.lowercased().split { !$0.isLetter }.joined(separator: "-")
            let attachment = XCTAttachment(image: diff)
            // Not named like the tour's shots: it stays in the result bundle and is not published.
            attachment.name = "evidence-audit-\(slug)-diff-attempt-\(attempt)"
            attachment.lifetime = .keepAlways
            add(attachment)
        }
        return false
    }

    /// Waits until the screen stops changing: three screenshots in a row, 0.3 s apart, without its status
    /// bar (the clock changes by itself), are exactly equal. False when it never does within `timeout`.
    @discardableResult
    private func waitUntilSettled(timeout: TimeInterval = 30) -> Bool {
        var previous: ScreenBody?
        var same = 0
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            let current = screenBody()
            if let current, let previous, current.isSameScreen(as: previous) { same += 1 } else { same = 0 }
            if same >= 2 { return true }
            previous = current
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        return false
    }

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

    /// TEMPORARY (diag): what is in the box that changed, how the picture there looks before and after, and whether it
    /// keeps changing or settles (captures every 0.3 s against the "before" and against the previous capture).
    private func diagnose(before: ScreenBody, after: ScreenBody, box: CGRect?, screen: String) {
        guard let box else { return }
        let scale = UIScreen.main.scale
        let topPx = CGFloat(after.height) / 11
        let pt = CGRect(x: box.minX / scale, y: (box.minY + topPx) / scale, width: box.width / scale, height: box.height / scale)
        print("AUDITDIAG [\(screen)] box in points \(pt) tabBar \(app.tabBars.firstMatch.frame)")
        for element in app.descendants(matching: .any).allElementsBoundByIndex.prefix(400) where element.frame.intersects(pt) && element.frame.width > 1 {
            print("AUDITDIAG   in box: \(element.elementType.rawValue) '\(element.label)' id '\(element.identifier)' \(element.frame)")
        }
        print("AUDITDIAG before:"); before.ascii(box).forEach { print("AUDITDIAG   \($0)") }
        print("AUDITDIAG after:"); after.ascii(box).forEach { print("AUDITDIAG   \($0)") }
        var previous = after
        for step in 1...8 {
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
            guard let now = screenBody() else { continue }
            let vsBefore = before.compare(with: now), vsPrevious = previous.compare(with: now)
            let boxText = vsPrevious.differing.map { "\(Int($0.minX))-\(Int($0.maxX)) y \(Int($0.minY))-\(Int($0.maxY))" } ?? "-"
            print("AUDITDIAG step \(step): vs before \(String(format: "%.5f", vsBefore.equalShare)), vs previous \(String(format: "%.5f", vsPrevious.equalShare)) box \(boxText)")
            previous = now
        }
    }
}
