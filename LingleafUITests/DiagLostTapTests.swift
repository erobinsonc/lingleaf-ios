// Temporary diagnosis, never merged: how often is the first tap on a word lost after an accessibility audit?
import XCTest

final class DiagLostTapTests: XCTestCase {
    private let app = XCUIApplication()

    func testControl() { run("control", rounds: 30) {} }
    func testDynamicType() {
        run("dynamicType", rounds: 30) { for _ in 0..<2 { try? self.app.performAccessibilityAudit(for: .dynamicType) { _ in true } } }
    }
    func testWholeAudit() {
        run("whole", rounds: 25) { for _ in 0..<3 { try? self.app.performAccessibilityAudit { _ in true } } }
    }

    private func run(_ name: String, rounds: Int, before: () -> Void) {
        continueAfterFailure = true
        var lost = 0
        for round in 1...rounds {
            app.launchArguments = ["-ui-testing"]
            app.launch()
            app.tabBars.buttons["Library"].tap()
            let story = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "The Red Boat")).firstMatch
            _ = story.waitForExistence(timeout: 10)
            app.tapAtRest(story)
            let beach = app.links["beach"].firstMatch
            guard beach.waitForExistence(timeout: 10) else { print("DIAG \(name) \(round) no reader"); continue }
            before()
            let frame = beach.frame
            print("DIAG \(name) \(round) tap at \(Date.now.timeIntervalSince1970) frame \(frame)")
            app.tapAtRest(beach)
            if app.buttons["Save word"].waitForExistence(timeout: 6) { print("DIAG \(name) \(round) opened"); continue }
            lost += 1
            print("DIAG \(name) \(round) LOST, second tap at \(Date.now.timeIntervalSince1970) frame \(beach.frame)")
            app.tapAtRest(beach)
            print("DIAG \(name) \(round) second tap opened: \(app.buttons["Save word"].waitForExistence(timeout: 6))")
        }
        print("DIAG \(name) TOTAL lost \(lost) of \(rounds)")
    }
}
