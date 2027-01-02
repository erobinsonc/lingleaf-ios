import Foundation

/// The text of a plain-text file the learner imports (SPEC S10).
public enum ImportedText {
    /// Without the license header and footer that Project Gutenberg's files carry, for a learner who imports one.
    public static func withoutLicense(_ text: String) -> String {
        var lines = text.replacingOccurrences(of: "\r\n", with: "\n").components(separatedBy: "\n")
        func isMarker(_ line: String, _ kind: String) -> Bool {
            line.hasPrefix("*** \(kind) OF") || line.hasPrefix("***\(kind) OF")
        }
        if let start = lines.firstIndex(where: { isMarker($0, "START") }) { lines.removeSubrange(...start) }
        if let end = lines.firstIndex(where: { isMarker($0, "END") }) { lines.removeSubrange(end...) }
        return lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
