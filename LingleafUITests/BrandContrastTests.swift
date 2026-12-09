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

    /// The luminance of each appearance of a color set in the asset catalog, keyed by its appearances
    /// ("" for the default, then e.g. "luminosity=dark", "contrast=high", "contrast=high+luminosity=dark").
    private func colorSet(_ name: String) throws -> [String: Double] {
        let file = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Lingleaf/Resources/Assets.xcassets/\(name).colorset/Contents.json")
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [String: Any])
        let colors = try XCTUnwrap(json["colors"] as? [[String: Any]], "\(name) has no colors")
        var result: [String: Double] = [:]
        for entry in colors {
            let appearances = entry["appearances"] as? [[String: String]] ?? []
            let key = appearances.map { "\($0["appearance"] ?? "?")=\($0["value"] ?? "?")" }.sorted().joined(separator: "+")
            let color = try XCTUnwrap(entry["color"] as? [String: Any])
            let parts = try XCTUnwrap(color["components"] as? [String: String])
            let value = { (part: String) throws -> Double in try XCTUnwrap(Double(parts[part] ?? ""), "\(name) \(key) \(part)") }
            result[key] = try luminance(value("red"), value("green"), value("blue"))
        }
        return result
    }

    /// Prominent buttons fill with the brand ink (AccentColor) and write in OnAccent: AA (≥4.5:1) in every appearance
    /// the two color sets declare, which must be the same (a high-contrast fill without its own text color would go
    /// unchecked). System white on the dark-mode mint #8FD3BF is only 1.7:1, which is why OnAccent exists.
    func testTextOnTheBrandFillReachesAAInEveryAppearance() throws {
        let fill = try colorSet("AccentColor"), text = try colorSet("OnAccent")
        XCTAssertEqual(Set(fill.keys), Set(text.keys), "AccentColor and OnAccent must declare the same appearances")
        XCTAssertNotNil(fill["luminosity=dark"], "AccentColor has no dark appearance")
        for (key, background) in fill {
            let foreground = try XCTUnwrap(text[key], "OnAccent has no \(key.isEmpty ? "default" : key) appearance")
            XCTAssertGreaterThanOrEqual(ratio(foreground, background), 4.5, "OnAccent on AccentColor, \(key.isEmpty ? "default" : key)")
        }
        // The test checks the asset; this checks the code names that asset.
        let source = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Lingleaf/Views/Components.swift")
        XCTAssertTrue(try String(contentsOf: source, encoding: .utf8).contains(#"static let onInk = Color("OnAccent")"#),
                      "Brand.onInk no longer names the OnAccent color set")
    }

    /// A prominent button outside `BrandProminent` would keep the system's white label on the mint (1.7:1): the bordered
    /// prominent style may appear only in Components.swift, where `BrandProminent` pairs it with OnAccent.
    func testEveryProminentButtonUsesTheBrandStyle() throws {
        let app = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent()
            .appendingPathComponent("Lingleaf")
        let files = try XCTUnwrap(FileManager.default.enumerator(at: app, includingPropertiesForKeys: nil))
            .compactMap { $0 as? URL }.filter { $0.pathExtension == "swift" }
        XCTAssertFalse(files.isEmpty, "no Swift sources under \(app.path)")
        var outside: [String] = []
        for file in files where file.lastPathComponent != "Components.swift" {
            let lines = try String(contentsOf: file, encoding: .utf8).components(separatedBy: .newlines)
            for (index, line) in lines.enumerated() where line.contains(".borderedProminent") {
                outside.append("\(file.lastPathComponent):\(index + 1)")
            }
        }
        XCTAssertEqual(outside, [], "use .brandProminent() instead of .borderedProminent")
    }
}

