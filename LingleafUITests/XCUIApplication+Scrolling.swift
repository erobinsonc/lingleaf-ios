import XCTest

extension XCUIApplication {
    /// Scrolls this screen until `element` can be tapped. A list builds its rows as they come near, so the row is looked for with
    /// swipes, down the page and then back up. Once it exists it is brought to the middle by drags without momentum: a full swipe
    /// at a row that rests under a bar throws it past the screen, and how far depends on how busy the machine is.
    @discardableResult
    func scroll(to element: XCUIElement, swipes: Int = 12) -> XCUIElement {
        var swiped = 0
        var drags = 0
        while drags < 12 {
            if element.exists {
                if element.isHittable { return element }
                bringToTheMiddle(element)
                drags += 1
            } else if swiped < swipes * 2 {
                if swiped < swipes { swipeUp() } else { swipeDown() }
                swiped += 1
            } else {
                return element
            }
        }
        return element
    }

    /// Taps an element that may be below the fold, once, with the screen at rest. `tap()` alone scrolls to the element and touches
    /// at once: a touch on a screen that still moves only stops it, and the button never hears of it (run 52790075169).
    func tapAtRest(_ element: XCUIElement) {
        scroll(to: element)
        var before = element.frame
        for _ in 0..<20 {
            Thread.sleep(forTimeInterval: 0.2)
            let now = element.frame
            if now == before { break }
            before = now
        }
        element.tap()
    }

    /// The simulator can put a running app in the background (seen as a tab button without a place on screen and the audit's
    /// "Invalid target app", run 52673519524, 1 round in 19). Then, and only then, brings it back. An app that crashed is not
    /// started again: the test goes on and fails.
    func returnToFront(before step: String) {
        guard state == .runningBackground || state == .runningBackgroundSuspended else { return }
        logWhatIsInFront("in the background before \(step)")
        activate()
        _ = wait(for: .runningForeground, timeout: 10)
    }

    /// For the log of a step that did not happen: the app's state, its elements and those of the system's own screens.
    func logWhatIsInFront(_ reason: String) {
        print("INFRONT \(reason): app state \(state.rawValue)\nINFRONT app\n\(debugDescription)")
        #if targetEnvironment(simulator) // Not on a person's iPhone: its notifications and apps would be in the log.
        let system = XCUIApplication(bundleIdentifier: "com.apple.springboard")
        print("INFRONT system state \(system.state.rawValue)\n\(system.debugDescription)")
        #endif
    }

    private func bringToTheMiddle(_ element: XCUIElement) {
        let window = windows.firstMatch.frame
        let away = element.frame.midY - window.midY
        // At most a third of the screen at a time, from well inside it; at least enough to count as a scroll.
        let limit = window.height / 3
        let step = max(-limit, min(limit, abs(away) < 40 ? (away < 0 ? -40 : 40) : away))
        func at(_ y: CGFloat) -> XCUICoordinate {
            windows.firstMatch.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: y / window.height))
        }
        at(window.height / 2 + step / 2).press(
            forDuration: 0.1, thenDragTo: at(window.height / 2 - step / 2), withVelocity: .slow, thenHoldForDuration: 0.3
        )
    }
}
