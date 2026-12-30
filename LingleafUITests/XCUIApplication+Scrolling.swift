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
