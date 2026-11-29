import XCTest

/// A measurement, not a check: what makes grey text on the Grammar screens fail the audit near the bottom bars, the
/// blur or the fade of the soft scroll edge, and how far from the bar that reaches. For each variant of the
/// secondary text (see `GrammarEdgeProbe`) it moves the list and a rule page so that a line of text rests at about 28,
/// 20, 10 and 2 pt above the bar, and records each line's contrast: the darkest pixel against its local background
/// ("ink"), and the audit's own reading (`Pixels.textContrast`). The result is one picture per variant, the two
/// screens as they were and the numbers, attached as `en-light-9N-edge-…` (published with the tour's shots).
/// It fails only when a screen is missing; it asserts no contrast, it changes no rule of the audit.
final class GrammarEdgeProbeTests: XCTestCase {
    private var app: XCUIApplication!

    func testGreyRegularAsItIsToday() throws { try probe("grey", number: 90, arguments: []) }
    func testGreyMedium() throws { try probe("medium", number: 91, arguments: ["-ui-testing-edge-medium"]) }
    func testPrimaryRegular() throws { try probe("primary", number: 92, arguments: ["-ui-testing-edge-primary"]) }
    func testGreyRegularWithTheBottomEdgeEffectHidden() throws { try probe("hidden", number: 93, arguments: ["-ui-testing-edge-hidden"]) }

    // MARK: A text line found on a screenshot

    private struct Line {
        /// Points from the bottom of the line's ink to the top of the bar.
        let distance: CGFloat
        let height: CGFloat
        let background: Double
        let darkest: Double
        /// The audit's reading of the line (`Pixels.textContrast`), nil when it has none.
        let audit: Double?
        var ink: Double { Pixels.ratio(darkest, background) }

        var text: String {
            String(format: "d%5.1f h%4.1f bg%.2f dk%.2f ink%5.2f au%@", distance, height, background, darkest, ink,
                   audit.map { String(format: "%5.2f", $0) } ?? "  nil")
        }
    }

    private struct Shot {
        let pixels: Pixels
        let barTop: CGFloat
        let image: UIImage
    }

    private func relativeLuminanceToGrey(_ value: Double) -> Int {
        Int((255 * (value <= 0.0031308 ? 12.92 * value : 1.055 * pow(value, 1 / 2.4) - 0.055)).rounded())
    }

    // MARK: Launching and moving

    private func launch(_ arguments: [String]) {
        continueAfterFailure = false
        app = XCUIApplication()
        app.launchArguments = ["-ui-testing", "-ui-testing-grammar-states", "-ui-testing-grammar-recent"] + arguments
            + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        app.tabBars.buttons["Grammar"].tap()
        XCTAssertTrue(app.navigationBars["Grammar"].waitForExistence(timeout: 10))
    }

    private func openRule() {
        let row = app.buttons.matching(NSPredicate(format: "label BEGINSWITH %@", "His, her, its")).firstMatch
        _ = row.waitForExistence(timeout: 5)
        for _ in 0..<8 where !row.exists || !row.isHittable { app.swipeUp() }
        row.tap()
        let skip = app.buttons["grammar-skip-pretest"]
        if skip.waitForExistence(timeout: 3) { skip.tap() }
        XCTAssertTrue(app.buttons["Try it"].waitForExistence(timeout: 10))
    }

    /// Finger down moves the content down (a positive `delta`: lines come closer to the bottom bar).
    private func drag(by delta: CGFloat) {
        let window = app.windows.firstMatch
        let height = window.frame.height
        let startY = height * 0.5 - delta / 2
        let from = window.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: startY / height))
        from.press(forDuration: 0.1, thenDragTo: from.withOffset(CGVector(dx: 0, dy: delta)))
        Thread.sleep(forTimeInterval: 1)
    }

    // MARK: Reading a screenshot

    private func capture() -> Shot? {
        let tabBar = app.tabBars.firstMatch
        let pinned = app.otherElements["grammar-bottom-bar"]
        var barTop = tabBar.exists ? tabBar.frame.minY : .infinity
        if pinned.exists { barTop = min(barTop, pinned.frame.minY) }
        guard barTop.isFinite, let pixels = Pixels(app: app) else { return nil }
        return Shot(pixels: pixels, barTop: barTop, image: app.screenshot().image)
    }

    private func median(_ values: [Double]) -> Double { values.sorted()[values.count / 2] }

    /// The lines of text in the `reach` points above the bar, in the columns `x`, nearest first. A line is a run of rows
    /// (at least 3 pt tall: a hairline is not text) whose darkest pixel differs from the row's median by the audit's ink ratio.
    private func lines(_ shot: Shot, reach: CGFloat, x: ClosedRange<CGFloat>) -> [Line] {
        let pixels = shot.pixels
        let scale = pixels.scale
        let bottom = min(pixels.height, Int(((shot.barTop - pixels.origin.y) * scale).rounded(.down)))
        let top = max(0, bottom - Int(reach * scale))
        let x0 = max(0, Int(((x.lowerBound - pixels.origin.x) * scale).rounded()))
        let x1 = min(pixels.width, Int(((x.upperBound - pixels.origin.x) * scale).rounded()))
        guard x1 > x0 else { return [] }
        var found: [Line] = []
        var start: Int?
        var medians: [Double] = [], darkest = 1.0
        for y in top...bottom {
            var inkRow = false
            if y < bottom {
                let row = (x0..<x1).map { pixels.luminance($0, y) }
                let bg = median(row), low = row.min() ?? bg
                inkRow = Pixels.ratio(low, bg) >= 1.12
                if inkRow { medians.append(bg); darkest = min(darkest, low) }
            }
            if inkRow, start == nil { start = y }
            if !inkRow, let first = start {
                start = nil
                defer { medians = []; darkest = 1 }
                guard y - first >= Int(3 * scale) else { continue }
                let frameTop = shot.barTop - CGFloat(bottom - first) / scale - 2
                let frame = CGRect(x: x.lowerBound, y: frameTop, width: x.upperBound - x.lowerBound,
                                   height: CGFloat(y - first) / scale + 4)
                let clipped = frame.intersection(CGRect(x: 0, y: 0, width: 10_000, height: shot.barTop))
                found.append(Line(distance: CGFloat(bottom - y) / scale, height: CGFloat(y - first) / scale, background: median(medians),
                                  darkest: darkest, audit: pixels.textContrast(in: clipped, strict: false)))
            }
        }
        return found.sorted { $0.distance < $1.distance }
    }

    /// The background at a distance above the bar: the page margin (no text ever there) and the middle of the screen.
    private func background(_ shot: Shot, at distance: CGFloat, middle: ClosedRange<CGFloat>) -> String {
        let pixels = shot.pixels
        let y = min(pixels.height - 1, Int(((shot.barTop - distance - pixels.origin.y) * pixels.scale).rounded()))
        func band(_ range: ClosedRange<CGFloat>) -> Double {
            let a = Int((range.lowerBound * pixels.scale).rounded()), b = Int((range.upperBound * pixels.scale).rounded())
            return median((a..<b).map { pixels.luminance($0, y) })
        }
        let margin = band(2...12), center = band(middle)
        return String(format: "bg at %2.0f pt: margin %.3f (%3d)  middle %.3f (%3d)", distance, margin, relativeLuminanceToGrey(margin),
                      center, relativeLuminanceToGrey(center))
    }

    // MARK: One screen

    /// Rests a line of text at about each target distance from the bar (a line above the target is brought down to it; a
    /// finger movement is never exact, so every screenshot taken on the way counts too) and reports every different
    /// line found within 36 pt of the bar, nearest first, over all the screenshots.
    private func sweep(_ title: String, columns: ClosedRange<CGFloat>) -> (report: [String], last: UIImage?) {
        var report = ["\(title)"]
        var last: UIImage?
        var seen: [String: Line] = [:]
        func note(_ shot: Shot) {
            for line in lines(shot, reach: 36, x: columns) { seen[String(format: "%.1f %.2f", line.distance, line.darkest)] = line }
        }
        if let shot = capture() {
            for distance in [2, 10, 20, 28] as [CGFloat] { report.append(background(shot, at: distance, middle: columns)) }
            note(shot)
            last = shot.image
        }
        for target in [36, 28, 20, 10, 2] as [CGFloat] {
            for _ in 0..<7 {
                guard let shot = capture() else { break }
                last = shot.image
                note(shot)
                let found = lines(shot, reach: 200, x: columns)
                let above = found.filter { $0.distance >= target - 1 }.min { $0.distance < $1.distance }
                guard let near = above ?? found.min(by: { $0.distance > $1.distance }) else { drag(by: -80); continue }
                let delta = near.distance - target
                if abs(delta) <= 2.5 { break }
                // A drag shorter than the scroll view's slop does not move it: go further away first, then come back.
                if abs(delta) < 24 { drag(by: -60); drag(by: 60 + delta) } else { drag(by: delta) }
            }
        }
        report.append("lines within 36 pt of the bar (d: pt to the bar; h: pt tall; bg, dk: luminance of its background and darkest")
        report.append("pixel; ink: dk against bg; au: the audit's reading; unfaded grey text is dk 0.07, ink 8.4, black dk 0.00):")
        report.append(contentsOf: seen.values.sorted { $0.distance < $1.distance }.map { "  " + $0.text })
        return (report, last)
    }

    // MARK: A variant

    private func probe(_ name: String, number: Int, arguments: [String]) throws {
        launch(arguments)
        let width = app.windows.firstMatch.frame.width
        app.swipeUp()
        app.swipeUp()
        let list = sweep("LIST \(name)", columns: 24...(width * 0.6))
        for _ in 0..<8 { app.swipeDown() }
        openRule()
        app.swipeUp()
        let rule = sweep("RULE \(name)", columns: 16...(width * 0.8))
        let text = list.report + [""] + rule.report
        print("EDGEPROBE \(name)\n" + text.joined(separator: "\n"))
        let picture = composite(text, list.last, rule.last)
        let attachment = XCTAttachment(image: picture)
        attachment.name = "en-light-\(number)-edge-\(name)"
        attachment.lifetime = .keepAlways
        add(attachment)
    }

    /// The numbers on top, then the list and the rule page as they were last seen, side by side, at full size.
    private func composite(_ text: [String], _ list: UIImage?, _ rule: UIImage?) -> UIImage {
        let shots = [list, rule].compactMap { $0 }
        let shotWidth = shots.map { $0.size.width * $0.scale }.max() ?? 1206
        let shotHeight = shots.map { $0.size.height * $0.scale }.max() ?? 0
        let lineHeight: CGFloat = 70
        let textHeight = CGFloat(text.count) * lineHeight + 40
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        let size = CGSize(width: shotWidth * 2, height: textHeight + shotHeight)
        return UIGraphicsImageRenderer(size: size, format: format).image { context in
            UIColor.white.setFill()
            context.fill(CGRect(origin: .zero, size: size))
            let attributes: [NSAttributedString.Key: Any] = [
                .font: UIFont.monospacedSystemFont(ofSize: 52, weight: .regular), .foregroundColor: UIColor.black]
            for (index, line) in text.enumerated() {
                (line as NSString).draw(at: CGPoint(x: 30, y: 20 + CGFloat(index) * lineHeight), withAttributes: attributes)
            }
            for (index, image) in shots.enumerated() {
                image.draw(in: CGRect(x: CGFloat(index) * shotWidth, y: textHeight, width: image.size.width * image.scale,
                                      height: image.size.height * image.scale))
            }
        }
    }
}
