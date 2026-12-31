import Foundation

/// What is at a name, told by one read.
public enum Stored<Content> {
    /// There is no file.
    case none
    case content(Content)
    /// Its bytes were read and are no good: too many, or not text.
    case damaged
    /// There is a file and it can't be read now (locked until the device is first unlocked, a disk error): its content
    /// may be fine, so nothing may be written over it.
    case locked
}

/// Where files live. The app maps it to Application Support; tests to memory.
public protocol Storage {
    func stored(_ name: String) -> Stored<String>
    func write(_ name: String, _ content: String)
    func delete(_ name: String)
    /// Keeps a damaged file as `<name>.corrupt`, in place of an older one. Whether its name is now free.
    func setAside(_ name: String) -> Bool
}

extension Storage {
    /// The text at a name, when there is one that can be read.
    public func read(_ name: String) -> String? {
        if case .content(let text) = stored(name) { text } else { nil }
    }
}

/// The file operations that `FileStorage` and `GrammarProgressFile` share.
enum SavedFile {
    /// At most `limit` bytes of a file, so a large one is never read into memory whole.
    static func bytes(_ url: URL, limit: Int) -> Stored<Data> {
        guard let handle = try? FileHandle(forReadingFrom: url) else {
            return FileManager.default.fileExists(atPath: url.path) ? .locked : .none
        }
        defer { try? handle.close() }
        // `try?` alone would read a failure as an empty file.
        do { return .content(try handle.read(upToCount: limit) ?? Data()) } catch { return .locked }
    }

    /// One step (`rename` replaces an older copy), so a failure loses neither file.
    static func setAside(_ url: URL) -> Bool {
        rename(url.path, url.path + ".corrupt") == 0
    }
}

/// Names a `Storage` accepts: the plain names the app makes ("books.json", "book-<id>.txt").
/// A name read back from a restored backup can't reach outside the app's folder.
public enum StorageNames {
    public static func isSafe(_ name: String) -> Bool {
        !name.contains("..") && name.range(of: #"^[A-Za-z0-9][A-Za-z0-9._-]{0,127}\z"#, options: .regularExpression) != nil
    }
}

/// Files in a directory, written atomically. Only `StorageNames.isSafe` names.
public struct FileStorage: Storage {
    private let directory: URL
    private let maxBytes: Int

    public init(directory: URL, maxBytes: Int = Limits.maxBytes) {
        self.directory = directory
        self.maxBytes = maxBytes
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    }

    /// Reads at most `maxBytes`: a larger file (a restored backup, a file put there by hand) is
    /// refused rather than read into memory whole.
    public func stored(_ name: String) -> Stored<String> {
        guard StorageNames.isSafe(name) else { return .none }
        switch SavedFile.bytes(directory.appendingPathComponent(name), limit: maxBytes + 1) {
        case .none: return .none
        case .content(let data):
            guard data.count <= maxBytes, let text = String(data: data, encoding: .utf8) else { return .damaged }
            return .content(text)
        case .damaged: return .damaged
        case .locked: return .locked
        }
    }

    public func setAside(_ name: String) -> Bool {
        StorageNames.isSafe(name) && SavedFile.setAside(directory.appendingPathComponent(name))
    }

    public func write(_ name: String, _ content: String) {
        guard StorageNames.isSafe(name) else { return }
        // Atomic, and encrypted by Data Protection until the device is first unlocked after a restart.
        try? Data(content.utf8).write(
            to: directory.appendingPathComponent(name), options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        )
    }

    public func delete(_ name: String) {
        guard StorageNames.isSafe(name) else { return }
        try? FileManager.default.removeItem(at: directory.appendingPathComponent(name))
    }
}
