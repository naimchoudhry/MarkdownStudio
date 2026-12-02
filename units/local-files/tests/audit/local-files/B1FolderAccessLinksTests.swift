import Foundation
import Testing
import LocalFilesContract
import LocalFiles

// local-files#2.1 (REV-2): symbolic links and `..` are resolved in the file's path and in the allowed folder's path.
// The evidence builds a real folder tree with real symbolic links in a temporary folder it removes afterwards.

/// A temporary tree:
///
///     <root>/Docs/a.png, Docs/images/b.png, Docs/v2/a.png
///     <root>/Docs/out      → <root>/outside        (outside/hosts)
///     <root>/Docs/latest   → <root>/Docs/v2
///     <root>/Docs/sib      → <root>/Docs2          (Docs2/a.png)
///     <root>/Docs/up       → ..                    (relative link to <root>)
///     <root>/linkToDocs    → <root>/Docs
///     <root>/secret.txt
final class B1RealTree {
    let root: String
    private let fileManager = FileManager.default

    init() throws {
        let directory = fileManager.temporaryDirectory.appendingPathComponent("b1-links-\(UUID().uuidString)", isDirectory: true)
        root = directory.standardizedFileURL.path
        for folder in ["Docs/images", "Docs/v2", "outside", "Docs2"] {
            try fileManager.createDirectory(atPath: root + "/" + folder, withIntermediateDirectories: true)
        }
        for file in ["Docs/a.png", "Docs/images/b.png", "Docs/v2/a.png", "outside/hosts", "Docs2/a.png", "secret.txt"] {
            try Data("x:\(file)".utf8).write(to: URL(fileURLWithPath: root + "/" + file))
        }
        try fileManager.createSymbolicLink(atPath: root + "/Docs/out", withDestinationPath: root + "/outside")
        try fileManager.createSymbolicLink(atPath: root + "/Docs/latest", withDestinationPath: root + "/Docs/v2")
        try fileManager.createSymbolicLink(atPath: root + "/Docs/sib", withDestinationPath: root + "/Docs2")
        try fileManager.createSymbolicLink(atPath: root + "/Docs/up", withDestinationPath: "..")
        try fileManager.createSymbolicLink(atPath: root + "/linkToDocs", withDestinationPath: root + "/Docs")
    }

    func path(_ relative: String) -> String { root + "/" + relative }

    func remove() { try? fileManager.removeItem(atPath: root) }
}

@MainActor
struct B1FolderAccessLinksTests {
    typealias Unit = LocalFilesUnit

    struct Rig {
        var access: any FolderAccessing
        var server: any LocalFileServing
        var reads: ReadLog
    }

    final class ReadLog { var paths: [String] = [] }

    /// A folder access with `folders` allowed through stored bookmarks (keys are the paths as given), and a file
    /// server over it that really reads files.
    func rig(allowing folders: [String]) -> Rig {
        let bookmarks = B1FakeBookmarks()
        let defaults = b1MakeDefaults()
        var stored: [String: Data] = [:]
        for folder in folders { stored[folder] = bookmarks.token(for: folder) }
        defaults.set(stored, forKey: FolderAccessStorage.bookmarksKey)
        let access = Unit.makeFolderAccess(defaults: defaults, bookmarks: bookmarks, chooser: B1FakeChooser())
        let log = ReadLog()
        let server = Unit.makeFileServer(access: access, readFile: { url in
            log.paths.append(url.path)
            return try Data(contentsOf: url)
        })
        return Rig(access: access, server: server, reads: log)
    }

    private func readPaths(_ rig: Rig) -> [String] { rig.reads.paths }

    // clear-clause: local-files#2.1
    @Test("local-files#2.1: a link inside an allowed folder that leads outside it is refused: Docs/out/hosts is blocked")
    func linkLeadingOutsideIsBlocked() throws {
        let tree = try B1RealTree()
        defer { tree.remove() }
        let r = rig(allowing: [tree.path("Docs")])
        let hosts = tree.path("Docs/out/hosts")
        #expect(!r.access.canRead(b1FileURL(hosts)), "clause 2.1: \(hosts) leads through a link to \(tree.path("outside/hosts")), outside \(tree.path("Docs")), but canRead said inside")
        let result = r.server.load(b1LocalFileURL(hosts))
        #expect(result == .blocked, "clause 2.1: load(localfile://file\(hosts)) expected .blocked, got \(result)")
        #expect(!readPaths(r).contains { $0.contains("outside") }, "clause 2.1: the file behind the link was read: \(readPaths(r))")
    }

    // clear-clause: local-files#2.1
    @Test("local-files#2.1: a missing file behind such a link is blocked, not unreadable")
    func missingFileBehindLinkIsBlocked() throws {
        let tree = try B1RealTree()
        defer { tree.remove() }
        let r = rig(allowing: [tree.path("Docs")])
        let missing = tree.path("Docs/out/missing.png")
        #expect(!r.access.canRead(b1FileURL(missing)), "clause 2.1: \(missing) is judged by where its enclosing folder really is (\(tree.path("outside"))), outside Docs")
        let result = r.server.load(b1LocalFileURL(missing))
        #expect(result == .blocked, "clause 2.1: load(localfile://file\(missing)) expected .blocked, not .unreadable, got \(result)")
    }

    // clear-clause: local-files#2.1
    @Test("local-files#2.1: '..' applies after the link: Docs/out/../secret.txt is not inside Docs")
    func dotDotAfterLink() throws {
        let tree = try B1RealTree()
        defer { tree.remove() }
        let r = rig(allowing: [tree.path("Docs")])
        let file = tree.path("Docs/out/../secret.txt")
        #expect(!r.access.canRead(b1FileURL(file)), "clause 2.1: \(file) is \(tree.path("secret.txt")) once the link is followed and '..' applied, outside Docs, but canRead said inside")
        let result = r.server.load(b1LocalFileURL(file))
        #expect(result == .blocked, "clause 2.1: expected .blocked, got \(result)")
        // the same path without the link is inside Docs
        #expect(r.access.canRead(b1FileURL(tree.path("Docs/images/../a.png"))), "clause 2.1: Docs/images/../a.png is inside Docs")
    }

    // clear-clause: local-files#2.1
    @Test("local-files#2.1: a link to another folder inside the allowed one is inside: Docs/latest/a.png")
    func linkInsideIsInside() throws {
        let tree = try B1RealTree()
        defer { tree.remove() }
        let r = rig(allowing: [tree.path("Docs")])
        let file = tree.path("Docs/latest/a.png")
        #expect(r.access.canRead(b1FileURL(file)), "clause 2.1: \(file) leads to \(tree.path("Docs/v2/a.png")), inside Docs, but canRead said outside")
        let result = r.server.load(b1LocalFileURL(file))
        if case .file(let data, let mime) = result {
            #expect(String(decoding: data, as: UTF8.self) == "x:Docs/v2/a.png" && mime == "image/png", "clause 2.1: expected the contents of Docs/v2/a.png as image/png, got \(data.count) bytes, \(mime)")
        } else {
            Issue.record("clause 2.1: load of \(file) expected .file, got \(result)")
        }
    }

    // clear-clause: local-files#2.1
    @Test("local-files#2.1: a missing file behind a link that stays inside is unreadable, not blocked")
    func missingFileBehindInsideLink() throws {
        let tree = try B1RealTree()
        defer { tree.remove() }
        let r = rig(allowing: [tree.path("Docs")])
        let result = r.server.load(b1LocalFileURL(tree.path("Docs/latest/missing.png")))
        #expect(result == .unreadable, "clause 2.1: Docs/latest/missing.png is inside Docs and missing: expected .unreadable, got \(result)")
    }

    // clear-clause: local-files#2.1
    @Test("local-files#2.1: a link to a sibling folder with the same prefix does not count as inside: Docs/sib/a.png")
    func siblingPrefixThroughLink() throws {
        let tree = try B1RealTree()
        defer { tree.remove() }
        let r = rig(allowing: [tree.path("Docs")])
        #expect(!r.access.canRead(b1FileURL(tree.path("Docs/sib/a.png"))), "clause 2.1: Docs/sib/a.png is Docs2/a.png, which must not count as inside Docs")
        #expect(!r.access.canRead(b1FileURL(tree.path("Docs2/a.png"))), "clause 2.1: Docs2/a.png must not count as inside Docs")
        #expect(!r.access.canRead(b1FileURL(tree.path("Docs/up/secret.txt"))), "clause 2.1: Docs/up/secret.txt is the root's secret.txt (a relative link to ..), outside Docs")
    }

    // clear-clause: local-files#2.1
    @Test("local-files#2.1: the allowed folder's own path is resolved too: a folder allowed through a link holds the real folder's files")
    func allowedFolderThroughLink() throws {
        let tree = try B1RealTree()
        defer { tree.remove() }
        let r = rig(allowing: [tree.path("linkToDocs")])
        #expect(r.access.canRead(b1FileURL(tree.path("Docs/a.png"))), "clause 2.1: Docs/a.png is inside linkToDocs, which is Docs")
        #expect(r.access.canRead(b1FileURL(tree.path("linkToDocs/images/b.png"))), "clause 2.1: linkToDocs/images/b.png is inside linkToDocs")
        #expect(!r.access.canRead(b1FileURL(tree.path("Docs/out/hosts"))), "clause 2.1: Docs/out/hosts leads outside Docs")
        #expect(!r.access.canRead(b1FileURL(tree.path("secret.txt"))), "clause 2.1: secret.txt is outside Docs")
        #expect(!r.access.canRead(b1FileURL(tree.path("Docs"))), "clause 2.1: the folder itself is not inside")
        #expect(!r.access.canRead(b1FileURL(tree.path("linkToDocs"))), "clause 2.1: the folder itself, through its link, is not inside")
    }

    // clear-clause: local-files#2.1
    @Test("local-files#2.1: a folder under the temporary folder is inside through both /var and /private/var")
    func varAndPrivateVar() throws {
        let tree = try B1RealTree()
        defer { tree.remove() }
        let root = tree.root
        let privateForm = root.hasPrefix("/private/") ? root : "/private" + root
        let varForm = root.hasPrefix("/private/") ? String(root.dropFirst("/private".count)) : root
        try #require(FileManager.default.fileExists(atPath: privateForm + "/Docs/a.png") && FileManager.default.fileExists(atPath: varForm + "/Docs/a.png"),
                     "the temporary folder is expected to be reachable by both its /var and its /private/var path")
        for (allowed, asked) in [(varForm, privateForm), (privateForm, varForm), (varForm, varForm), (privateForm, privateForm)] {
            let r = rig(allowing: [allowed + "/Docs"])
            #expect(r.access.canRead(b1FileURL(asked + "/Docs/a.png")), "clause 2.1: \(asked)/Docs/a.png should be inside \(allowed)/Docs")
            #expect(!r.access.canRead(b1FileURL(asked + "/Docs2/a.png")), "clause 2.1: \(asked)/Docs2/a.png must not be inside \(allowed)/Docs")
        }
    }

    // clear-clause: local-files#2.1
    @Test("local-files#2.1: the root folder holds every file, links or not")
    func rootHoldsEverythingThroughLinks() throws {
        let tree = try B1RealTree()
        defer { tree.remove() }
        let r = rig(allowing: ["/"])
        #expect(r.access.canRead(b1FileURL(tree.path("Docs/out/hosts"))), "clause 2.1: every file is inside /")
    }

    // clear-clause: local-files#2.1
    @Test("local-files#2.1: property: inside-ness agrees with the real-path rule over generated paths with links and '..'", .timeLimit(.minutes(2)))
    func realPathProperty() throws {
        let tree = try B1RealTree()
        defer { tree.remove() }
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let folders = ["Docs", "Docs/latest", "linkToDocs", "Docs/images", "outside", "Docs/out", "Docs2", "Docs/up/Docs"].map { tree.path($0) }
        let names = ["Docs", "Docs2", "outside", "out", "latest", "v2", "images", "up", "sib", "linkToDocs", "a.png", "b.png", "hosts", "secret.txt", "missing.png", "..", ".."]
        var checked = 0, inside = 0
        // at least 150 cases, and go on until both answers have turned up 20 times, whatever the seed
        while (checked < 150 || inside < 20 || checked - inside < 20) && checked < 3000 {
            let folder = rng.b1Pick(folders)
            // half the paths start in the allowed folder, the others at the root of the tree
            var file = rng.b1Chance(50) ? B1Oracle.realPath(folder) : tree.root
            if file != tree.root, rng.b1Chance(30) { file = folder }
            for _ in 0..<rng.b1Int(1...4) {
                let name = rng.b1Pick(names)
                // keep away from '..' after a name that doesn't exist: the clause doesn't say how that resolves
                if name == ".." && B1Oracle.existingRealPath(file) == nil { continue }
                file += "/" + name
            }
            let r = rig(allowing: [folder])
            let expected = B1Oracle.isInsideReal(file: file, folder: folder)
            let actual = r.access.canRead(b1FileURL(file))
            checked += 1
            if expected { inside += 1 }
            #expect(actual == expected, "clause 2.1 (seed \(seed)): file \(file) in folder \(folder): expected \(expected), got \(actual)")
        }
        #expect(inside >= 20 && checked - inside >= 20, "the generator should produce both inside and outside files (seed \(seed)): \(inside) of \(checked) inside")
    }
}
