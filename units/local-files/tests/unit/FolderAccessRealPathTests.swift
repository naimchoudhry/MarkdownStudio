import AppKit
import Foundation
import Testing
import LocalFilesContract
import LocalFiles

// Builder tests (not evidence): local-files#2.1, real paths on both sides, with real symbolic links.

private final class NoBookmarks: SecurityScopedBookmarking {
    func bookmarkData(for folder: URL) throws -> Data { Data() }
    func resolve(_ data: Data) throws -> (url: URL, isStale: Bool) { throw CocoaError(.fileReadUnknown) }
    func startAccessing(_ url: URL) -> Bool { false }
}

private final class FixedChooser: FolderChoosing {
    let folder: URL
    init(_ folder: URL) { self.folder = folder }
    func chooseFolder(startingAt folder: URL, prompt: String, message: String, in window: NSWindow?) async -> URL? {
        self.folder
    }
}

/// The temporary folders the fixtures made. Each also holds its fixture's settings suite, named by a path
/// inside it so that nothing is left in `~/Library/Preferences`. They go when the test ends.
private final class Scratch {
    var roots: [(root: URL, suite: String)] = []

    deinit {
        for item in roots {
            UserDefaults(suiteName: item.suite)?.removePersistentDomain(forName: item.suite)
            try? FileManager.default.removeItem(at: item.root)
        }
    }
}

@MainActor
struct FolderAccessRealPathTests {
    private let scratch = Scratch()

    /// A temporary folder `Docs` (under `/var/folders`, a link to `/private/var/folders`) with `out → <outside>`,
    /// `latest → Docs/v2`, and the folder access with `Docs` allowed.
    private func makeFixture(allowing allowed: (URL) -> URL = { $0 }) async throws -> (docs: URL, outside: URL, access: any FolderAccessing) {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent("lf-unit-\(UUID().uuidString)")
        let docs = root.appendingPathComponent("Docs")
        let outside = root.appendingPathComponent("Outside")
        let fm = FileManager.default
        try fm.createDirectory(at: docs.appendingPathComponent("v2"), withIntermediateDirectories: true)
        try fm.createDirectory(at: outside, withIntermediateDirectories: true)
        try Data("x".utf8).write(to: outside.appendingPathComponent("hosts"))
        try Data("x".utf8).write(to: docs.appendingPathComponent("v2/a.png"))
        try fm.createSymbolicLink(at: docs.appendingPathComponent("out"), withDestinationURL: outside)
        try fm.createSymbolicLink(at: docs.appendingPathComponent("latest"), withDestinationURL: docs.appendingPathComponent("v2"))
        let suite = root.appendingPathComponent("suite").path
        let defaults = UserDefaults(suiteName: suite)!
        defaults.removePersistentDomain(forName: suite)
        scratch.roots.append((root, suite))
        let access = LocalFilesUnit.makeFolderAccess(defaults: defaults, bookmarks: NoBookmarks(), chooser: FixedChooser(allowed(docs)))
        _ = await access.requestAccess(startingAt: docs, in: nil)
        return (docs, outside, access)
    }

    @Test func linkLeadingOutsideIsNotInside() async throws {
        let f = try await makeFixture()
        #expect(!f.access.canRead(f.docs.appendingPathComponent("out/hosts")))
        #expect(!f.access.canRead(f.docs.appendingPathComponent("out/missing.png")))
        #expect(!f.access.canRead(URL(fileURLWithPath: f.docs.path + "/out/../secret.txt")))
        let server = LocalFilesUnit.makeFileServer(access: f.access) { try Data(contentsOf: $0) }
        let missing = URL(string: server.baseURL(forDocument: f.docs.appendingPathComponent("note.md")) + "out/missing.png")!
        #expect(server.load(missing) == .blocked)
    }

    @Test func linkStayingInsideIsInside() async throws {
        let f = try await makeFixture()
        #expect(f.access.canRead(f.docs.appendingPathComponent("latest/a.png")))
        #expect(f.access.canRead(f.docs.appendingPathComponent("images/missing.png")))
        #expect(!f.access.canRead(f.docs))
        #expect(!f.access.canRead(URL(fileURLWithPath: f.docs.path + "2/a.png")))
    }

    @Test func folderAllowedThroughLinkMatchesBothForms() async throws {
        // The temporary folder sits behind /var → /private/var: allow one form, ask with the other.
        let f = try await makeFixture()
        let real = f.docs.resolvingSymlinksInPath().path
        let privateForm = real.hasPrefix("/private") ? real : "/private" + real
        let shortForm = privateForm.replacingOccurrences(of: "/private", with: "", options: .anchored)
        #expect(f.access.canRead(URL(fileURLWithPath: privateForm + "/v2/a.png")))
        #expect(f.access.canRead(URL(fileURLWithPath: shortForm + "/v2/a.png")))
        let g = try await makeFixture { URL(fileURLWithPath: $0.resolvingSymlinksInPath().path) }
        #expect(g.access.canRead(g.docs.appendingPathComponent("v2/a.png")))
    }
}
