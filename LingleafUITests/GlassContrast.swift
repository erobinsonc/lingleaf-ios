import XCTest

/// The strip above the translucent tab bar, where the audit reports false contrast findings, and what
/// accepting one there takes. Kept apart from the audit so the measurement has its own tests
/// (`GlassContrastTests`, on synthetic bitmaps).
enum Glass {
    /// How far above the bottom bars' frame the glass backdrop and the scroll-edge blur reach, in points.
    /// Measured in portrait, light appearance and the default text size (the audit runs light only; a dark calibration
    /// would have to be measured the same way), on the CI simulator, iOS 26:
    /// - Library (run 43677625249): a row's background starts to change 23 pt above the bar (white 1.00 at 765 pt, 0.98 at
    ///   771, 0.96 at 777, 0.92 at 789; the bar starts at 791). Settings agrees: its luminance profile changes from 18 pt.
    /// - Grammar (run 46218529062, text measured against its own background, nominal grey text 8.45:1): the list's grey text
    ///   reads 4.3-5.0 within 1 pt of the bar, 7.75 at 26.7 pt and 8.05 at 30.7 pt (still 5% dim, still far above 4.5); the
    ///   rule page's reads 2.5 at 16.7 pt and its nominal 8.45 at 24.7 pt. The reach is therefore 32 pt: the whole of what
    ///   dims text, with text between 24 and 32 pt still judged by its own pixels (4.5:1), never set aside.
    static let reach: CGFloat = 32
    /// WCAG AA for normal text. Applied to all text here, which is stricter than the 3:1 of large text.
    static let minimumContrast = 4.5
    /// A finding is accepted only for one line of text (a label), never for a container or a row.
    static let maxLeafHeight: CGFloat = 60
    /// At least this much of the label's height (points) must lie inside the strip (or all of it, for a shorter one): the
    /// audit's reading of a label is contaminated by the blur wherever a part of it touches the strip, so it is judged by its
    /// own pixels as soon as it does. Measured on the Grammar rule page (run 46228832024): 'La reina abrió su ventana.'
    /// rests with about 40-55% of its height in the 32 pt strip and reads 8.45:1 on its pixels, yet the audit reports it; a
    /// share of 50% put it on one side or the other by a point. The pixel rule (4.5:1) is unchanged.
    static let minimumOverlapInStrip: CGFloat = 4

    /// The strip above the tab bar that the bar's blur reaches.
    static func zone(above tabBar: CGRect) -> CGRect {
        tabBar.isNull ? .null : CGRect(x: tabBar.minX, y: tabBar.minY - reach, width: tabBar.width, height: reach)
    }

    /// A label of one line's height: the only element whose text can be measured on its own. A button is not:
    /// its fill would be measured as text, and its label never on its own.
    static func isTextLeaf(_ type: XCUIElement.ElementType, _ frame: CGRect) -> Bool {
        type == .staticText && frame.height > 0 && frame.height <= maxLeafHeight
    }

    /// The part of `frame` that lies above the blur strip: the only part whose pixels the blur has not touched.
    static func partAboveStrip(_ frame: CGRect, strip: CGRect) -> CGRect? {
        guard !strip.isNull else { return nil }
        let height = min(frame.maxY, strip.minY) - frame.minY
        return height >= minimumOverlapInStrip ? CGRect(x: frame.minX, y: frame.minY, width: frame.width, height: height) : nil
    }

    /// True for a label reaching into the strip AND whose text, measured on the screenshot against its own local
    /// background, reaches WCAG AA. Anything else (no pixels, no ink, a container, low contrast) is false.
    static func isLegible(_ type: XCUIElement.ElementType, _ frame: CGRect, strip: CGRect, pixels: Pixels?) -> Bool {
        guard !strip.isNull, isTextLeaf(type, frame), let pixels else { return false }
        let inside = frame.intersection(strip)
        guard !inside.isNull, inside.height >= min(minimumOverlapInStrip, frame.height),
              let ratio = pixels.textContrast(in: frame) else { return false }
        return ratio >= minimumContrast
    }

    /// True for a book's cover whose letter, measured on the screenshot against the cover's own colour, reaches WCAG AA.
    /// The audit reports the letter with the frame of the whole cover (44 × 62 pt), so the page around it and the blur on the
    /// cover's lower edge would be read as its background and its ink: only the middle, where the letter is, is measured.
    static func isCoverLetterLegible(_ cover: CGRect, pixels: Pixels?) -> Bool {
        let letter = cover.insetBy(dx: coverInset.width, dy: coverInset.height)
        guard !letter.isNull, let ratio = pixels?.textContrast(in: letter) else { return false }
        return ratio >= minimumContrast
    }

    /// From the cover's edge to the box of its letter (`.title2` at the audit's size: a line of 28 pt, centred).
    private static let coverInset = CGSize(width: 8, height: 16)

    /// True for an element that reaches into the strip and ends before the bar.
    static func restsInStrip(_ frame: CGRect, strip: CGRect, bars: CGRect) -> Bool {
        guard !strip.isNull, !frame.intersects(bars) else { return false }
        let inside = frame.intersection(strip)
        return !inside.isNull && inside.height >= minimumOverlapInStrip
    }

    /// For a row that ends in a chevron and keeps its state on the title's line (`GrammarRuleRow`): a state between the title and
    /// the level would join their lines into one block, and the grey level would hide behind the black title.
    /// The weakest text of a list row (its title, its level, "Practiced"), against the row's own background. Left out: the
    /// system's disclosure chevron at the trailing edge (decorative, not text; iOS draws it light grey on every list) and the
    /// separators and the round corners at the row's edges (the page shows there). Nil when there is nothing to measure.
    static func rowContrast(_ frame: CGRect, window: CGRect, pixels: Pixels?) -> Double? {
        let minX = max(frame.minX, window.minX + textColumn), maxX = min(frame.maxX, window.maxX - chevronColumn)
        guard let pixels, maxX > minX, frame.height > 2 * edgeInset else { return nil }
        let text = CGRect(x: minX, y: frame.minY + edgeInset, width: maxX - minX, height: frame.height - 2 * edgeInset)
        return pixels.textContrast(in: text, strict: false)
    }

    /// The chevron of an inset list row starts 42 pt from the screen's edge (iPhone 17: 360 of 402 pt, on the published tour).
    static let chevronColumn: CGFloat = 46
    /// A row's text starts 32 pt from the screen's edge (same picture), 17 pt below the row's top; the corner's curve ends before.
    static let textColumn: CGFloat = 30
    private static let edgeInset: CGFloat = 4

    /// Whether a finding on an element that touches the tab bar may be set aside. Only what lies under the blur is
    /// exempt: the part above the strip is measured like any text, and an element with weak ink there is reported.
    /// No part above the strip, or no ink in it (text only under the blur), keeps the exemption.
    static func isExemptUnderBar(_ frame: CGRect, strip: CGRect, pixels: Pixels?) -> Bool {
        guard let part = partAboveStrip(frame, strip: strip) else { return true }
        guard let pixels else { return false }
        // Not strict: a cover or an image has no "own background" to agree with, and a part cut from a row may sit
        // beside other surfaces; any ink above the strip still has to reach 4.5:1 against the frame's own border.
        // The part is cut at the strip, so a line of text that reaches the cut shows only part of itself (anti-aliased
        // tips): it is read at its strongest pixel, the most generous reading, and counts like any other line, so a
        // genuinely weak line whose frame crosses the strip edge is still reported.
        guard let ratio = pixels.textContrast(in: part, strict: false, openBottom: true) else { return true }
        return ratio >= minimumContrast
    }
}

/// The pixels of one screenshot, to measure what is really on screen.
struct Pixels {
    private let rgba: [UInt8]
    let width: Int
    let height: Int
    let scale: CGFloat
    /// Where the screenshot's top left corner lies in the coordinates of element frames. CI runs on iPhone only,
    /// where the window is the screen; the origin keeps a windowed iPad right as well.
    let origin: CGPoint
    /// A pixel is text ("ink") when it differs from the local background by at least this contrast ratio.
    /// (The blur's gradient measures about 1.07 against its median; faint text, from 1.12, counts and fails.)
    static let inkRatio = 1.12
    /// Rows of ink this close to the cut (points) are read generously: a line cut by the strip has about this much
    /// height at most. Known gap: a different, strong line that touches the cut line without a blank row between them
    /// shares the generous reading; lines in the app are separated by blank rows.
    private static let cutDepth: CGFloat = 28
    /// Faint runs below this ratio, as wide as this share of the frame and touching its edge, are surfaces.
    private static let surfaceRatio = 1.5
    private static let surfaceWidth = 0.9
    /// Blank space (points) that separates two things on one line (a cover and a title, or a black word and a
    /// grey one). Words of the same text split too, and measure the same, so a narrow gap costs nothing.
    private static let separation: CGFloat = 5
    /// The background must be one thing: the ring outside the frame and the border inside it agree on its
    /// luminance (a dark ring or ornament around grey text would otherwise become the "background"). A label whose
    /// frame is its own tinted chip (a level badge: 0.2 apart on CI) is therefore not measured, not misjudged.
    private static let backgroundAgreement = 0.08
    /// Share of the ring that must lie within `backgroundAgreement` of its median (the blur's gradient does).
    private static let homogeneousShare = 0.9
    /// A block of text counts at this percentile of its ink pixels' ratios (the value reached by the strongest
    /// quarter of them: the strokes, not their anti-aliased edges), so that a few dark pixels (an ornament, a stray
    /// mark) merged into a block of grey text cannot vouch for the block.
    static let blockPercentile = 0.75

    init(rgba: [UInt8], width: Int, height: Int, scale: CGFloat, origin: CGPoint = .zero) {
        self.rgba = rgba
        self.width = width
        self.height = height
        self.scale = scale
        self.origin = origin
    }

    /// Fails (nil) when the screenshot's scale on the vertical axis differs from the horizontal one by more than 1%:
    /// then the frames of elements would not land on the right pixels.
    init?(app: XCUIApplication) {
        let window = app.windows.firstMatch.frame
        guard window.width > 0, window.height > 0, let image = app.screenshot().image.cgImage else { return nil }
        let scale = CGFloat(image.width) / window.width
        guard abs(CGFloat(image.height) / window.height - scale) <= scale * 0.01,
              let buffer = Self.rgba(of: image) else { return nil }
        self.init(rgba: buffer, width: image.width, height: image.height, scale: scale, origin: window.origin)
    }

    /// The image's pixels as 8-bit RGBA, row by row; nil when it cannot be drawn.
    static func rgba(of image: CGImage) -> [UInt8]? {
        var buffer = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let drawn = buffer.withUnsafeMutableBytes { raw -> Bool in
            guard let context = CGContext(
                data: raw.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8,
                bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return false }
            context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
            return true
        }
        return drawn ? buffer : nil
    }

    /// The lowest contrast ratio of the text inside `frame` (points) against its local background: the background
    /// is the median of a ring of pixels just outside the frame, which must be homogeneous and agree with the
    /// frame's own border (not strict: the frame's own border alone); the text is every line (rows of ink) and, within a line, every block set apart by blank
    /// space, each at the low end of its columns' strongest pixels. The result is the weakest of them, so a grey
    /// subtitle under a black title, or grey text beside a dark cover, fails.
    /// Nil when there is no ink, the background is not one thing (only when `strict`), or the frame cannot be measured.
    /// `percentile` is where in a block's ink pixels the block is read (default 0.75, so decoys cannot vouch);
    /// 1 reads the strongest pixel, the most generous reading, for checks that must not raise false alarms.
    /// `openBottom` marks a frame cut across its content at the bottom: a line that reaches the cut is read at its
    /// strongest pixel (it shows only part of itself), and still counts.
    func textContrast(in frame: CGRect, strict: Bool = true, percentile: Double = blockPercentile,
                      openBottom: Bool = false) -> Double? {
        let x0 = max(0, Int(((frame.minX - origin.x) * scale).rounded(.down)))
        let x1 = min(width, Int(((frame.maxX - origin.x) * scale).rounded(.up)))
        let y0 = max(0, Int(((frame.minY - origin.y) * scale).rounded(.down)))
        let y1 = min(height, Int(((frame.maxY - origin.y) * scale).rounded(.up)))
        guard x1 - x0 >= 4, y1 - y0 >= 4, let background = background(x0, x1, y0, y1, strict: strict) else { return nil }
        var worst: Double?
        var rowsWithInk: [Bool] = []
        for y in y0..<y1 {
            rowsWithInk.append((x0..<x1).contains { Self.ratio(luminance($0, y), background) >= Self.inkRatio })
        }
        var top: Int?
        for (offset, hasInk) in (rowsWithInk + [false]).enumerated() {
            if hasInk, top == nil { top = offset }
            if !hasInk, let start = top {
                defer { top = nil }
                let rows = (y0 + start)..<(y0 + offset)
                // The rows at the cut show only part of a line: they are read at the strongest pixel; the rows above
                // them (whole lines, which may run into it without a blank row) are read as usual. Both count.
                var readings: [(Range<Int>, Double)] = [(rows, percentile)]
                if openBottom, rows.upperBound == y1 {
                    let cutStart = max(rows.lowerBound, rows.upperBound - Int((Self.cutDepth * scale).rounded()))
                    readings = [(cutStart..<rows.upperBound, 1)]
                    if cutStart > rows.lowerBound { readings.append((rows.lowerBound..<cutStart, percentile)) }
                }
                for (part, reading) in readings {
                    if let weakest = weakestBlock(rows: part, (x0, x1), (y0, y1), background, reading) {
                        worst = min(worst ?? weakest, weakest)
                    }
                }
            }
        }
        return worst
    }

    /// Within a line, the weakest of its blocks (runs of columns with ink, set apart by blank space).
    private func weakestBlock(rows: Range<Int>, _ xs: (Int, Int), _ ys: (Int, Int), _ background: Double,
                              _ percentile: Double) -> Double? {
        let (x0, x1) = xs
        let gap = max(1, Int((Self.separation * scale).rounded()))
        var worst: Double?
        var inkPixels: [Double] = []
        var blank = 0, first = 0, last = 0
        let touchesEdge = rows.lowerBound == ys.0 || rows.upperBound == ys.1
        func close() {
            if !inkPixels.isEmpty {
                let sorted = inkPixels.sorted()
                // A faint run across the whole width, at the frame's edge, is the edge of a surface (a white cell
                // above grey footer text), not text; real text of any colour reaches well above this.
                let isSurface = (sorted.last ?? 0) < Self.surfaceRatio && touchesEdge
                    && Double(last - first + 1) >= Double(x1 - x0) * Self.surfaceWidth
                if !isSurface {
                    let value = sorted[Int(Double(sorted.count - 1) * percentile)]
                    worst = min(worst ?? value, value)
                }
            }
            inkPixels = []
            blank = 0
        }
        for x in x0..<x1 {
            let column = rows.map { Self.ratio(luminance(x, $0), background) }.filter { $0 >= Self.inkRatio }
            if !column.isEmpty {
                if inkPixels.isEmpty { first = x }
                last = x
                inkPixels += column
                blank = 0
            } else if !inkPixels.isEmpty {
                blank += 1
                if blank >= gap { close() }
            }
        }
        close()
        return worst
    }

    /// The background luminance: median of the ring outside the frame, only if the ring is homogeneous and the
    /// frame's inner border agrees with it.
    private func background(_ x0: Int, _ x1: Int, _ y0: Int, _ y1: Int, strict: Bool) -> Double? {
        let ring = max(1, Int(scale.rounded(.up)))
        var around: [Double] = []
        for y in max(0, y0 - ring)..<min(height, y1 + ring) {
            for x in max(0, x0 - ring)..<min(width, x1 + ring) where !(x >= x0 && x < x1 && y >= y0 && y < y1) {
                around.append(luminance(x, y))
            }
        }
        var border: [Double] = []
        for y in y0..<y1 {
            for x in x0..<x1 where x < x0 + ring || x >= x1 - ring || y < y0 + ring || y >= y1 - ring {
                border.append(luminance(x, y))
            }
        }
        guard around.count >= 8, border.count >= 8 else { return nil }
        let outside = around.sorted()[around.count / 2], inside = border.sorted()[border.count / 2]
        // Not strict (a part cut out of a larger element): the frame's own border is the background. The ring may lie
        // across a boundary (a white cell above grey footer text) and its median then misjudges the background.
        guard strict else { return inside }
        let agreeing = around.filter { abs($0 - outside) <= Self.backgroundAgreement }.count
        guard Double(agreeing) >= Double(around.count) * Self.homogeneousShare,
              abs(outside - inside) <= Self.backgroundAgreement else { return nil }
        return outside
    }

    static func ratio(_ first: Double, _ second: Double) -> Double {
        (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }

    /// The height (points) of the reader's yellow marker as drawn above `limit`: what a card does not cover. Dimmed or not,
    /// it is far more red than blue; the text, the page and the grey bars are not.
    func markerHeight(above limit: CGFloat) -> CGFloat {
        let last = min(height, Int((limit - origin.y) * scale))
        let rows = (0..<max(0, last)).filter { y in
            stride(from: 0, to: width, by: 2).filter { x in
                let index = (y * width + x) * 4
                return rgba[index] > 140 && Int(rgba[index]) - Int(rgba[index + 2]) > 90
            }.count >= 8
        }
        return CGFloat(rows.count) / scale
    }

    func luminance(_ x: Int, _ y: Int) -> Double {
        func channel(_ byte: UInt8) -> Double {
            let value = Double(byte) / 255
            return value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
        }
        let index = (y * width + x) * 4
        return 0.2126 * channel(rgba[index]) + 0.7152 * channel(rgba[index + 1]) + 0.0722 * channel(rgba[index + 2])
    }
}
