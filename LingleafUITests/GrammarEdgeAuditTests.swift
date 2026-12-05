import XCTest

/// Diagnostic (temporary, PR 93): Apple's own audit (contrast and Dynamic Type) on the Grammar list and the rule page at rest, with the
/// soft scroll edge (as shipped) and with the bottom edge effect hidden, each audited 3 times in a row. Prints
/// `EDGEAUDIT <variant> <screen> run <n>: contrast [labels] dynamicType <count>` and asserts nothing: does Apple flag the lines
/// only with the soft edge, and do the Dynamic Type findings come and go?
final class GrammarEdgeAuditTests: XCTestCase {
    /// Variant C-float: no safeAreaBar; the primary button floats (Liquid Glass) in a plain inset.
    func testBtnBase() throws { try audit("btn-base", []) }
    func testBtnPinned() throws { try audit("btn-pinned", ["-ui-testing-btn-pinned"]) }
    func testBtnClip() throws { try audit("btn-clip", ["-ui-testing-btn-clip"]) }
    func testBtnOverlay() throws { try audit("btn-overlay", ["-ui-testing-btn-overlay"]) }
    func testBtnNoTabBar() throws { try audit("btn-notabbar", ["-ui-testing-btn-notabbar"]) }
    func testBtnBarHidden() throws { try audit("btn-barhidden", ["-ui-testing-btn-barhidden"]) }
    func testBtnInline() throws { try audit("btn-inline", ["-ui-testing-btn-inline"]) }

    /// Cross-process rate of the element detection finding: a fresh launch each time, one audit of the rule page.
    func testRateOv40() throws { try rate("ov40", ["-ui-testing-btn-ov40"]) }
    func testRateOv48() throws { try rate("ov48", ["-ui-testing-btn-ov48"]) }
    func testRateOv56() throws { try rate("ov56", ["-ui-testing-btn-ov56"]) }
    func testRateOv64() throws { try rate("ov64", ["-ui-testing-btn-ov64"]) }

    private func rate(_ variant: String, _ arguments: [String]) throws {
        continueAfterFailure = false
        for launch in 1...8 {
            let app = XCUIApplication()
            app.launchArguments = ["-ui-testing", "-ui-testing-grammar-states", "-ui-testing-grammar-recent"] + arguments
                + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
            app.launch()
            app.tabBars.buttons["Grammar"].tap()
            XCTAssertTrue(app.navigationBars["Grammar"].waitForExistence(timeout: 10))
            let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "His, her, its")).firstMatch
            for _ in 0..<8 where !row.isHittable { app.swipeUp() }
            row.tap()
            let skip = app.buttons["grammar-skip-pretest"]
            if skip.waitForExistence(timeout: 3) { skip.tap() }
            XCTAssertTrue(app.buttons["Try it"].waitForExistence(timeout: 10))
            Thread.sleep(forTimeInterval: 2)
            var found = 0
            try app.performAccessibilityAudit(for: .elementDetection) { _ in found += 1; return true }
            print("EDGERATE \(variant) launch \(launch): \(found)")
            if launch == 1 {
                for _ in 0..<12 { app.swipeUp() }
                Thread.sleep(forTimeInterval: 1)
                print("EDGECLEAR \(variant): \(restDistance(app).map { String(format: "%.1f", $0) } ?? "nil")")
            }
            app.terminate()
        }
    }

    /// Same measure as GrammarBottomClearanceTests: points from the lowest ink above the bars to the top of the bars.
    private func restDistance(_ app: XCUIApplication) -> CGFloat? {
        let tabBar = app.tabBars.firstMatch
        let pinned = app.otherElements["grammar-bottom-bar"]
        var barTop = tabBar.exists ? tabBar.frame.minY : .infinity
        if pinned.exists { barTop = min(barTop, pinned.frame.minY) }
        guard barTop.isFinite, let pixels = Pixels(app: app) else { return nil }
        let scale = pixels.scale
        let bottom = min(pixels.height, Int(((barTop - pixels.origin.y) * scale).rounded(.down)))
        let x0 = max(0, Int(((16 - pixels.origin.x) * scale).rounded()))
        let x1 = min(pixels.width, Int(((app.windows.firstMatch.frame.width * 0.8 - pixels.origin.x) * scale).rounded()))
        guard x1 > x0 else { return nil }
        var y = bottom - 1
        while y > bottom - Int(80 * scale) {
            let row = (x0..<x1).map { pixels.luminance($0, y) }
            if Pixels.ratio(row.min() ?? 1, row.sorted()[row.count / 2]) >= 1.12 { return CGFloat(bottom - 1 - y) / scale }
            y -= 1
        }
        return 80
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
            var inaccessible = 0
            try app.performAccessibilityAudit(for: .elementDetection) { _ in inaccessible += 1; return true }
            print("EDGEINACCESSIBLE \(variant) \(screen) run \(number): \(inaccessible)")
            print("EDGEAUDIT \(variant) \(screen) run \(number): contrast \(contrast) dynamicType \(dynamicType)")
            if screen == "rule", let pixels = Pixels(app: app) {
                var ratios: [String] = []
                for label in ["La reina abrió su ventana.", "El perro movió la cola.", "Don't mix up", "Tom loves his sister."] {
                    let element = app.staticTexts[label].firstMatch
                    guard element.exists else { ratios.append("\(label)=absent"); continue }
                    let ratio = pixels.textContrast(in: element.frame, strict: false).map { String(format: "%.2f", $0) } ?? "nil"
                    ratios.append("\(label)=\(ratio):1 y\(Int(element.frame.minY))")
                }
                let btn = app.buttons["grammar-primary"]
                if btn.exists, let r = pixels.textContrast(in: btn.frame, strict: false) {
                    ratios.append("Try it button=\(String(format: "%.2f", r)):1 \(btn.frame)")
                }
                print("EDGEPIXELS \(variant) rule run \(number): \(ratios)")
            }
        }
    }
}
