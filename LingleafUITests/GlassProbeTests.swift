import XCTest

/// TEMPORARY (diag, not merged): which audit type changes the glass tab bar's zone, and does the glass alternate by itself.
extension LingleafUITests {
    private func probeBody() -> ScreenBody? {
        guard let image = app.screenshot().image.cgImage else { return nil }
        return ScreenBody(image: image)
    }

    private func probeSettled() -> ScreenBody? {
        var previous: ScreenBody?
        for _ in 0..<100 {
            let current = probeBody()
            if let current, let previous, current.isSameScreen(as: previous) { return current }
            previous = current
            RunLoop.current.run(until: Date().addingTimeInterval(0.3))
        }
        return nil
    }

    private func probeText(_ a: ScreenBody?, _ b: ScreenBody?) -> String {
        guard let a, let b else { return "nil" }
        let result = a.compare(with: b)
        let box = result.differing.map { "x \(Int($0.minX))-\(Int($0.maxX)) y \(Int($0.minY))-\(Int($0.maxY))" } ?? "-"
        return String(format: "%.5f equal, %@", result.equalShare, box)
    }

    func testGlassProbe() throws {
        let types: [(String, XCUIAccessibilityAuditType)] = [
            ("dynamicType", .dynamicType), ("hitRegion", .hitRegion), ("elementDetection", .elementDetection),
            ("contrast", .contrast), ("textClipped", .textClipped), ("trait", .trait),
            ("sufficientElementDescription", .sufficientElementDescription), ("action", .action), ("parentChild", .parentChild)
        ]
        for tab in ["Library", "Words"] {
            app.tabBars.buttons[tab].tap()
            _ = app.navigationBars[tab].waitForExistence(timeout: 10)
            for round in 1...3 {
                // Control: no audit at all.
                let start = probeSettled()
                let startTree = app.debugDescription
                RunLoop.current.run(until: Date().addingTimeInterval(3))
                print("GLASSPROBE \(tab) round \(round) control (no audit, 3 s): \(probeText(start, probeBody()))")
                if startTree != app.debugDescription { print("GLASSPROBE \(tab) round \(round) control: the AX tree changed by itself") }
                for (name, type) in types {
                    guard let before = probeSettled() else { print("GLASSPROBE \(tab) \(name): never settled before"); continue }
                    let treeBefore = app.debugDescription
                    _ = try? app.performAccessibilityAudit(for: type) { _ in true }
                    let immediate = probeBody()
                    let treeAfter = app.debugDescription
                    let later = probeSettled()
                    print("GLASSPROBE \(tab) round \(round) \(name): immediate vs before \(probeText(before, immediate)); "
                        + "settled vs before \(probeText(before, later)); immediate vs settled \(probeText(immediate, later))")
                    if round == 1, let later, !before.isSameScreen(as: later), let diff = before.diff(against: later) {
                        let attachment = XCTAttachment(image: diff)
                        attachment.name = "evidence-glassprobe-\(tab)-\(name)-diff"
                        attachment.lifetime = .keepAlways
                        add(attachment)
                    }
                    if round == 1, treeBefore != treeAfter {
                        let old = Set(treeBefore.split(separator: "\n")), new = Set(treeAfter.split(separator: "\n"))
                        let lines = new.subtracting(old).prefix(6) + old.subtracting(new).prefix(6)
                        print("GLASSPROBE \(tab) \(name): AX tree differs, \(new.subtracting(old).count) lines new, \(old.subtracting(new).count) gone")
                        lines.forEach { print("GLASSPROBE     \($0.prefix(160))") }
                    }
                }
            }
        }
    }
}
