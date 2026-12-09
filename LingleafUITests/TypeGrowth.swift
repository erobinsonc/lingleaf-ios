import XCTest

/// How much a text must grow from the default text size (Large) to the largest one (AccessibilityXXXL) to count as
/// following Dynamic Type. Each text style grows by its own amount (body about 3×, the large title about 1.8×), so one
/// fixed number is either too loose for body text or too strict for titles: the requirement comes from the system's own
/// fonts, read in the test runner, never from numbers typed here. Kept apart from the UI tests so the rule has its own
/// tests on known numbers (`testTheGrowthRule`).
enum TypeGrowth {
    /// One text style: the height of one line of it at the default size and at the largest size, in points.
    struct Style: Equatable {
        let name: String
        let normal: CGFloat
        let largest: CGFloat
        var growth: CGFloat { largest / normal }
    }

    /// Share of its own style's growth a text must reach (rounding of frames to the pixel, bold weights).
    static let shareOfStyle: CGFloat = 0.8
    /// A default-size height within this share of a style's line height is one line of that style.
    static let styleTolerance: CGFloat = 0.12
    /// Every text must reach this share of the smallest growth of any style (the large title's): the floor, and the whole
    /// requirement for a text whose style can't be told (several lines, a button).
    static let floorShare: CGFloat = 0.95

    /// The system's text styles, measured in this process with UIKit's own fonts at both sizes.
    static let system: [Style] = {
        let styles: [UIFont.TextStyle] = [.largeTitle, .title1, .title2, .title3, .headline, .body, .callout, .subheadline,
                                          .footnote, .caption1, .caption2]
        return styles.map { style in
            func line(_ size: UIContentSizeCategory) -> CGFloat {
                UIFont.preferredFont(forTextStyle: style, compatibleWith: UITraitCollection(preferredContentSizeCategory: size))
                    .lineHeight
            }
            return Style(name: style.rawValue, normal: line(.large), largest: line(.accessibilityExtraExtraExtraLarge))
        }
    }()

    /// The growth every text must reach, whatever its style.
    static func floorGrowth(_ styles: [Style]) -> CGFloat { floorShare * (styles.map(\.growth).min() ?? 1) }

    /// The growth a text needs, and why: one line of a known style needs its style's share (never below the floor);
    /// anything else the floor. When the height fits several styles, the one that grows least decides.
    static func required(textHeight height: CGFloat, styles: [Style] = system) -> (growth: CGFloat, basis: String) {
        let matching = styles.filter { abs(height - $0.normal) <= $0.normal * styleTolerance }
        let lowest = floorGrowth(styles)
        guard let weakest = matching.min(by: { $0.growth < $1.growth }) else { return (lowest, "style unknown, floor") }
        return (max(shareOfStyle * weakest.growth, lowest), weakest.name)
    }
}

/// One element measured on a screen: its type and label, its frame height and, for a button, the height of the first
/// line of ink inside it (a button's frame can keep a minimum height while its text grows).
struct TypeMeasure: Equatable {
    let type: XCUIElement.ElementType
    let label: String
    let height: CGFloat
    var ink: CGFloat?

    /// How much `large` grew from `self`, and what it needed. A text by its frame; a button by its first line of ink or by
    /// its frame, whichever grew more (a row whose cover keeps its size grows by its texts; an option button with a minimum
    /// height grows by its text).
    func growth(to large: TypeMeasure, styles: [TypeGrowth.Style] = TypeGrowth.system)
        -> (growth: CGFloat, required: CGFloat, evidence: String) {
        let frame = large.height / height
        guard type == .button else {
            let need = TypeGrowth.required(textHeight: height, styles: styles)
            let evidence = String(format: "%.1f→%.1f pt (%.2f×, needs %.2f×, %@)", height, large.height, frame, need.growth, need.basis)
            return (frame, need.growth, evidence)
        }
        let need = TypeGrowth.floorGrowth(styles)
        var grown = frame
        var evidence = String(format: "frame %.1f→%.1f pt (%.2f×)", height, large.height, frame)
        if let small = ink, let big = large.ink, small > 0 {
            grown = max(grown, big / small)
            evidence += String(format: ", first line %.1f→%.1f pt (%.2f×)", small, big, big / small)
        }
        return (grown, need, evidence + String(format: ", needs %.2f×", need))
    }
}

/// The elements of one screen, by `LingleafUITests.typeKey` (type and label): the first one met with that key.
typealias TypeSizes = [String: TypeMeasure]

extension Pixels {
    /// The first line of ink is looked for this far inside the frame's sides and top and bottom edges (points): a border
    /// stroke and the curve of a rounded corner lie there, never the text of a button.
    static let lineSideInset: CGFloat = 12
    static let lineEdgeInset: CGFloat = 6
    /// A run of ink rows shorter than this (points) is a stroke or a dot, not a line of text.
    static let minimumLine: CGFloat = 4
    /// A row with ink across this share of the measured width is the edge of a surface, not text.
    static let surfaceShare = 0.9

    /// Height in points of the first line of ink inside `frame`, from the top: its first run of rows with ink at least
    /// `minimumLine` tall. Ink is measured against the frame's own fill (the median of the measured area, which text
    /// never covers half of), with the same ink threshold as the contrast checks. Nil when there is no such run or the
    /// frame can't be measured.
    func firstLineInkHeight(in frame: CGRect) -> CGFloat? {
        let x0 = max(0, Int(((frame.minX + Self.lineSideInset - origin.x) * scale).rounded(.up)))
        let x1 = min(width, Int(((frame.maxX - Self.lineSideInset - origin.x) * scale).rounded(.down)))
        let y0 = max(0, Int(((frame.minY + Self.lineEdgeInset - origin.y) * scale).rounded(.up)))
        let y1 = min(height, Int(((frame.maxY - Self.lineEdgeInset - origin.y) * scale).rounded(.down)))
        guard x1 - x0 >= 4, y1 - y0 >= 4 else { return nil }
        var area: [Double] = []
        area.reserveCapacity((x1 - x0) * (y1 - y0))
        for y in y0..<y1 { for x in x0..<x1 { area.append(luminance(x, y)) } }
        let fill = area.sorted()[area.count / 2]
        let wide = Double(x1 - x0) * Self.surfaceShare
        let shortest = Int((Self.minimumLine * scale).rounded(.up))
        var run = 0
        for y in y0...y1 {
            let inkColumns = y == y1 ? 0 : (x0..<x1).filter { Self.ratio(luminance($0, y), fill) >= Self.inkRatio }.count
            if inkColumns > 0, Double(inkColumns) < wide {
                run += 1
            } else {
                if run >= shortest { return CGFloat(run) / scale }
                run = 0
            }
        }
        return nil
    }
}
