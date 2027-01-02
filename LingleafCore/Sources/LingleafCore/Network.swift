import Foundation
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

public struct HttpResponse: Sendable {
    public let status: Int
    public let body: Data

    public init(status: Int, body: Data) {
        self.status = status
        self.body = body
    }

    public init(status: Int, text: String) {
        self.init(status: status, body: Data(text.utf8))
    }

    public var text: String { String(decoding: body, as: UTF8.self) }
}

/// Minimal HTTP abstraction so network code stays testable without a server.
public protocol HttpFetcher: Sendable {
    func get(_ url: String) async throws -> HttpResponse
}

public struct NetworkError: Error, Equatable {
    public let message: String

    public init(_ message: String) { self.message = message }
}

/// Wraps a closure; handy for tests and previews.
public struct ClosureFetcher: HttpFetcher {
    private let handler: @Sendable (String) async throws -> HttpResponse

    public init(_ handler: @escaping @Sendable (String) async throws -> HttpResponse) {
        self.handler = handler
    }

    public func get(_ url: String) async throws -> HttpResponse { try await handler(url) }
}

/// Size caps for anything read into memory. Even long novels (Middlemarch) are
/// under 2 MB of plain text.
public enum Limits {
    /// Largest answer or imported file accepted.
    public static let maxBytes = 10 * 1024 * 1024
}

/// Checks JSON nesting without parsing it: a deeply nested answer (`[[[[…`) can't
/// exhaust the parser. Real answers nest fewer than 10 levels.
public enum JSONGuard {
    public static let maxDepth = 64

    public static func isShallow(_ data: Data, maxDepth: Int = maxDepth) -> Bool {
        var depth = 0
        var inString = false
        var escaped = false
        for byte in data {
            if inString {
                if escaped { escaped = false } else if byte == 0x5C { escaped = true } else if byte == 0x22 { inString = false }
                continue
            }
            switch byte {
            case 0x22: inString = true
            case 0x5B, 0x7B:
                depth += 1
                if depth > maxDepth { return false }
            case 0x5D, 0x7D:
                depth -= 1
                if depth < 0 { return false }
            default: break
            }
        }
        return true
    }
}

/// The only host the app talks to (see README). A request or redirect anywhere else is refused,
/// so even a compromised host can't send the app to a server of the attacker's choosing.
public enum Hosts {
    public static let allowed: Set<String> = ["api.dictionaryapi.dev"]
    /// Redirects followed at most, each one HTTPS and to an allowed host.
    public static let maxRedirects = 5

    /// Whether `url` is HTTPS to one of `allowed` (exact host, default port).
    public static func isAllowed(_ url: URL?, in allowed: Set<String> = Hosts.allowed) -> Bool {
        guard let url, url.scheme == "https", url.user == nil, let host = url.host?.lowercased(),
              url.port == nil || url.port == 443 else { return false }
        return allowed.contains(host)
    }
}

extension CharacterSet {
    /// ASCII letters and digits: what stays as it is in a word put in a URL. (`.alphanumerics` also
    /// keeps letters of every script, which would leave "café" as it is in the address.)
    static let asciiAlphanumerics = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
}

/// HTTPS-only fetcher for the allowed hosts. Anything else is refused before any connection is made,
/// redirects elsewhere are not followed, and responses larger than `maxBytes` are cut off with an error.
/// No cookies and no disk cache: what the learner looks up stays off the disk.
public struct URLSessionFetcher: HttpFetcher {
    private let maxBytes: Int
    private let allowedHosts: Set<String>

    public init(maxBytes: Int = Limits.maxBytes, allowedHosts: Set<String> = Hosts.allowed) {
        self.maxBytes = maxBytes
        self.allowedHosts = allowedHosts
    }

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.httpCookieAcceptPolicy = .never
        configuration.httpShouldSetCookies = false
        configuration.urlCache = nil
        return URLSession(configuration: configuration)
    }()

    /// Gets the whole body in one go (not byte by byte). 30 s without data times out; cancelling the calling
    /// task cancels the request.
    public func get(_ url: String) async throws -> HttpResponse {
        guard let address = URL(string: url), Hosts.isAllowed(address, in: allowedHosts) else {
            throw NetworkError("Only HTTPS to the app's hosts is allowed")
        }
        var request = URLRequest(url: address, timeoutInterval: 30)
        request.setValue(Self.defaultUserAgent, forHTTPHeaderField: "User-Agent")
        let data: Data
        let response: URLResponse
        let guardian = RequestGuard(maxBytes: maxBytes, allowedHosts: allowedHosts)
        do {
            (data, response) = try await Self.session.data(for: request, delegate: guardian)
        } catch let error as URLError {
            throw guardian.tooLarge ? NetworkError("Response too large") : Self.networkError(error)
        }
        guard data.count <= maxBytes else { throw NetworkError("Response too large") }
        return HttpResponse(status: (response as? HTTPURLResponse)?.statusCode ?? 0, body: data)
    }

    /// "Lingleaf/0.3.0 (+…)": the release asking, from the app's own bundle (digits and dots only).
    static func userAgent(version: String?) -> String {
        let clean = String((version ?? "").filter { $0.isASCII && ($0.isNumber || $0 == ".") }.prefix(20))
        return "Lingleaf/\(clean.isEmpty ? "0" : clean) (+https://github.com/erobinsonc/lingleaf-ios)"
    }

    static let defaultUserAgent = userAgent(version: Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String)

    static func networkError(_ error: URLError) -> Error {
        error.code == .cancelled ? CancellationError() : NetworkError(error.localizedDescription)
    }
}

/// Cancels the request once its body passes `maxBytes`; allows only
/// redirects that stay on HTTPS and the allowed hosts, at most `Hosts.maxRedirects`.
private final class RequestGuard: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    private let maxBytes: Int
    private let allowedHosts: Set<String>
    private var redirects = 0
    private var observation: NSKeyValueObservation?
    /// Set (on the KVO thread) when the body passed `maxBytes` and the request was cancelled for it.
    private let lock = NSLock()
    private var exceeded = false
    var tooLarge: Bool { lock.withLock { exceeded } }

    init(maxBytes: Int, allowedHosts: Set<String>) {
        self.maxBytes = maxBytes
        self.allowedHosts = allowedHosts
    }

    /// A refused redirect returns the 3xx itself, which callers treat as "not available".
    func urlSession(
        _ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
        newRequest request: URLRequest
    ) async -> URLRequest? {
        let count = lock.withLock { redirects += 1; return redirects }
        guard count <= Hosts.maxRedirects, Hosts.isAllowed(request.url, in: allowedHosts) else { return nil }
        return request
    }

    func urlSession(_ session: URLSession, didCreateTask task: URLSessionTask) {
        let maxBytes = Int64(maxBytes)
        observation = task.progress.observe(\.completedUnitCount) { [weak self, weak task] value, _ in
            if value.completedUnitCount > maxBytes {
                self?.lock.withLock { self?.exceeded = true }
                task?.cancel()
            }
        }
    }
}
