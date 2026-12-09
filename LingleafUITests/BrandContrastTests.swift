import XCTest

/// The contrast of `Brand.secondaryText` (footers, captions) on the Form backgrounds, light and dark, without
/// a screenshot. The UI test bundle cannot import the app, so the two grey values are read from the source line that
/// defines them (`Lingleaf/Views/Components.swift`); if that line changes shape, the test fails and must be updated.
final class BrandContrastTests: XCTestCase {
    private func channel(_ value: Double) -> Double {
        value <= 0.03928 ? value / 12.92 : pow((value + 0.055) / 1.055, 2.4)
    }

    private func luminance(_ red: Double, _ green: Double, _ blue: Double) -> Double {
        0.2126 * channel(red) + 0.7152 * channel(green) + 0.0722 * channel(blue)
    }

    private func ratio(_ first: Double, _ second: Double) -> Double {
        (max(first, second) + 0.05) / (min(first, second) + 0.05)
    }

    func testSecondaryTextReachesAAOnTheFormBackgrounds() throws {
        let source = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Lingleaf/Views/Components.swift")
        let text = try String(contentsOf: source, encoding: .utf8)
        let pattern = #"secondaryUIColor = dynamicUIColor\(light: UIColor\(white: ([0-9.]+), alpha: 1\), dark: UIColor\(white: ([0-9.]+), alpha: 1\)\)"#
        let match = try XCTUnwrap(text.range(of: pattern, options: .regularExpression), "Brand.secondaryUIColor changed shape")
        let numbers = text[match].components(separatedBy: CharacterSet(charactersIn: "0123456789.").inverted)
            .compactMap { Double($0) }.filter { $0 != 1 }
        XCTAssertEqual(numbers.count, 2, "expected the light and the dark grey in \(text[match])")
        let light = luminance(numbers[0], numbers[0], numbers[0]), dark = luminance(numbers[1], numbers[1], numbers[1])
        let byte = { (value: Double) in value / 255 }
        let backgrounds: [(String, Double, Double)] = [
            ("light card white", light, luminance(1, 1, 1)),
            ("light grouped #F2F2F7", light, luminance(byte(0xF2), byte(0xF2), byte(0xF7))),
            ("dark card #1C1C1E", dark, luminance(byte(0x1C), byte(0x1C), byte(0x1E))),
            ("dark grouped black", dark, luminance(0, 0, 0))
        ]
        for (name, foreground, background) in backgrounds {
            XCTAssertGreaterThanOrEqual(ratio(foreground, background), Glass.minimumContrast, "Brand.secondaryText on \(name)")
        }
    }

    /// The light and dark sRGB colors of a color set in the asset catalog (the dark one under the "dark" luminosity).
    private func colorSet(_ name: String) throws -> (light: Double, dark: Double) {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Lingleaf/Resources/Assets.xcassets/\(name).colorset/Contents.json")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        let colors = try XCTUnwrap(json["colors"] as? [[String: Any]], "\(name) has no colors")
        var light: Double?, dark: Double?
        for entry in colors {
            let appearances = entry["appearances"] as? [[String: String]] ?? []
            guard appearances.allSatisfy({ $0["appearance"] == "luminosity" }) else { continue }
            let color = try XCTUnwrap(entry["color"] as? [String: Any])
            let parts = try XCTUnwrap(color["components"] as? [String: String])
            let value = { (key: String) throws -> Double in try XCTUnwrap(Double(parts[key] ?? ""), "\(name) \(key)") }
            let lum = try luminance(value("red"), value("green"), value("blue"))
            if appearances.contains(where: { $0["value"] == "dark" }) { dark = lum } else if appearances.isEmpty { light = lum }
        }
        return (try XCTUnwrap(light, "\(name) light"), try XCTUnwrap(dark, "\(name) dark"))
    }

    /// Prominent buttons fill with the brand ink (AccentColor) and write in OnAccent: AA (≥4.5:1) in light and dark mode.
    /// System white on the dark-mode mint #8FD3BF is only 1.7:1, which is why OnAccent exists.
    func testTextOnTheBrandFillReachesAAInLightAndDarkMode() throws {
        let fill = try colorSet("AccentColor"), text = try colorSet("OnAccent")
        XCTAssertGreaterThanOrEqual(ratio(text.light, fill.light), 4.5, "OnAccent on AccentColor, light mode")
        XCTAssertGreaterThanOrEqual(ratio(text.dark, fill.dark), 4.5, "OnAccent on AccentColor, dark mode")
    }
}
