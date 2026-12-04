import XCTest

/// Diagnostic (temporary, PR 93): Apple's own audit (contrast and Dynamic Type) on the Grammar list and the rule page at rest, with the
/// soft scroll edge (as shipped) and with the bottom edge effect hidden, each audited 3 times in a row. Prints
/// `EDGEAUDIT <variant> <screen> run <n>: contrast [labels] dynamicType <count>` and asserts nothing: does Apple flag the lines
/// only with the soft edge, and do the Dynamic Type findings come and go?
final class GrammarEdgeAuditTests: XCTestCase {
    func testSoftEdge() throws { try audit("soft", []) }
    func testHiddenEdge() throws { try audit("hidden", ["-ui-testing-edge-hidden"]) }
    /// Variant C-float: no safeAreaBar; the primary button floats (Liquid Glass) in a plain inset.
    func testFloatEdge() throws { try audit("float", ["-ui-testing-edge-float"]) }

    /// The floating button must not hide the last line of the rule page, at the regular size and at an accessibility size
    /// (where the button follows the content, inline).
    func testFloatDoesNotCoverTheEnd() throws {
        for (name, extra) in [("regular", [String]()), ("AX", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityL"])] {
            let app = XCUIApplication()
            app.launchArguments = ["-ui-testing", "-ui-testing-grammar-states", "-ui-testing-grammar-recent", "-ui-testing-edge-float"]
                + extra + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
            app.launch()
            app.tabBars.buttons["Grammar"].tap()
            XCTAssertTrue(app.navigationBars["Grammar"].waitForExistence(timeout: 10))
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "His, her, its")).firstMatch
            for _ in 0..<12 where !row.isHittable { app.swipeUp() }
            row.tap()
            let skip = app.buttons["grammar-skip-pretest"]
            if skip.waitForExistence(timeout: 3) { skip.tap() }
            let button = app.buttons["grammar-primary"]
            XCTAssertTrue(button.waitForExistence(timeout: 10), name)
            for _ in 0..<6 { app.swipeUp() }
            Thread.sleep(forTimeInterval: 1)
            let texts = app.staticTexts.allElementsBoundByIndex.filter { $0.frame.height > 0 && $0.frame.minY < button.frame.maxY + 400 }
            let lastText = texts.map { $0.frame.maxY }.filter { $0 < app.tabBars.firstMatch.frame.minY }.max() ?? 0
            print("EDGEFLOAT \(name): button hittable \(button.isHittable) frame \(button.frame) last text maxY \(lastText) tab bar minY \(app.tabBars.firstMatch.frame.minY)")
            XCTAssertTrue(button.isHittable, name)
        }
    }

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
            if screen == "rule", let pixels = Pixels(app: app) {
                var ratios: [String] = []
                for label in ["La reina abrió su ventana.", "El perro movió la cola.", "Don't mix up", "Tom loves his sister."] {
                    let element = app.staticTexts[label].firstMatch
                    guard element.exists else { ratios.append("\(label)=absent"); continue }
                    let ratio = pixels.textContrast(in: element.frame, strict: false).map { String(format: "%.2f", $0) } ?? "nil"
                    ratios.append("\(label)=\(ratio):1 y\(Int(element.frame.minY))")
                }
                print("EDGEPIXELS \(variant) rule run \(number): \(ratios)")
            }
        }
    }
}
