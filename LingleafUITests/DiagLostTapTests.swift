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

    /// One launch for every round, as in the failing test: the app had been audited for twelve minutes.
    func testSameLaunch() {
        continueAfterFailure = true
        var lost = 0
        app.launchArguments = ["-ui-testing"]
        app.launch()
        for round in 1...60 {
            app.tabBars.buttons["Library"].tap()
            let story = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "The Red Boat")).firstMatch
            _ = story.waitForExistence(timeout: 10)
            app.tapAtRest(story)
            let beach = app.links["beach"].firstMatch
            guard beach.waitForExistence(timeout: 10) else { print("DIAG same \(round) no reader"); continue }
            for _ in 0..<2 { try? app.performAccessibilityAudit { _ in true } }
            print("DIAG same \(round) tap at \(Date.now.timeIntervalSince1970) frame \(beach.frame)")
            app.tapAtRest(beach)
            if !app.buttons["Save word"].waitForExistence(timeout: 6) {
                lost += 1
                print("DIAG same \(round) LOST, second tap at \(Date.now.timeIntervalSince1970) frame \(beach.frame)")
                app.tapAtRest(beach)
                print("DIAG same \(round) second tap opened: \(app.buttons["Save word"].waitForExistence(timeout: 6))")
            }
            let window = app.windows.firstMatch
            window.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap()
            _ = app.buttons["Save word"].waitForNonExistence(timeout: 5)
            app.navigationBars.buttons.element(boundBy: 0).tap()
        }
        print("DIAG same TOTAL lost \(lost) of 60")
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
