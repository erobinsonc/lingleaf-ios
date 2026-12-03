import XCTest

/// Diagnostic (temporary, PR 93): Apple's own audit (contrast and Dynamic Type) on the Grammar list and the rule page at rest, with the
/// soft scroll edge (as shipped) and with the bottom edge effect hidden, each audited 3 times in a row. Prints
/// `EDGEAUDIT <variant> <screen> run <n>: contrast [labels] dynamicType <count>` and asserts nothing: does Apple flag the lines
/// only with the soft edge, and do the Dynamic Type findings come and go?
final class GrammarEdgeAuditTests: XCTestCase {
    func testSoftEdge() throws { try audit("soft", []) }
    func testHiddenEdge() throws { try audit("hidden", ["-ui-testing-edge-hidden"]) }

    private func audit(_ variant: String, _ arguments: [String]) throws {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-ui-testing-grammar-states", "-ui-testing-grammar-recent"] + arguments
            + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.tabBars.buttons["Grammar"].tap()
        XCTAssertTrue(app.navigationBars["Grammar"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 2)
        try run(app, variant, "list")
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "His, her, its")).firstMatch
        for _ in 0..<8 where !row.isHittable { app.swipeUp() }
        row.tap()
        let skip = app.buttons["grammar-skip-pretest"]
        if skip.waitForExistence(timeout: 3) { skip.tap() }
        XCTAssertTrue(app.buttons["Try it"].waitForExistence(timeout: 10))
        Thread.sleep(forTimeInterval: 2)
        try run(app, variant, "rule")
    }

    private func run(_ app: XCUIApplication, _ variant: String, _ screen: String) throws {
        for number in 1...3 {
            var contrast: [String] = []
            var dynamicType = 0
            try app.performAccessibilityAudit(for: [.contrast, .dynamicType]) { issue in
                if issue.auditType == .contrast {
                    contrast.append("\(issue.element?.label ?? "?") \(issue.element?.frame ?? .zero)")
                } else {
                    dynamicType += 1
                }
                return true
            }
            print("EDGEAUDIT \(variant) \(screen) run \(number): contrast \(contrast) dynamicType \(dynamicType)")
        }
    }
}
