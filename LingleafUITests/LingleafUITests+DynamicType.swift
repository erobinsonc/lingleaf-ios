import XCTest

/// Dynamic Type measured, not sampled. XCTest's live Dynamic Type audit can read a screen before it has followed the size
/// change (see `confirmedDynamicType`); these tests open the audited screens at the default size and again at the largest
/// accessibility size and measure every text on them, so a text that stops scaling fails here every time, on any runner.
extension LingleafUITests {
    /// The texts of one screen: the height of each, by label (the first text with that label).
    struct TextSizes {
        var heights: [String: CGFloat] = [:]
    }

    /// The smallest growth a text must show from the default size to AccessibilityXXXL. Body text grows about 3×; a text
    /// with a fixed size or a size capped at the default grows 1×.
    static let minimumGrowth: CGFloat = 1.5

    /// Every audited screen with a word in Words follows Dynamic Type: each text on it is at least `minimumGrowth` times
    /// taller at the largest size than at the default size.
    func testAuditedScreensScaleWithDynamicType() throws {
        let normal = measureAuditedScreens(largest: false)
        let large = measureAuditedScreens(largest: true)
        var problems: [String] = []
        for screen in normal.keys.sorted() {
            problems += Self.notScaling(normal: normal[screen] ?? TextSizes(), large: large[screen] ?? TextSizes(), on: screen)
        }
        XCTAssertTrue(problems.isEmpty, "Texts that don't follow Dynamic Type:\n" + problems.joined(separator: "\n"))
    }

    /// The measurement fails on a text that can't scale and passes on one that can (`DynamicTypeFixture`).
    func testTheTypeMeasurementCatchesTextThatDoesNotScale() {
        func measureFixture(largest: Bool) -> TextSizes {
            launchForType(["-ui-testing", "-ui-testing-type-fixture"], largest: largest)
            XCTAssertTrue(app.staticTexts["Scales probe"].waitForExistence(timeout: 10))
            return measureTexts()
        }
        let problems = Self.notScaling(normal: measureFixture(largest: false), large: measureFixture(largest: true), on: "Fixture")
        XCTAssertFalse(problems.contains { $0.contains("'Scales probe'") }, "a text style scales: \(problems)")
        XCTAssertTrue(problems.contains { $0.contains("'Fixed size probe'") }, "a fixed size is caught: \(problems)")
        XCTAssertTrue(problems.contains { $0.contains("'Capped size probe'") }, "a size capped at Large is caught: \(problems)")
    }

    /// The audit with its second, Dynamic-Type-only pass still reports a text that can't scale, and not one that can.
    func testTheConfirmedAuditCatchesAFixedSizeText() throws {
        launchForType(["-ui-testing", "-ui-testing-type-fixture"], largest: false)
        XCTAssertTrue(app.staticTexts["Scales probe"].waitForExistence(timeout: 10))
        let issues = try auditScreen("Dynamic Type fixture")
        XCTAssertTrue(issues.contains { $0.contains("'Fixed size probe'") }, "the fixed size is reported: \(issues)")
        XCTAssertFalse(issues.contains { $0.contains("'Scales probe'") }, "the text style is not: \(issues)")
    }

    /// The rule itself, on known numbers: a text that grows enough passes, one that doesn't is named, and a screen with no
    /// text measured at both sizes is never a pass.
    func testTheGrowthRule() {
        let normal = TextSizes(heights: ["Grows": 20, "Fixed": 20, "Only here": 20])
        let large = TextSizes(heights: ["Grows": 53, "Fixed": 20])
        let problems = Self.notScaling(normal: normal, large: large, on: "Rule")
        XCTAssertEqual(problems.count, 1, "\(problems)")
        XCTAssertTrue(problems[0].contains("'Fixed'"))
        XCTAssertFalse(Self.notScaling(normal: TextSizes(), large: TextSizes(), on: "Empty").isEmpty, "nothing measured fails")
    }

    /// The texts shown at both sizes that grew less than `minimumGrowth`, one line each, or one line when none was measured.
    static func notScaling(normal: TextSizes, large: TextSizes, on screen: String) -> [String] {
        let common = Set(normal.heights.keys).intersection(large.heights.keys)
        guard !common.isEmpty else { return ["[\(screen)] no text was measured at both sizes"] }
        return common.sorted().compactMap { label in
            guard let small = normal.heights[label], let big = large.heights[label], big < small * minimumGrowth else { return nil }
            return "[\(screen)] '\(label)' does not scale: \(small) pt at the default size, \(big) pt at the largest"
        }
    }

    /// Opens every screen the audit covers, with a word due in Words, and measures its texts.
    private func measureAuditedScreens(largest: Bool) -> [String: TextSizes] {
        launchForType(["-ui-testing", "-ui-testing-due"], largest: largest)
        var screens: [String: TextSizes] = [:]
        for tab in ["Library", "Discover", "Words", "Grammar", "Settings"] {
            app.tabBars.buttons[tab].tap()
            _ = app.navigationBars[tab].waitForExistence(timeout: 10)
            screens[tab] = measureTexts()
        }
        app.tabBars.buttons["Library"].tap()
        button(startingWith: "The Red Boat").tap()
        XCTAssertTrue(app.links["beach"].firstMatch.waitForExistence(timeout: 10))
        screens["Reader"] = measureTexts()
        return screens
    }

    /// The texts on the settled screen, outside the tab and navigation bars (system chrome) and the UI-test probes.
    private func measureTexts() -> TextSizes {
        _ = waitUntilSettled()
        let window = app.windows.firstMatch.frame
        let bars = app.tabBars.allElementsBoundByIndex.map(\.frame) + app.navigationBars.allElementsBoundByIndex.map(\.frame)
        var sizes = TextSizes()
        // Words in the reader are links; elsewhere texts are static texts.
        for text in app.staticTexts.allElementsBoundByIndex + app.links.allElementsBoundByIndex {
            let frame = text.frame, label = text.label
            guard !label.isEmpty, frame.height > 0, frame.intersects(window), !bars.contains(where: { $0.intersects(frame) }),
                  ![Self.lastSpokenID, Self.spokenLogID].contains(text.identifier) else { continue }
            if sizes.heights[label] == nil { sizes.heights[label] = frame.height }
        }
        return sizes
    }

    /// Launches the app afresh with `arguments`, at the largest accessibility text size when `largest`.
    private func launchForType(_ arguments: [String], largest: Bool) {
        app.terminate()
        let size = largest ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : []
        app.launchArguments = arguments + size + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
    }
}
