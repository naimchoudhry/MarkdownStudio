import AppKit
import Foundation
import Testing
import WebKit
import LocalFilesContract
import LocalFiles

struct B1FakeError: Error {}

/// Security-scoped bookmarks that the evidence controls: each bookmark is a token that stands for a folder.
final class B1FakeBookmarks: SecurityScopedBookmarking {
    private var folders: [Data: URL] = [:]
    private var counter = 0
    var brokenTokens: Set<Data> = []
    var staleTokens: Set<Data> = []
    /// Folders (by path) whose access can't be started.
    var unstartable: Set<String> = []
    var failsCreating = false
    var resolveCalls: [Data] = []
    var startCalls: [URL] = []
    var created: [URL] = []

    /// A token that resolves to `folder`.
    func token(for folder: String, stale: Bool = false) -> Data {
        counter += 1
        let data = Data("token-\(counter):\(folder)".utf8)
        folders[data] = URL(fileURLWithPath: folder)
        if stale { staleTokens.insert(data) }
        return data
    }

    /// A token that can't be resolved.
    func brokenToken(for folder: String) -> Data {
        let data = token(for: folder)
        brokenTokens.insert(data)
        return data
    }

    func bookmarkData(for folder: URL) throws -> Data {
        created.append(folder)
        if failsCreating { throw B1FakeError() }
        counter += 1
        let data = Data("fresh-\(counter):\(folder.path)".utf8)
        folders[data] = folder
        return data
    }

    func resolve(_ data: Data) throws -> (url: URL, isStale: Bool) {
        resolveCalls.append(data)
        guard !brokenTokens.contains(data), let url = folders[data] else { throw B1FakeError() }
        return (url, staleTokens.contains(data))
    }

    func startAccessing(_ url: URL) -> Bool {
        startCalls.append(url)
        return !unstartable.contains(url.standardizedFileURL.path)
    }
}

final class B1FakeChooser: FolderChoosing {
    struct Call { var folder: URL; var prompt: String; var message: String; var window: NSWindow? }
    var result: URL?
    var calls: [Call] = []

    func chooseFolder(startingAt folder: URL, prompt: String, message: String, in window: NSWindow?) async -> URL? {
        calls.append(Call(folder: folder, prompt: prompt, message: message, window: window))
        return result
    }
}

/// An access whose answer the evidence sets directly, to test the file server alone.
final class B1FixedAccess: FolderAccessing {
    var allowed: [String] = []
    var asked: [URL] = []
    func canRead(_ file: URL) -> Bool {
        asked.append(file)
        return allowed.contains { B1Oracle.isInside(file: file.path, folder: $0) }
    }
    func requestAccess(startingAt folder: URL, in window: NSWindow?) async -> Bool { false }
}

/// A scheme task that records what the handler does with it.
final class B1FakeSchemeTask: NSObject, WKURLSchemeTask {
    let request: URLRequest
    var response: URLResponse?
    var received = Data()
    var finished = false
    var failure: (any Error)?

    init(url: URL) { request = URLRequest(url: url) }

    func didReceive(_ response: URLResponse) { self.response = response }
    func didReceive(_ data: Data) { received.append(data) }
    func didFinish() { finished = true }
    func didFailWithError(_ error: any Error) { failure = error }
    var isDone: Bool { finished || failure != nil }
}

/// Runs `check` every few milliseconds until it holds or `seconds` pass.
func b1WaitUntil(seconds: Double = 5, _ check: () -> Bool) async -> Bool {
    let deadline = Date().addingTimeInterval(seconds)
    while Date() < deadline {
        if check() { return true }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return check()
}

/// Empties a scratch suite and removes its temporary folder when the `UserDefaults` it is attached to goes away.
final class B1SuiteCleaner {
    let name: String
    let dir: URL
    init(name: String, dir: URL) { self.name = name; self.dir = dir }
    deinit {
        UserDefaults(suiteName: name)?.removePersistentDomain(forName: name)
        try? FileManager.default.removeItem(at: dir)
    }
}

private let b1CleanerKey = UnsafeMutableRawPointer.allocate(byteCount: 1, alignment: 1)

/// A scratch `UserDefaults` suite, named by a path in its own temporary folder; both are removed when it is released.
func b1MakeDefaults() -> UserDefaults {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent("clear-audit-defaults-\(UUID().uuidString)", isDirectory: true)
    try! FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let name = dir.appendingPathComponent("suite").path
    let defaults = UserDefaults(suiteName: name)!
    defaults.removePersistentDomain(forName: name)
    objc_setAssociatedObject(defaults, b1CleanerKey, B1SuiteCleaner(name: name, dir: dir), .OBJC_ASSOCIATION_RETAIN_NONATOMIC)
    return defaults
}

func b1Bookmarks(in defaults: UserDefaults) -> [String: Data] {
    (defaults.dictionary(forKey: FolderAccessStorage.bookmarksKey) as? [String: Data]) ?? [:]
}

func b1FileURL(_ path: String) -> URL { URL(fileURLWithPath: path) }

/// A `localfile:` URL for an absolute path, percent-encoded by `URLComponents`.
func b1LocalFileURL(_ path: String) -> URL {
    var components = URLComponents()
    components.scheme = LocalFileScheme.scheme
    components.host = LocalFileScheme.host
    components.path = path
    return components.url!
}

/// Bytes of a PNG (a 1 by 1 pixel) padded with a comment chunk-free tail to `count` bytes is not needed: tests use
/// opaque bytes of the stated size where only the length matters.
func b1Bytes(_ count: Int, seed: UInt8 = 7) -> Data { Data((0..<count).map { UInt8(truncatingIfNeeded: $0 &* 31 &+ Int(seed)) }) }
