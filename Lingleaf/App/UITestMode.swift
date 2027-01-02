#if DEBUG
import Foundation

/// UI tests only (debug builds, launch arguments): the one place that decides whether the app runs in test mode, so
/// the models that make themselves from it (`AppModel`, `GrammarModel`) can never disagree. Release builds take no
/// launch arguments at all.
enum UITestMode {
    static let arguments = ProcessInfo.processInfo.arguments

    /// `-ui-testing-offline`: test mode with every request failing.
    static var isOffline: Bool { arguments.contains("-ui-testing-offline") }

    /// `-ui-testing` or `-ui-testing-offline`: fresh storage, canned answers.
    static var isOn: Bool { isOffline || arguments.contains("-ui-testing") }

    /// `-ui-testing-folder=<UUID>`: the same storage in every launch that names it. Nothing but a UUID, so it is always a new
    /// folder of the test's own.
    static var folder: UUID? {
        let name = "-ui-testing-folder="
        return arguments.first { $0.hasPrefix(name) }.flatMap { UUID(uuidString: String($0.dropFirst(name.count))) }
    }
}
#endif
