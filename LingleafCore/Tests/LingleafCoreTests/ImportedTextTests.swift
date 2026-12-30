import XCTest
@testable import LingleafCore

final class ImportedTextTests: XCTestCase {
    func testStripsLicenseHeaderAndFooter() {
        let raw = "The Project Gutenberg eBook\r\nLicense\r\n*** START OF THE PROJECT GUTENBERG EBOOK X ***\r\n\r\n"
            + "Chapter 1\r\n\r\nOnce upon a time.\r\n*** END OF THE PROJECT GUTENBERG EBOOK X ***\r\nMore license"
        XCTAssertEqual(ImportedText.withoutLicense(raw), "Chapter 1\n\nOnce upon a time.")
        XCTAssertEqual(ImportedText.withoutLicense("  Just a story.\n"), "Just a story.")
    }
}
