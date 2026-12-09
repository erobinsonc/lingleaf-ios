import XCTest

/// How much a text must grow from the default text size (Large) to the largest one (AccessibilityXXXL) to count as
/// following Dynamic Type. Each text style grows by its own amount (body about 3×, the large title about 1.8×), so one
/// fixed number is either too loose for body text or too strict for titles: the requirement comes from the system's own
/// fonts, read in the test runner, never from numbers typed here. Kept apart from the UI tests so the rule has its own
/// tests on known numbers (`testTheGrowthRule`).
enum TypeGrowth {
    /// One text style at the default size and at the largest size, in points: the height of one line of it (`normal`,
    /// `largest`), and its fonts at both sizes, to tell how tall the ink of a given text is in it. Without fonts (rules on
    /// known numbers), the ink of any text in it lies between `inkLow` and `inkHigh` at the default size, and grows with
    /// its line.
    struct Style: Equatable {
        let name: String
        let normal: CGFloat
        let largest: CGFloat
        var inkLow: CGFloat = 0
        var inkHigh: CGFloat = 0
        var font: UIFont?
        var largestFont: UIFont?
        var growth: CGFloat { largest / normal }

        /// The height the ink of the first line of `text` can have in this style, at the default size or the largest: at
        /// least that of its first word (always on the first line), at most that of the whole text (every letter on one
        /// line).
        func inkRange(of text: String, largest atLargest: Bool = false) -> ClosedRange<CGFloat> {
            guard let font = atLargest ? largestFont : font else {
                let scale = atLargest ? growth : 1
                return (inkLow * scale)...(max(inkLow, inkHigh) * scale)
            }
            func ink(_ part: String) -> CGFloat {
                NSAttributedString(string: part, attributes: [.font: font])
                    .boundingRect(with: CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude),
                                  options: [.usesDeviceMetrics], context: nil).height
            }
            let first = ink(text.split(separator: " ").first.map(String.init) ?? text), whole = ink(text)
            return min(first, whole)...max(first, whole)
        }
    }

    /// Share of its own style's growth a text must reach (rounding of frames to the pixel, bold weights).
    static let shareOfStyle: CGFloat = 0.8
    /// A default-size height within this share of a style's line height (or of its ink range) is one line of that style.
    static let styleTolerance: CGFloat = 0.12
    /// The basis of a requirement when no style matches.
    static let unknownBasis = "style unknown, floor"
    /// Every text must reach this share of the smallest growth of any style (the large title's): the floor, and the whole
    /// requirement for a text whose style can't be told (several lines, a row with a cover).
    static let floorShare: CGFloat = 0.95

    /// The system's text styles, measured in this process with UIKit's own fonts at both sizes.
    static let system: [Style] = {
        let styles: [UIFont.TextStyle] = [.largeTitle, .title1, .title2, .title3, .headline, .body, .callout, .subheadline,
                                          .footnote, .caption1, .caption2]
        return styles.map { style in
            func font(_ size: UIContentSizeCategory) -> UIFont {
                UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: size))
            }
            let normal = font(.large), largest = font(.accessibilityExtraExtraExtraLarge)
            return Style(name: style.rawValue, normal: normal.lineHeight, largest: largest.lineHeight, font: normal,
                         largestFont: largest)
        }
    }()

    /// The growth every text must reach, whatever its style.
    static func floorGrowth(_ styles: [Style]) -> CGFloat { floorShare * (styles.map(\.growth).min() ?? 1) }

    /// The requirement for the styles that match: the weakest one's share, never below the floor; the floor alone when none
    /// matches.
    private static func required(matching: [Style], styles: [Style]) -> (growth: CGFloat, basis: String) {
        let lowest = floorGrowth(styles)
        guard let weakest = matching.min(by: { $0.growth < $1.growth }) else { return (lowest, unknownBasis) }
        return (max(shareOfStyle * weakest.growth, lowest), weakest.name)
    }

    /// The growth a text needs, from the height of its frame at the default size (one line of a style, or else the floor).
    static func required(textHeight height: CGFloat, styles: [Style] = system) -> (growth: CGFloat, basis: String) {
        required(matching: styles.filter { abs(height - $0.normal) <= $0.normal * styleTolerance }, styles: styles)
    }

    /// The growth a button's first line of ink needs, from its height at the default size and the button's label: every
    /// style in which that label's ink can be that tall may be the one. In each, the first line at the largest size must
    /// reach `shareOfStyle` of the ink its first word alone has there (a first line that wrapped holds at least that word,
    /// and may have lost the descenders of the rest); the most lenient style decides, never below the floor. (An
    /// icon-only button, whose label is not drawn, matches no style or a tall one.) Known gap: a label whose first word
    /// has no tall letter ("a", "on") gets a lower requirement, never below the floor; the app's labels start with a
    /// capital or a tall letter.
    static func required(inkHeight height: CGFloat, of label: String, styles: [Style] = system) -> (growth: CGFloat, basis: String) {
        let matching = styles.filter {
            let range = $0.inkRange(of: label)
            return height >= range.lowerBound * (1 - styleTolerance) && height <= range.upperBound * (1 + styleTolerance)
        }
        let lowest = floorGrowth(styles)
        let needs = matching.map { (growth: shareOfStyle * $0.inkRange(of: label, largest: true).lowerBound / height, basis: $0.name) }
        guard height > 0, let lenient = needs.min(by: { $0.growth < $1.growth }) else { return (lowest, unknownBasis) }
        return (max(lenient.growth, lowest), lenient.basis)
    }
}

/// One element measured on a screen, by type and label: the frame height of every element met with that key and, for a
/// button, the height of the first line of ink inside it (a button's frame can keep a minimum height while its text
/// grows). Several elements with one key (a word repeated in the reader) are judged at their worst: the tallest at the
/// default size against the shortest at the largest size, so a fixed copy can't hide behind one that grows.
struct TypeMeasure: Equatable {
    let type: XCUIElement.ElementType
    let label: String
    var heights: [CGFloat]
    var inks: [CGFloat] = []
    /// First lines of ink read in the strip above the tab bar, where scrolling content is blurred and dimmed: used only
    /// when none was read clear of it.
    var stripInks: [CGFloat] = []
    /// A button that holds texts of its own (a list row): those texts are measured one by one, so its own ink (a cover,
    /// two lines run together) tells no style.
    var holdsTexts = false
    /// The keys of the texts it holds: an audit finding on the button is refuted only when each of them grew as its own
    /// style requires (`LingleafUITests.settle`).
    var texts: [String] = []

    /// The first lines of ink to judge by: those read clear of the strip, or else those read in it.
    var readInks: [CGFloat] { inks.isEmpty ? stripInks : inks }

    init(type: XCUIElement.ElementType, label: String, height: CGFloat, ink: CGFloat? = nil, holdsTexts: Bool = false) {
        self.type = type
        self.label = label
        heights = [height]
        inks = ink.map { [$0] } ?? []
        self.holdsTexts = holdsTexts
    }

    /// How much `large` grew from `self`, and what it needed, in this order:
    /// 1. A text whose frame is one line of a style: by its frame, against that style.
    /// 2. A text whose frame is padded (a minimum height) and a button with no texts of its own: by its first line of ink,
    ///    when that ink fits a style of its label, against that style alone (its frame can grow by wrapping, or stay at
    ///    its minimum height, while its text does something else).
    /// 3. Anything else (a row holding texts, an icon, ink that fits no style): by its frame or its ink against the floor,
    ///    whichever passes; a row's own texts are judged by 1 and 2.
    func growth(to large: TypeMeasure, styles: [TypeGrowth.Style] = TypeGrowth.system)
        -> (growth: CGFloat, required: CGFloat, evidence: String) {
        let small = heights.max() ?? 0, big = large.heights.min() ?? 0
        let frame = small > 0 ? big / small : 0
        if type != .button {
            let need = TypeGrowth.required(textHeight: small, styles: styles)
            if need.basis != TypeGrowth.unknownBasis || readInks.isEmpty || large.readInks.isEmpty {
                let evidence = String(format: "%.1f→%.1f pt (%.2f×, needs %.2f×, %@)", small, big, frame, need.growth, need.basis)
                return (frame, need.growth, evidence)
            }
        }
        let floor = TypeGrowth.floorGrowth(styles)
        var evidence = String(format: "frame %.1f→%.1f pt (%.2f×, needs %.2f×)", small, big, frame, floor)
        // Each way is judged against its own requirement; the result is reported against the frame's (the floor).
        var shortfall = floor > 0 ? frame / floor : 0
        if let smallInk = readInks.max(), let bigInk = large.readInks.min(), smallInk > 0 {
            let need = holdsTexts ? (growth: floor, basis: TypeGrowth.unknownBasis)
                : TypeGrowth.required(inkHeight: smallInk, of: label, styles: styles)
            let grown = bigInk / smallInk
            evidence += String(format: ", first line %.1f→%.1f pt (%.2f×, needs %.2f×, %@)", smallInk, bigInk, grown,
                               need.growth, need.basis)
            if need.basis != TypeGrowth.unknownBasis { return (grown, need.growth, evidence + ": the first line decides") }
            shortfall = max(shortfall, grown / need.growth)
        }
        return (shortfall * floor, floor, evidence)
    }
}

/// The elements of one screen, by `LingleafUITests.typeKey` (type and label).
typealias TypeSizes = [String: TypeMeasure]

extension Pixels {
    /// The first line of ink is looked for this far inside the frame's sides and top and bottom edges (points): a border
    /// stroke and the curve of a rounded corner lie there, never the text of a button.
    static let lineSideInset: CGFloat = 12
    static let lineEdgeInset: CGFloat = 6
    /// A run of ink rows shorter than this (points) is a stroke, not a line of text.
    static let minimumLine: CGFloat = 4
    /// A row with ink across this share of the measured width is the edge of a surface, not text.
    static let surfaceShare = 0.9
    /// A run of ink narrower than this share of the widest run is a mark above a line (the dot of an i, an accent), not
    /// the line itself.
    static let markShare = 0.3
    /// Width (points) of a shape's outline and its anti-aliasing, kept clear of inside the curve of its corners.
    static let outlineAllowance: CGFloat = 2

    /// Height in points of the first line of ink inside `frame`, from the top: its first run of rows with ink at least
    /// `minimumLine` tall and at least `markShare` as wide as the widest run (so the dot of an i above the line is not
    /// taken for it). Ink is measured against the frame's own fill (the median of the measured area, which text never
    /// covers half of), with the same ink threshold as the contrast checks. Nil when there is no such run or the frame
    /// can't be measured. Each row leaves out the curve of the frame's corners as if the button were a capsule (radius half
    /// its shorter side, the largest a corner can be) plus `outlineAllowance`: at the largest sizes a capsule's corners
    /// reach into the measured area, and their edge (the page beside the fill, or an outline) would be read as a line.
    /// Text sits inside its shape, so leaving the corners out never removes a whole line of it.
    ///
    /// `shaped` is for a button (its text sits inside padding: the fixed insets are left out). A text is measured to the
    /// edges of its frame, so the first row of its glyphs counts; the corners are left out for both, since a text padded
    /// to a minimum height can carry a capsule (the word card's language menu).
    func firstLineInkHeight(in frame: CGRect, shaped: Bool = true) -> CGFloat? {
        let side = shaped ? Self.lineSideInset : 0, edge = shaped ? Self.lineEdgeInset : 0
        let x0 = max(0, Int(((frame.minX + side - origin.x) * scale).rounded(.up)))
        let x1 = min(width, Int(((frame.maxX - side - origin.x) * scale).rounded(.down)))
        let y0 = max(0, Int(((frame.minY + edge - origin.y) * scale).rounded(.up)))
        let y1 = min(height, Int(((frame.maxY - edge - origin.y) * scale).rounded(.down)))
        guard x1 - x0 >= 4, y1 - y0 >= 4 else { return nil }
        var area: [Double] = []
        area.reserveCapacity((x1 - x0) * (y1 - y0))
        for y in y0..<y1 { for x in x0..<x1 { area.append(luminance(x, y)) } }
        let fill = area.sorted()[area.count / 2]
        let wide = Double(x1 - x0) * Self.surfaceShare
        let shortest = Int((Self.minimumLine * scale).rounded(.up))
        // The frame in pixels, and the corner radius of the largest capsule that fits it.
        let fx0 = (frame.minX - origin.x) * scale, fx1 = (frame.maxX - origin.x) * scale
        let fy0 = (frame.minY - origin.y) * scale, fy1 = (frame.maxY - origin.y) * scale
        let radius = min(fx1 - fx0, fy1 - fy0) / 2, allowance = Self.outlineAllowance * scale
        // The columns of row `y` that lie inside the capsule's curve, within the measured area.
        func inside(_ y: Int) -> Range<Int> {
            let edge = min(CGFloat(y) + 0.5 - fy0, fy1 - CGFloat(y) - 0.5)
            let rise = radius - edge
            let curve = edge < radius ? radius - (radius * radius - rise * rise).squareRoot() : 0
            let left = max(x0, Int((fx0 + curve + allowance).rounded(.up)))
            let right = min(x1, Int((fx1 - curve - allowance).rounded(.down)))
            return left < right ? left..<right : x0..<x0
        }
        // Runs of rows with ink: their height and the width their ink spans.
        var runs: [(rows: Int, span: Int)] = []
        var rows = 0, left = Int.max, right = Int.min
        for y in y0...y1 {
            let columns = y == y1 ? [] : inside(y).filter { Self.ratio(luminance($0, y), fill) >= Self.inkRatio }
            if let first = columns.first, let last = columns.last, Double(columns.count) < wide {
                rows += 1
                left = min(left, first)
                right = max(right, last)
            } else {
                if rows > 0 { runs.append((rows, right - left + 1)) }
                rows = 0
                left = Int.max
                right = Int.min
            }
        }
        let widest = runs.map(\.span).max() ?? 0
        let line = runs.first { $0.rows >= shortest && Double($0.span) >= Double(widest) * Self.markShare }
        return line.map { CGFloat($0.rows) / scale }
    }
}
