import XCTest

/// Diagnostic (temporary): the audit's Dynamic Type check on the Grammar rule page alone, with one change of the validators'
/// commit put back at a time (`GrammarSuspects`, debug launch arguments), to find which one makes every label of the page
/// "partially unsupported". It prints `DTPROBE <name> <issues of two audits>` and asserts nothing.
final class GrammarDynamicTypeTests: XCTestCase {
    func testBaseline() throws { try measure("baseline", []) }
    func testPlainLangText() throws { try measure("plain-lang", ["-ui-testing-suspect-plain-lang"]) }
    func testSegmentedPickerAtEverySize() throws { try measure("segmented", ["-ui-testing-suspect-segmented"]) }
    func testBarStaysPinned() throws { try measure("pinned", ["-ui-testing-suspect-pinned"]) }
    func testAllThree() throws {
        try measure("all-three", ["-ui-testing-suspect-plain-lang", "-ui-testing-suspect-segmented", "-ui-testing-suspect-pinned"])
    }

    private func measure(_ name: String, _ arguments: [String]) throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-ui-testing-grammar-states"] + arguments
            + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.tabBars.buttons["Grammar"].tap()
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "His, her, its")).firstMatch
        XCTAssertTrue(row.waitForExistence(timeout: 10))
        for _ in 0..<8 where !row.isHittable { app.swipeUp() }
        row.tap()
        let skip = app.buttons["grammar-skip-pretest"]
        if skip.waitForExistence(timeout: 3) { skip.tap() }
        XCTAssertTrue(app.buttons["Try it"].waitForExistence(timeout: 10))
        var counts: [Int] = []
        var first: [String] = []
        for _ in 0..<2 {
            var labels: [String] = []
            try app.performAccessibilityAudit(for: .dynamicType) { issue in
                labels.append(issue.element?.label ?? "?")
                return true
            }
            counts.append(labels.count)
            if first.isEmpty { first = Array(labels.prefix(3)) }
        }
        print("DTPROBE \(name) issues \(counts) first \(first)")
    }
}
