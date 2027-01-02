import XCTest

/// The measurement behind the audit's glass-strip rule, on synthetic bitmaps (no app, no simulator state).
final class GlassContrastTests: XCTestCase {
    private typealias Block = (rect: CGRect, grey: UInt8)

    /// A bitmap at scale 1: `background` grey (by row), then each block painted over it, in order.
    private func bitmap(_ blocks: [Block], origin: CGPoint = .zero, background: (Int) -> UInt8 = { _ in 255 }) -> Pixels {
        let width = 300, height = 120
        var rgba = [UInt8](repeating: 255, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width { set(&rgba, width, x, y, background(y)) }
        }
        for block in blocks {
            for y in Int(block.rect.minY)..<Int(block.rect.maxY) {
                for x in Int(block.rect.minX)..<Int(block.rect.maxX) { set(&rgba, width, x, y, block.grey) }
            }
        }
        return Pixels(rgba: rgba, width: width, height: height, scale: 1, origin: origin)
    }

    private func set(_ rgba: inout [UInt8], _ width: Int, _ x: Int, _ y: Int, _ grey: UInt8) {
        let index = (y * width + x) * 4
        rgba[index] = grey
        rgba[index + 1] = grey
        rgba[index + 2] = grey
        rgba[index + 3] = 255
    }

    private let black: UInt8 = 0
    private let grey999: UInt8 = 0x99
    private let text = CGRect(x: 60, y: 40, width: 100, height: 10)
    private let frame = CGRect(x: 50, y: 35, width: 120, height: 20)
    private func rect(_ x: Int, _ y: Int, _ width: Int, _ height: Int) -> CGRect {
        CGRect(x: x, y: y, width: width, height: height)
    }

    func testBlackTextOnWhitePasses() throws {
        let ratio = try XCTUnwrap(bitmap([(text, black)]).textContrast(in: frame))
        XCTAssertGreaterThanOrEqual(ratio, Glass.minimumContrast)
    }

    func testLightGreyTextOnWhiteFails() throws {
        let ratio = try XCTUnwrap(bitmap([(text, grey999)]).textContrast(in: frame))
        XCTAssertLessThan(ratio, Glass.minimumContrast, "#999 on white is 2.85:1")
    }

    func testBlackTitleWithGreySubtitleInTheSameFrameFails() throws {
        let pixels = bitmap([(rect(60, 35, 100, 10), black), (rect(60, 52, 100, 10), grey999)])
        let ratio = try XCTUnwrap(pixels.textContrast(in: rect(50, 30, 120, 40)))
        XCTAssertLessThan(ratio, Glass.minimumContrast, "the weakest line decides, not the strongest pixel")
    }

    func testGreyTextBesideADarkCoverFailsAndBlackTextBesideItPasses() throws {
        let cover = (rect(10, 20, 44, 62), black), wide = rect(10, 20, 200, 62)
        let grey = try XCTUnwrap(bitmap([cover, (rect(70, 40, 120, 10), grey999)]).textContrast(in: wide))
        XCTAssertLessThan(grey, Glass.minimumContrast, "a cover must not vouch for the text next to it")
        let dark = try XCTUnwrap(bitmap([cover, (rect(70, 40, 120, 10), black)]).textContrast(in: wide))
        XCTAssertGreaterThanOrEqual(dark, Glass.minimumContrast)
    }

    func testFaintTextBesideStrongTextFails() throws {
        let pixels = bitmap([(rect(60, 40, 40, 10), black), (rect(130, 40, 40, 10), 0xEA)])
        let ratio = try XCTUnwrap(pixels.textContrast(in: frame))
        XCTAssertLessThan(ratio, Glass.minimumContrast, "#eaeaea on white is 1.2:1: faint is not invisible")
    }

    func testGreyTextSixPointsFromBlackTextFails() throws {
        let pixels = bitmap([(rect(60, 40, 50, 10), black), (rect(116, 40, 50, 10), grey999)])
        let ratio = try XCTUnwrap(pixels.textContrast(in: frame))
        XCTAssertLessThan(ratio, Glass.minimumContrast, "a 6 pt gap separates two blocks; the grey one counts")
    }

    func testADarkOrnamentTouchingGreyTextDoesNotVouchForIt() throws {
        let pixels = bitmap([(rect(60, 40, 4, 10), black), (rect(67, 40, 100, 10), grey999)])
        let ratio = try XCTUnwrap(pixels.textContrast(in: frame))
        XCTAssertLessThan(ratio, Glass.minimumContrast, "3 pt apart is one block: a few dark columns do not decide it")
    }

    func testADarkRingAroundGreyTextIsNotAnAcceptableBackground() {
        let pixels = bitmap([(rect(47, 32, 126, 26), black), (frame, 255), (rect(60, 40, 100, 10), grey999)])
        XCTAssertNil(pixels.textContrast(in: frame), "outside black, inside white: not one background")
        XCTAssertFalse(Glass.isLegible(.staticText, frame, strip: rect(0, 30, 300, 40), pixels: pixels))
    }

    func testTheBlursGradientIsNotTextAndBlackTextOnItPasses() throws {
        let gradient: (Int) -> UInt8 = { UInt8(255 - $0 / 3) }
        XCTAssertNil(bitmap([], background: gradient).textContrast(in: frame), "no ink: nothing to accept")
        let ratio = try XCTUnwrap(bitmap([(text, black)], background: gradient).textContrast(in: frame))
        XCTAssertGreaterThanOrEqual(ratio, Glass.minimumContrast)
    }

    func testLabelsOnADarkFillAreMeasuredAgainstTheFill() throws {
        let fill = (rect(40, 25, 140, 40), UInt8(0x22)), inside = rect(50, 30, 120, 25)
        let grey = try XCTUnwrap(bitmap([fill, (rect(60, 40, 100, 10), 0x55)]).textContrast(in: inside))
        XCTAssertLessThan(grey, Glass.minimumContrast, "#555 on #222 is about 2:1")
        let light = try XCTUnwrap(bitmap([fill, (rect(60, 40, 100, 10), 255)]).textContrast(in: inside))
        XCTAssertGreaterThanOrEqual(light, Glass.minimumContrast)
    }

    func testALabelOnItsOwnTintedChipIsNotMeasuredAgainstThePage() {
        let chip = rect(60, 38, 40, 18)    // frame == chip: white page outside, tint inside
        let pixels = bitmap([(chip, 0xC8), (rect(68, 42, 24, 8), 0x40)])
        XCTAssertNil(pixels.textContrast(in: chip), "outside white, inside tint: not one background, so no verdict")
    }

    func testTheFramesOriginIsSubtractedBeforeMeasuring() throws {
        let pixels = bitmap([(text, black)], origin: CGPoint(x: 100, y: 50))
        let ratio = try XCTUnwrap(pixels.textContrast(in: frame.offsetBy(dx: 100, dy: 50)))
        XCTAssertGreaterThanOrEqual(ratio, Glass.minimumContrast)
    }

    func testNoPixelsOrAnEmptyFrameFailsClosed() {
        let strip = rect(0, 20, 300, 60)
        XCTAssertFalse(Glass.isLegible(.staticText, frame, strip: strip, pixels: nil))
        XCTAssertNil(bitmap([(text, black)]).textContrast(in: rect(500, 500, 10, 10)))
        XCTAssertFalse(Glass.isLegible(.staticText, frame, strip: .null, pixels: bitmap([(text, black)])))
    }

    func testOnlyOneLabelReachingIntoTheStripIsAccepted() {
        let pixels = bitmap([(text, black)])
        let strip = rect(0, 30, 300, 40)
        XCTAssertTrue(Glass.isLegible(.staticText, frame, strip: strip, pixels: pixels))
        XCTAssertFalse(Glass.isLegible(.button, frame, strip: strip, pixels: pixels), "a button's fill is not its label")
        XCTAssertFalse(Glass.isLegible(.other, frame, strip: strip, pixels: pixels), "a container is not text")
        XCTAssertFalse(Glass.isLegible(.staticText, rect(0, 0, 300, 80), strip: strip, pixels: pixels), "too tall")
        // frame is y 35...55: its overlap with the strip is the strip's top edge to 55.
        XCTAssertTrue(Glass.isLegible(.staticText, frame, strip: rect(0, 48, 300, 40), pixels: pixels), "7 pt in the strip")
        XCTAssertTrue(Glass.isLegible(.staticText, frame, strip: rect(0, 51, 300, 40), pixels: pixels), "exactly 4 pt in the strip")
        XCTAssertFalse(Glass.isLegible(.staticText, frame, strip: rect(0, 52, 300, 40), pixels: pixels), "3 pt in the strip: too little")
        XCTAssertFalse(Glass.isLegible(.staticText, frame, strip: rect(0, 60, 300, 40), pixels: pixels), "not in the strip")
        XCTAssertFalse(Glass.isLegible(.staticText, frame, strip: rect(0, 48, 300, 40), pixels: bitmap([(text, grey999)])), "weak text, 7 pt in")
    }

    func testUnderTheBarOnlyWhatTheBlurCoversIsExempt() {
        let strip = rect(0, 70, 300, 24)
        let tall = rect(40, 10, 140, 100)   // a combined row that reaches into the bar
        let above = bitmap([(rect(60, 20, 100, 10), black)])
        XCTAssertTrue(Glass.isExemptUnderBar(tall, strip: strip, pixels: above), "black text above the strip")
        let grey = bitmap([(rect(60, 20, 100, 10), grey999), (rect(60, 80, 100, 10), black)])
        XCTAssertFalse(Glass.isExemptUnderBar(tall, strip: strip, pixels: grey), "grey text 50 pt above the blur is reported")
        let underBlur = bitmap([(rect(60, 80, 100, 10), grey999)])
        XCTAssertTrue(Glass.isExemptUnderBar(tall, strip: strip, pixels: underBlur), "text only under the blur: nothing to measure above")
        XCTAssertTrue(Glass.isExemptUnderBar(rect(50, 75, 100, 15), strip: strip, pixels: nil), "wholly inside the strip")
        XCTAssertFalse(Glass.isExemptUnderBar(tall, strip: strip, pixels: nil), "a part above the strip and no pixels: not exempt")
        XCTAssertEqual(Glass.partAboveStrip(tall, strip: strip), rect(40, 10, 140, 60))
        XCTAssertNil(Glass.partAboveStrip(rect(50, 68, 100, 15), strip: strip), "2 pt above the strip is too little to measure")
    }

    func testAFilledCoverAboveTheStripHasNoTextToMeasure() {
        let cover = rect(10, 20, 44, 62)
        let pixels = bitmap([(cover, black)])
        XCTAssertNil(pixels.textContrast(in: cover), "strict: the fill is not a background of its own")
        XCTAssertNil(pixels.textContrast(in: cover, strict: false), "the fill is its own background: no ink")
        XCTAssertTrue(Glass.isExemptUnderBar(cover, strip: rect(0, 70, 300, 24), pixels: pixels))
    }

    /// The audit gives a cover's letter the frame of the whole cover: the letter is judged, not the cover's edges.
    func testACoversLetterIsMeasuredAgainstTheCover() {
        let cover = rect(10, 20, 44, 62), letter = rect(24, 43, 16, 16), blur = rect(10, 78, 44, 4)
        let dark: UInt8 = 0x50, white: UInt8 = 255
        XCTAssertTrue(Glass.isCoverLetterLegible(cover, pixels: bitmap([(cover, dark), (letter, white), (blur, 0x58)])))
        XCTAssertFalse(Glass.isCoverLetterLegible(cover, pixels: bitmap([(cover, dark), (letter, 0x70)])), "a weak letter")
        XCTAssertFalse(Glass.isCoverLetterLegible(cover, pixels: bitmap([(cover, grey999), (letter, white)])), "a pale cover")
        XCTAssertFalse(Glass.isCoverLetterLegible(cover, pixels: bitmap([(cover, dark)])), "no letter to measure")
        XCTAssertFalse(Glass.isCoverLetterLegible(cover, pixels: nil))
    }

    /// A bitmap of 1 px anti-aliased strokes (half, full, half coverage) of `ink` on `paper`, like thin footnote text.
    private func thinText(ink: UInt8, paper: UInt8, rows: Range<Int> = 40..<50) -> Pixels {
        let width = 300, height = 120
        var rgba = [UInt8](repeating: paper, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width { set(&rgba, width, x, y, paper) }
        }
        func blend(_ coverage: Double) -> UInt8 { UInt8((Double(paper) + (Double(ink) - Double(paper)) * coverage).rounded()) }
        for stroke in 0..<12 {
            for y in rows {
                set(&rgba, width, 60 + stroke * 8, y, blend(0.5))
                set(&rgba, width, 61 + stroke * 8, y, blend(1))
                set(&rgba, width, 62 + stroke * 8, y, blend(0.5))
            }
        }
        return Pixels(rgba: rgba, width: width, height: height, scale: 1)
    }

    // Evidence behind the two calibration tests below (diagnostic runs 44150220287, Settings footer "Translation
    // happens on your iPhone..."): the footer's text is #4D4D4D on white, 8.45:1. Ink-ratio histogram of the whole
    // footer frame (ratios 1.12-1.5: 3948 pixels, 1.5-2: 1233, 2-3: 1975, 3-4: 1458, 4-5: 990, 5-6: 884, 6-8: 3907,
    // 8+: 6881; p50 6.19, p75 8.06, p90 8.45); scrolled clear of the bar every block reads 8.45. Cut at the blur
    // strip the weakest block, a line whose tips alone reached the cut, read 4.26 at p75 (4.88 at p90) and its
    // strongest pixel was 5.57. The estimator was fine; the cut line is a partial line. It is therefore read at its
    // strongest pixel (openBottom) and still counts: 5.57 passes, a real #999 stays 2.85.
    func testThinAntiAliasedDarkGreyTextReadsAtItsRealContrast() throws {
        // #4D4D4D on #F2F2F2 is 7.6:1 (the Settings footers measure 8.45:1 on white, #4D4D4D); one third of the
        // ink pixels are full strength, the rest anti-aliased. The estimator must not read it below 4.5.
        let ratio = try XCTUnwrap(thinText(ink: 0x4D, paper: 0xF2).textContrast(in: frame))
        XCTAssertGreaterThanOrEqual(ratio, Glass.minimumContrast)
        XCTAssertLessThan(try XCTUnwrap(thinText(ink: 0x99, paper: 0xF2).textContrast(in: frame)), Glass.minimumContrast,
                          "#999 stays low however thin")
    }

    func testALineCutByThePartsBottomEdgeIsReadAtItsStrongestPixel() throws {
        let part = rect(50, 35, 120, 28)
        // A full line, and below it the anti-aliased tips of the next line with a few stems at full strength
        // (what the strip's cut leaves of the footer): the strongest pixel is #4D4D4D, 8.45:1 on white.
        var blocks: [Block] = [(rect(60, 40, 100, 10), black), (rect(60, 60, 100, 3), 0xB0)]
        for stem in stride(from: 60, to: 160, by: 8) { blocks.append((rect(stem, 60, 1, 3), 0x4D)) }
        let withStems = try XCTUnwrap(bitmap(blocks).textContrast(in: part, strict: false, openBottom: true))
        XCTAssertGreaterThanOrEqual(withStems, Glass.minimumContrast)
        // Tips alone, none of them strong (0xB0 is 2.2:1), do not reach 4.5: reported, never exempted.
        let tipsOnly = bitmap([(rect(60, 40, 100, 10), black), (rect(60, 60, 100, 3), 0xB0)])
        XCTAssertLessThan(try XCTUnwrap(tipsOnly.textContrast(in: part, strict: false, openBottom: true)), Glass.minimumContrast)
        XCTAssertNil(bitmap([]).textContrast(in: part, strict: false, openBottom: true), "no ink at all: nothing to measure")
    }

    func testGreyLinesCutInTheMiddleOfTheirGlyphsFail() throws {
        let strip = rect(0, 63, 300, 24), frame = rect(50, 35, 120, 40)
        for grey in [grey999, UInt8(0xBB)] {
            let pixels = bitmap([(rect(60, 58, 100, 14), grey)])   // glyph rows 58..72, cut at 63
            let part = try XCTUnwrap(Glass.partAboveStrip(frame, strip: strip))
            XCTAssertLessThan(try XCTUnwrap(pixels.textContrast(in: part, strict: false, openBottom: true)), Glass.minimumContrast)
            XCTAssertFalse(Glass.isExemptUnderBar(frame, strip: strip, pixels: pixels), "grey \(grey) cut mid-glyph is reported")
        }
    }

    func testAGreyLineWhoseBottomReachesTheCutIsNotExempt() throws {
        let strip = rect(0, 63, 300, 24), frame = rect(50, 35, 120, 40)   // the frame crosses the strip edge
        let pixels = bitmap([(rect(60, 55, 100, 15), grey999)])           // #999, 2.85:1, runs from 55 to 70
        let ratio = try XCTUnwrap(pixels.textContrast(in: Glass.partAboveStrip(frame, strip: strip) ?? .null,
                                                       strict: false, openBottom: true))
        XCTAssertLessThan(ratio, Glass.minimumContrast, "the cut line counts: #999 stays 2.85")
        XCTAssertFalse(Glass.isExemptUnderBar(frame, strip: strip, pixels: pixels), "a weak line at the cut is reported")
        let strong = bitmap([(rect(60, 55, 100, 15), black)])
        XCTAssertTrue(Glass.isExemptUnderBar(frame, strip: strip, pixels: strong))
    }

    func testTheEdgeOfAWhiteCellInsideTheFrameIsNotText() throws {
        // Grey footer text whose frame reaches 3 px into the white cell above it.
        let surface = (rect(0, 33, 300, 87), UInt8(0xE0)), part = rect(20, 30, 200, 40)
        let ratio = try XCTUnwrap(bitmap([surface, (rect(30, 45, 120, 10), black)]).textContrast(in: part, strict: false))
        XCTAssertGreaterThanOrEqual(ratio, Glass.minimumContrast)
        XCTAssertNil(bitmap([surface]).textContrast(in: part, strict: false), "the edge alone is no text")
        let faint = try XCTUnwrap(bitmap([surface, (rect(30, 45, 60, 10), 0xC8)]).textContrast(in: part, strict: false))
        XCTAssertLessThan(faint, Glass.minimumContrast, "a faint short run that does not span the frame is still text")
    }

    func testTextOnGreySurfaceBesideAWhiteCellIsMeasuredAgainstTheSurface() throws {
        let surface = (rect(0, 30, 300, 90), UInt8(0xE0)), part = rect(20, 30, 200, 40)   // part touches the white above
        let strong = try XCTUnwrap(bitmap([surface, (rect(30, 45, 120, 10), black)]).textContrast(in: part, strict: false))
        XCTAssertGreaterThanOrEqual(strong, Glass.minimumContrast)
        let weak = try XCTUnwrap(bitmap([surface, (rect(30, 45, 120, 10), grey999)]).textContrast(in: part, strict: false))
        XCTAssertLessThan(weak, Glass.minimumContrast, "#999 on #e0e0e0 is about 2.2:1")
    }

    func testAMixedFrameIsJudgedByItsWeakestLine() {
        // Strong text above, weak text inside the strip, one frame: the weak line decides; the strong one does not vouch for it.
        let pixels = bitmap([(rect(60, 20, 100, 10), black), (rect(60, 40, 100, 10), grey999)])
        XCTAssertFalse(Glass.isLegible(.staticText, rect(50, 15, 120, 40), strip: rect(0, 38, 300, 40), pixels: pixels))
    }

    /// A list row in the strip: judged by its weakest text, never by its chevron or its separators.
    func testARowIsMeasuredWithoutItsChevronSeparatorsAndCorners() throws {
        let window = rect(0, 0, 300, 120), row = rect(16, 30, 268, 60)
        let furniture: [Block] = [(rect(32, 30, 252, 1), 0xE6), (rect(32, 89, 252, 1), 0xE6), (rect(262, 55, 8, 12), 0xC4),
                                  (rect(16, 78, 12, 12), 0xD0)]
        let title: Block = (rect(32, 42, 100, 10), black)
        let good = bitmap(furniture + [title, (rect(32, 66, 80, 8), 0x4D)])
        XCTAssertGreaterThanOrEqual(try XCTUnwrap(Glass.rowContrast(row, window: window, pixels: good)), Glass.minimumContrast)
        let weakLevel = bitmap(furniture + [title, (rect(32, 66, 80, 8), grey999)])
        XCTAssertLessThan(try XCTUnwrap(Glass.rowContrast(row, window: window, pixels: weakLevel)), Glass.minimumContrast)
        let weakState = bitmap(furniture + [title, (rect(190, 42, 60, 10), grey999)])
        XCTAssertLessThan(try XCTUnwrap(Glass.rowContrast(row, window: window, pixels: weakState)), Glass.minimumContrast,
                          "the state at the row's end counts")
        XCTAssertNil(Glass.rowContrast(row, window: window, pixels: bitmap(furniture)), "no text is no proof")
        XCTAssertNil(Glass.rowContrast(row, window: window, pixels: nil))
    }

    func testOnlyARowInTheStripAndClearOfTheBarRestsThere() {
        let strip = rect(0, 60, 300, 32), bar = rect(0, 92, 300, 28)
        XCTAssertTrue(Glass.restsInStrip(rect(16, 20, 268, 60), strip: strip, bars: bar))
        XCTAssertFalse(Glass.restsInStrip(rect(16, 0, 268, 62), strip: strip, bars: bar), "2 pt are not enough")
        XCTAssertFalse(Glass.restsInStrip(rect(16, 40, 268, 60), strip: strip, bars: bar), "under the bar: the other rule")
        XCTAssertFalse(Glass.restsInStrip(rect(16, 40, 268, 40), strip: .null, bars: .null))
    }

    func testTheInkOfAnIconIsMeasuredWhole() {
        let frame = rect(50, 30, 47, 47)
        let icon: [Block] = [(rect(56, 36, 34, 34), 0x55), (rect(66, 46, 12, 14), 255)]
        XCTAssertEqual(bitmap(icon).inkExtent(in: frame), CGSize(width: 34, height: 34))
        XCTAssertNil(bitmap([]).inkExtent(in: frame))
    }

    /// A sentence row of the verb page: a short label, then longer lines. The label is the first line, whole.
    func testAShortLabelAboveALongerLineIsTheFirstLine() {
        let frame = rect(20, 10, 260, 90)
        let letters: [Block] = [(rect(20, 16, 8, 11), black), (rect(30, 20, 40, 7), black), (rect(20, 36, 230, 16), black)]
        XCTAssertEqual(bitmap(letters).firstLineInkHeight(in: frame, shaped: false), 11, "with its first, tall letter")
        // The dot of an i above the line is not a line.
        let dotted: [Block] = [(rect(40, 14, 5, 5), black), (rect(20, 22, 230, 16), black)]
        XCTAssertEqual(bitmap(dotted).firstLineInkHeight(in: frame, shaped: false), 16)
    }

    /// The shape is told by the frame itself: a filled capsule's corners are still left out.
    func testACapsuleBehindATextIsNotReadAsALine() {
        let frame = rect(20, 20, 200, 48)
        let page: UInt8 = 0x80
        var blocks: [Block] = []
        for y in 0..<48 {
            let rise = 24 - min(Double(y) + 0.5, 47.5 - Double(y))
            let curve = 24 - (576 - rise * rise).squareRoot()
            blocks.append((rect(20 + Int(curve.rounded()), 20 + y, 200 - 2 * Int(curve.rounded()), 1), 255))
        }
        blocks.append((rect(80, 38, 80, 12), black))
        XCTAssertEqual(bitmap(blocks, background: { _ in page }).firstLineInkHeight(in: frame, shaped: false), 12)
    }
}
