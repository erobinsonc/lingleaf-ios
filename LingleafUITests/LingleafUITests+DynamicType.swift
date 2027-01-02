import XCTest

/// Dynamic Type measured, not sampled. XCTest's live Dynamic Type audit can read a screen before it has followed the size
/// change (see `confirmedDynamicType`); these tests open every audited screen (`walkAuditedScreens`) at the default size
/// and again at the largest accessibility size and measure every text, link and button on them, so an element that stops
/// scaling fails here every time, on any runner. How much each must grow comes from its own text style (`TypeGrowth`).
extension LingleafUITests {
    /// Every audited screen follows Dynamic Type: each element measured at both sizes grew as its style requires, and the
    /// measurement covered exactly the screens the audit covers.
    func testAuditedScreensScaleWithDynamicType() throws {
        let normal = measureAuditedScreens(largest: false)
        let large = measureAuditedScreens(largest: true)
        XCTAssertEqual(Set(normal.keys), Set(Self.auditedScreens), "the default size measures every audited screen")
        XCTAssertEqual(Set(large.keys), Set(Self.auditedScreens), "the largest size measures every audited screen")
        var problems: [String] = []
        for screen in Self.auditedScreens {
            problems += Self.notScaling(normal: normal[screen] ?? [:], large: large[screen] ?? [:], on: screen)
        }
        XCTAssertTrue(problems.isEmpty, "Elements that don't follow Dynamic Type:\n" + problems.joined(separator: "\n"))
    }

    /// The measurement fails on what can't scale and passes on what can (`DynamicTypeFixture`): texts and buttons, a size
    /// capped at Large or at the first accessibility size, and a text found only by scrolling.
    func testTheTypeMeasurementCatchesTextThatDoesNotScale() {
        func measureFixture(largest: Bool) -> TypeSizes {
            launchForType(["-ui-testing", "-ui-testing-type-fixture"], largest: largest)
            XCTAssertTrue(app.staticTexts["Scales probe"].waitForExistence(timeout: 10))
            return measureScreen(scrolls: true)
        }
        let normal = measureFixture(largest: false), large = measureFixture(largest: true)
        let problems = Self.notScaling(normal: normal, large: large, on: "Fixture")
        func flagged(_ label: String) -> Bool { problems.contains { $0.contains("'\(label)'") } }
        XCTAssertFalse(flagged("Scales probe"), "a text style scales: \(problems)")
        XCTAssertTrue(flagged("Fixed size probe"), "a fixed size is caught: \(problems)")
        XCTAssertTrue(flagged("Capped size probe"), "a size capped at Large is caught: \(problems)")
        XCTAssertTrue(flagged("AX1-capped probe"), "body text capped at the first accessibility size is caught: \(problems)")
        XCTAssertFalse(flagged("Scales button probe"), "a button whose text scales passes, minimum height or not: \(problems)")
        XCTAssertTrue(flagged("Fixed button probe"), "a button with a fixed text size is caught: \(problems)")
        XCTAssertTrue(problems.contains { $0.contains("'Capped paragraph probe") },
                      "a paragraph capped at the second accessibility size is caught by its first line: \(problems)")
        XCTAssertTrue(flagged("AX1-capped button probe"), "a body button capped at the first accessibility size is caught: \(problems)")
        for shape in ["Capsule", "Glass"] {
            XCTAssertFalse(flagged("\(shape) probe"), "a capsule whose text scales passes on its text, corners aside: \(problems)")
            XCTAssertTrue(flagged("Capped \(shape.lowercased()) probe"), "a capped text in a capsule is caught: \(problems)")
        }
        let far = Self.typeKey(.staticText, "Far probe")
        XCTAssertNotNil(normal[far], "a text below the fold is measured (by scrolling) at the default size")
        XCTAssertNotNil(large[far], "and at the largest size")
        XCTAssertFalse(flagged("Far probe"), "\(problems)")
    }

    /// The audit with its second, Dynamic-Type-only pass still reports a text that can't scale, and not one that can.
    func testTheConfirmedAuditCatchesAFixedSizeText() throws {
        launchForType(["-ui-testing", "-ui-testing-type-fixture"], largest: false)
        XCTAssertTrue(app.staticTexts["Scales probe"].waitForExistence(timeout: 10))
        let issues = try auditScreen("Dynamic Type fixture")
        XCTAssertTrue(issues.contains { $0.contains("'Fixed size probe'") }, "the fixed size is reported: \(issues)")
        XCTAssertFalse(issues.contains { $0.contains("'Scales probe'") }, "the text style is not: \(issues)")
    }

    /// Known styles for the rules below: a line of body text and of the large title, at the default and largest sizes.
    private static let knownStyles = [
        TypeGrowth.Style(name: "largeTitle", normal: 41, largest: 72, inkLow: 17, inkHigh: 42),
        TypeGrowth.Style(name: "body", normal: 22, largest: 66, inkLow: 9, inkHigh: 21),
    ]

    private static func text(_ label: String, _ height: CGFloat, ink: CGFloat? = nil) -> TypeMeasure {
        TypeMeasure(type: .staticText, label: label, height: height, ink: ink)
    }

    private static func buttonMeasure(_ label: String, _ height: CGFloat, ink: CGFloat? = nil) -> TypeMeasure {
        TypeMeasure(type: .button, label: label, height: height, ink: ink)
    }

    private static func sizes(_ measures: TypeMeasure...) -> TypeSizes {
        Dictionary(uniqueKeysWithValues: measures.map { (typeKey($0.type, $0.label), $0) })
    }

    /// The rule itself, on known numbers: each element must grow as its own style does (a button's style told by its
    /// first line of ink), a button by its first line or by its frame, a repeated element at its worst, and a screen with
    /// nothing measured at both sizes is never a pass.
    func testTheGrowthRule() {
        let styles = Self.knownStyles
        var repeated = Self.text("Repeated", 22), repeatedLarge = Self.text("Repeated", 66)
        repeated.heights.append(22)
        repeatedLarge.heights.append(22)
        let normal = Self.sizes(
            Self.text("Body grows", 22), Self.text("Body capped at AX1", 22), Self.text("Title grows", 41),
            Self.text("Fixed", 22), Self.text("Two lines capped at AX1", 44), Self.text("Only here", 22), repeated,
            Self.buttonMeasure("Option", 56, ink: 12), Self.buttonMeasure("Fixed button", 56, ink: 12),
            Self.buttonMeasure("Button capped at AX1", 56, ink: 12), Self.buttonMeasure("Row", 80),
            Self.buttonMeasure("Long button capped at AX1", 56, ink: 12))
        let large = Self.sizes(
            Self.text("Body grows", 66), Self.text("Body capped at AX1", 34), Self.text("Title grows", 72),
            Self.text("Fixed", 22), Self.text("Two lines capped at AX1", 68), repeatedLarge,
            Self.buttonMeasure("Option", 70, ink: 36), Self.buttonMeasure("Fixed button", 56, ink: 12),
            Self.buttonMeasure("Button capped at AX1", 56, ink: 19.8), Self.buttonMeasure("Row", 200),
            Self.buttonMeasure("Long button capped at AX1", 130, ink: 19.8))
        let problems = Self.notScaling(normal: normal, large: large, on: "Rule", styles: styles)
        let named = Set(problems.compactMap { $0.split(separator: "'").dropFirst().first.map(String.init) })
        // A capped button whose frame grew by wrapping is still judged by its text.
        let expected: Set = ["Body capped at AX1", "Fixed", "Two lines capped at AX1", "Repeated", "Fixed button",
                             "Button capped at AX1", "Long button capped at AX1"]
        XCTAssertEqual(named, expected, "\(problems)")
        XCTAssertEqual(TypeGrowth.required(inkHeight: 12, of: "Option", styles: styles).basis, "body")
        XCTAssertEqual(TypeGrowth.required(inkHeight: 30, of: "Option", styles: styles).basis, "largeTitle")
        XCTAssertFalse(Self.notScaling(normal: [:], large: [:], on: "Empty", styles: styles).isEmpty, "nothing measured fails")
        // The large title grows least of all styles, and its own growth passes (the floor sits just below it).
        XCTAssertLessThan(TypeGrowth.floorGrowth(styles), 72 / 41)
        XCTAssertEqual(TypeGrowth.required(textHeight: 22, styles: styles).basis, "body")
        XCTAssertEqual(TypeGrowth.required(textHeight: 30, styles: styles).basis, TypeGrowth.unknownBasis)
        XCTAssertEqual(TypeGrowth.required(inkHeight: 60, of: "Option", styles: styles).basis, TypeGrowth.unknownBasis)
    }

    /// A small text in a target as tall as a line of the large title is judged by its ink; a real title by its frame.
    func testATextInABoxAsTallAsATitleIsJudgedByItsInk() {
        func passes(_ normal: TypeMeasure, _ large: TypeMeasure) -> Bool {
            let result = normal.growth(to: large, styles: Self.knownStyles)
            return result.growth >= result.required
        }
        XCTAssertTrue(TypeGrowth.mayBePadded(45, styles: Self.knownStyles), "the tallest style's line, or a target")
        XCTAssertTrue(TypeGrowth.mayBePadded(60, styles: Self.knownStyles), "no style's line")
        XCTAssertFalse(TypeGrowth.mayBePadded(22, styles: Self.knownStyles), "a line of body text")
        XCTAssertTrue(passes(Self.text("Language", 45, ink: 12), Self.text("Language", 62, ink: 36)), "its text grew")
        XCTAssertFalse(passes(Self.text("Language", 45, ink: 12), Self.text("Language", 62, ink: 12)), "its text is fixed")
        XCTAssertTrue(passes(Self.text("Title", 41, ink: 30), Self.text("Title", 72, ink: 53)), "a title grew")
        XCTAssertFalse(passes(Self.text("Title", 41, ink: 30), Self.text("Title", 50, ink: 53)), "a title by its frame")
        XCTAssertFalse(passes(Self.text("Title", 41), Self.text("Title", 50)), "no ink read: its frame decides")
    }

    /// The same word in two styles is judged copy by copy, and a fixed copy of either still fails.
    func testAWordShownInTwoStylesIsJudgedCopyByCopy() {
        func grows(_ small: [CGFloat], _ large: [CGFloat]) -> Bool {
            var normal = Self.text("put", small[0]), largest = Self.text("put", large[0])
            normal.heights = small
            largest.heights = large
            let result = normal.growth(to: largest, styles: Self.knownStyles)
            return result.growth >= result.required
        }
        XCTAssertTrue(grows([41, 22], [66, 72]), "each grew as its own style")
        XCTAssertFalse(grows([41, 22], [41, 66]), "the title is fixed")
        XCTAssertFalse(grows([41, 22], [72, 22]), "the body copy is fixed")
        XCTAssertFalse(grows([22, 22.3], [66, 22]), "one of two equal copies is fixed")
    }

    /// An icon in a button with a least size is judged by how tall it is drawn, not by the button's frame.
    func testAnIconIsJudgedByItsInk() {
        func grows(_ smallInk: CGFloat, _ largeInk: CGFloat, width: CGFloat? = nil) -> Bool {
            var normal = Self.buttonMeasure("Listen", 47), largest = Self.buttonMeasure("Listen", 68)
            normal.extents = [CGSize(width: smallInk, height: smallInk)]
            largest.extents = [CGSize(width: width ?? largeInk, height: largeInk)]
            let result = normal.growth(to: largest, styles: Self.knownStyles)
            return result.growth >= result.required
        }
        XCTAssertTrue(grows(34, 60))
        var still = Self.buttonMeasure("Listen", 47), roomier = Self.buttonMeasure("Listen", 90)
        still.extents = [CGSize(width: 34, height: 34)]
        roomier.extents = still.extents
        let fixed = still.growth(to: roomier, styles: Self.knownStyles)
        XCTAssertLessThan(fixed.growth, fixed.required, "a fixed icon in a button that grew: \(fixed.evidence)")
        // Two short lines of text are wider than an icon: their first line decides.
        var lines = Self.buttonMeasure("Save word", 60, ink: 12), linesLarge = Self.buttonMeasure("Save word", 110, ink: 19.8)
        lines.extents = [CGSize(width: 44, height: 34)]
        linesLarge.extents = [CGSize(width: 85, height: 66)]
        let wrapped = lines.growth(to: linesLarge, styles: Self.knownStyles)
        XCTAssertLessThan(wrapped.growth, wrapped.required, "a capped text in two lines: \(wrapped.evidence)")
        // What its first line reads is noise, and does not decide.
        var noisy = Self.buttonMeasure("Listen", 47, ink: 15.3), noisyLarge = Self.buttonMeasure("Listen", 68, ink: 8)
        noisy.extents = [CGSize(width: 32.7, height: 32.7)]
        noisyLarge.extents = [CGSize(width: 60, height: 60)]
        let read = noisy.growth(to: noisyLarge, styles: Self.knownStyles)
        XCTAssertGreaterThanOrEqual(read.growth, read.required, read.evidence)
        // A word is not an icon: its first line decides, even when all its ink grew enough for the floor.
        var word = Self.buttonMeasure("More", 47, ink: 12), wordLarge = Self.buttonMeasure("More", 70, ink: 19.8)
        word.extents = [CGSize(width: 40, height: 15)]
        wordLarge.extents = [CGSize(width: 72, height: 27)]
        let capped = word.growth(to: wordLarge, styles: Self.knownStyles)
        XCTAssertLessThan(capped.growth, capped.required, "a word capped at AX1: \(capped.evidence)")
        XCTAssertFalse(grows(34, 34), "a fixed icon")
        XCTAssertFalse(grows(34, 44), "an icon that stopped growing early")
        XCTAssertFalse(grows(34, 90, width: 36), "taller but no wider: a text that only wrapped")
        var normal = Self.buttonMeasure("Listen", 47), largest = Self.buttonMeasure("Listen", 68)
        normal.extents = [CGSize(width: 34, height: 34), CGSize(width: 34, height: 34)]
        largest.extents = [CGSize(width: 60, height: 60), CGSize(width: 34, height: 34)]
        let result = normal.growth(to: largest, styles: Self.knownStyles)
        XCTAssertLessThan(result.growth, result.required, "a fixed copy after one that grows")
    }

    /// The system's own styles in this runner: every one grows, the large title least, so the floor is real.
    func testTheSystemStylesGrow() {
        XCTAssertEqual(TypeGrowth.system.count, 11)
        for style in TypeGrowth.system { XCTAssertGreaterThan(style.growth, 1.5, "\(style)") }
        XCTAssertEqual(TypeGrowth.system.min { $0.growth < $1.growth }?.name, UIFont.TextStyle.largeTitle.rawValue)
    }

    /// An audit Dynamic Type finding on a measured screen counts unless the measurement of that same element shows it grew
    /// as its style requires: not measured, measured at one size only, or grown too little, it counts.
    func testAMeasuredScreenStillCountsAnUnrefutedFinding() {
        let normal = Self.sizes(Self.text("Too little", 22), Self.text("Only default", 22))
        let large = Self.sizes(Self.text("Too little", 30))
        let findings = [
            (key: Self.typeKey(.staticText, "Too little"), line: "[Screen] 'Too little'"),
            (key: Self.typeKey(.staticText, "Only default"), line: "[Screen] 'Only default'"),
            (key: Self.typeKey(.staticText, "Never measured"), line: "[Screen] 'Never measured'"),
            (key: Self.typeKey(.button, "Too little"), line: "[Screen] button 'Too little'"),
        ]
        let settled = Self.settle(findings, normal: normal, large: large, styles: Self.knownStyles)
        XCTAssertEqual(settled.counted, findings.map(\.line))
        XCTAssertTrue(settled.refuted.isEmpty)
        // A row that grew, holding a text that did not (or was not measured), still counts.
        var row = Self.buttonMeasure("Row", 80)
        row.holdsTexts = true
        row.texts = [Self.typeKey(.staticText, "Too little"), Self.typeKey(.staticText, "Never measured")]
        let rowFinding = (key: Self.typeKey(.button, "Row"), line: "[Screen] row")
        for texts in [[row.texts[0]], [row.texts[1]]] {
            row.texts = texts
            let rows = Self.settle([rowFinding], normal: normal.merging([rowFinding.key: row]) { $1 },
                                   large: large.merging([rowFinding.key: Self.buttonMeasure("Row", 200)]) { $1 },
                                   styles: Self.knownStyles)
            XCTAssertEqual(rows.counted, [rowFinding.line], "\(texts)")
        }
        // A row that grew, with every text it holds grown as its style requires, is refuted.
        var grownRow = Self.buttonMeasure("Row", 80)
        grownRow.holdsTexts = true
        grownRow.texts = [Self.typeKey(.staticText, "Grows")]
        let grown = Self.settle([rowFinding], normal: Self.sizes(grownRow, Self.text("Grows", 22)),
                                large: Self.sizes(Self.buttonMeasure("Row", 200), Self.text("Grows", 66)), styles: Self.knownStyles)
        XCTAssertTrue(grown.counted.isEmpty, "\(grown)")
        XCTAssertEqual(grown.refuted.count, 1)
    }

    func testOwnBooksScreenTakesBothSizesFromTheLibraryOrNone() {
        let screen = "Library with own books", goal = Self.typeKey(.staticText, "Goal"), row = Self.typeKey(.staticText, "Row")
        let normal = ["Library": Self.sizes(Self.text("Goal", 22), Self.text("Row", 22)), screen: Self.sizes(Self.text("Goal", 20))]
        let large = ["Library": Self.sizes(Self.text("Goal", 66)), screen: TypeSizes()]
        let shared = Self.withSharedRows(screen, normal: normal, large: large)
        XCTAssertEqual(shared.normal[goal]?.heights, [22], "both sizes from the Library")
        XCTAssertEqual(shared.large[goal]?.heights, [66])
        XCTAssertNil(shared.normal[row], "measured at one size only")
        XCTAssertTrue(Self.withSharedRows("Words", normal: normal, large: large).normal.isEmpty, "no other screen borrows")
    }

    /// A finding the measurement refutes is logged with the measured heights, and not counted.
    func testARefutedFindingIsLoggedNotCounted() {
        let finding = (key: Self.typeKey(.staticText, "Grows"), line: "[Screen] 'Grows'")
        let settled = Self.settle([finding], normal: Self.sizes(Self.text("Grows", 22)),
                                  large: Self.sizes(Self.text("Grows", 66)), styles: Self.knownStyles)
        XCTAssertTrue(settled.counted.isEmpty)
        XCTAssertEqual(settled.refuted.count, 1)
        XCTAssertTrue(settled.refuted.first?.hasPrefix("AUDITDT refuted by measurement: [Screen] 'Grows' 22.0→66.0 pt") == true,
                      "\(settled.refuted)")
    }

    /// The elements measured at both sizes that grew less than they must, one line each, or one line when none was measured.
    static func notScaling(normal: TypeSizes, large: TypeSizes, on screen: String,
                           styles: [TypeGrowth.Style] = TypeGrowth.system) -> [String] {
        let common = Set(normal.keys).intersection(large.keys)
        guard !common.isEmpty else { return ["[\(screen)] nothing was measured at both sizes"] }
        // Shown at one size only (a layout of the largest sizes, or a part not reached): not judged here, but named, and an
        // audit finding on it is never refuted (`settle`).
        let alone = Set(normal.keys).symmetricDifference(large.keys).sorted()
        if !alone.isEmpty { print("TYPEMEASURE [\(screen)] measured at one size only: \(alone.joined(separator: ", "))") }
        return common.sorted().compactMap { key in
            guard let small = normal[key], let big = large[key] else { return nil }
            let result = small.growth(to: big, styles: styles)
            guard result.growth < result.required else { return nil }
            return "[\(screen)] '\(small.label)' (type \(small.type.rawValue)) does not scale: \(result.evidence)"
        }
    }

    /// Splits the audit's Dynamic Type findings on a measured screen: refuted (the same element, by type and label, was
    /// measured at both sizes and grew as required; logged with the heights) or counted (everything else: fail-closed).
    static func settle(_ findings: [(key: String, line: String)], normal: TypeSizes, large: TypeSizes,
                       styles: [TypeGrowth.Style] = TypeGrowth.system) -> (counted: [String], refuted: [String]) {
        var counted: [String] = [], refuted: [String] = []
        func grew(_ key: String) -> TypeMeasure? {
            guard let small = normal[key], let big = large[key] else { return nil }
            let result = small.growth(to: big, styles: styles)
            return result.growth >= result.required ? small : nil
        }
        for finding in findings {
            if let small = normal[finding.key], let big = large[finding.key] {
                let result = small.growth(to: big, styles: styles)
                // A row is refuted only with every text it holds, each by its own style.
                if result.growth >= result.required, small.texts.allSatisfy({ grew($0) != nil }) {
                    refuted.append("AUDITDT refuted by measurement: \(finding.line) \(result.evidence)")
                    continue
                }
            }
            counted.append(finding.line)
        }
        return (counted, refuted)
    }

    /// The Library of a learner with own books is measured on its first screen only. An element not measured there at both
    /// sizes takes both of its measurements from "Library", the same view: never one size from each.
    static func withSharedRows(_ screen: String, normal: [String: TypeSizes],
                               large: [String: TypeSizes]) -> (normal: TypeSizes, large: TypeSizes) {
        var own = (normal: normal[screen] ?? [:], large: large[screen] ?? [:])
        guard screen == "Library with own books", let small = normal["Library"], let big = large["Library"] else { return own }
        for (key, measure) in small where own.normal[key] == nil || own.large[key] == nil {
            guard let grown = big[key] else { continue }
            own.normal[key] = measure
            own.large[key] = grown
        }
        return own
    }

    /// Opens every audited screen at one size and measures it, by screen.
    func measureAuditedScreens(largest: Bool) -> [String: TypeSizes] {
        var screens: [String: TypeSizes] = [:]
        walkAuditedScreens(launch: { launchForType($0, largest: largest) }, visit: { screen, scrolls in
            screens[screen] = measureScreen(scrolls: scrolls)
        })
        return screens
    }

    /// Launches the app afresh with `arguments`, at the largest accessibility text size when `largest`.
    func launchForType(_ arguments: [String], largest: Bool) {
        app.terminate()
        let size = largest ? ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryAccessibilityXXXL"] : []
        app.launchArguments = arguments + size + ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
    }
}
