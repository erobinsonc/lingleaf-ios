import Foundation

/// Where files live. The app maps it to Application Support; tests to memory.
public protocol Storage {
    func read(_ name: String) -> String?
    func write(_ name: String, _ content: String)
    func delete(_ name: String)
    /// Why `read` gave nothing. A damaged file is set aside as `<name>.corrupt` first, so its name is free to write.
    func afterFailedRead(_ name: String) -> FailedRead
}

/// What is left at a name that could not be read.
public enum FailedRead {
    /// There is no file: none was there, or it was damaged and is now set aside.
    case free
    /// There is a file that can't be read now (locked, a disk error): writing would destroy what it holds.
    case occupied
}

extension Storage {
    /// A storage whose files can always be read when they exist.
    public func afterFailedRead(_ name: String) -> FailedRead { .free }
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
    public func read(_ name: String) -> String? {
        guard let data = data(name), data.count <= maxBytes else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// At most one byte over the limit; nil when there is no file or it can't be read now.
    private func data(_ name: String) -> Data? {
        guard StorageNames.isSafe(name),
              let handle = try? FileHandle(forReadingFrom: directory.appendingPathComponent(name)) else { return nil }
        defer { try? handle.close() }
        // `try?` alone would read a failure as an empty file.
        do { return try handle.read(upToCount: maxBytes + 1) ?? Data() } catch { return nil }
    }

    public func afterFailedRead(_ name: String) -> FailedRead {
        guard StorageNames.isSafe(name) else { return .free }
        let url = directory.appendingPathComponent(name)
        guard FileManager.default.fileExists(atPath: url.path) else { return .free }
        // Its bytes can be read, so it is the content that is no good: too large, or not text.
        guard data(name) != nil else { return .occupied }
        let aside = directory.appendingPathComponent("\(name).corrupt")
        try? FileManager.default.removeItem(at: aside)
        do { try FileManager.default.moveItem(at: url, to: aside) } catch { return .occupied }
        return .free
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
