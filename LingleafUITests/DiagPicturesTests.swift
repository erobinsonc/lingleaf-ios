import XCTest

/// Temporary: pictures printed in the log, as base64 in pieces.
final class DiagPicturesTests: XCTestCase {
    let app = XCUIApplication()

    private func open(_ arguments: [String], dark: Bool, large: Bool = false) {
        app.terminate()
        XCUIDevice.shared.appearance = dark ? .dark : .light
        app.launchArguments = ["-ui-testing"] + (dark ? ["-dark-mode"] : []) + arguments + ["-AppleLanguages", "(es)", "-AppleLocale", "es_CO"]
            + (large ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : [])
        app.launch()
        RunLoop.current.run(until: Date().addingTimeInterval(4))
    }

    private func picture(_ name: String) {
        let image = XCUIScreen.main.screenshot().image
        let size = CGSize(width: 402, height: 874)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let small = UIGraphicsImageRenderer(size: size, format: format).image { _ in image.draw(in: CGRect(origin: .zero, size: size)) }
        let text = Array((small.jpegData(compressionQuality: 0.8) ?? Data()).base64EncodedString())
        for (part, start) in stride(from: 0, to: text.count, by: 1000).enumerated() {
            print("DIAGPIC \(name) \(part) \(String(text[start..<min(start + 1000, text.count)]))")
        }
    }

    func testPictures() {
        continueAfterFailure = true
        open(["-ui-testing-locked-books"], dark: true)
        picture("locked-dark")
        open(["-ui-testing-locked-books"], dark: false)
        picture("locked-light")
        open(["-ui-testing-diag-ok"], dark: true)
        picture("ok-dark")
        open(["-ui-testing-removed-story"], dark: false, large: true)
        for swipe in 0..<4 {
            picture("library-ax5-\(swipe)")
            app.swipeUp(velocity: .slow)
            RunLoop.current.run(until: Date().addingTimeInterval(1))
        }
        open([], dark: true, large: true)
        app.swipeUp(velocity: .slow)
        let level = app.buttons["library-level"].firstMatch
        print("DIAG level \(level.label) | \(String(describing: level.value)) | \(level.frame)")
        app.tapAtRest(level)
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        picture("level-menu-dark-ax5")
        let easiest = app.buttons.matching(NSPredicate(format: "label BEGINSWITH 'A1' AND NOT (identifier == 'library-level')")).firstMatch
        print("DIAG A1 in the menu \(easiest.exists)")
        if easiest.exists { easiest.tap() }
        RunLoop.current.run(until: Date().addingTimeInterval(1.5))
        picture("level-chosen-dark-ax5")
        open(["-ui-testing-removed-story"], dark: false, large: true)
        let removed = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "Cuentos quitados")).firstMatch
        for _ in 0..<25 where !(removed.exists && removed.isHittable) { app.swipeUp() }
        removed.tap()
        RunLoop.current.run(until: Date().addingTimeInterval(2))
        picture("removed-ax5")
    }
}
