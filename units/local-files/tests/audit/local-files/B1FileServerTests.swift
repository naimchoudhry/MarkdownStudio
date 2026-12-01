import Foundation
import Testing
import WebKit
import LocalFilesContract
import LocalFiles

// local-files, Requirement 1: serving local files.

@MainActor
struct B1FileServerTests {
    typealias Unit = LocalFilesUnit

    /// A server over `access` reading from an in-memory file system.
    final class Rig {
        var files: [String: Data] = [:]
        var reads: [String] = []
        let access: B1FixedAccess
        let server: any LocalFileServing

        init(allowed: [String] = [], files: [String: Data] = [:]) {
            let access = B1FixedAccess()
            access.allowed = allowed
            self.access = access
            self.files = files
            let box = Box()
            server = Unit.makeFileServer(access: access, readFile: { url in
                box.reads.append(url.path)
                guard let data = box.files[B1Oracle.standardized(url.path)] else { throw B1FakeError() }
                return data
            })
            self.box = box
            box.files = files
        }

        final class Box { var files: [String: Data] = [:]; var reads: [String] = [] }
        let box: Box
        var readPaths: [String] { box.reads }
    }

    // clear-clause: local-files#1.1
    @Test("local-files#1.1: base URLs")
    func baseURLExamples() {
        let server = Rig().server
        let a = server.baseURL(forDocument: b1FileURL("/Users/me/Docs/note.md"))
        #expect(a == "localfile://file/Users/me/Docs/", "clause 1.1: expected localfile://file/Users/me/Docs/, got \(a)")
        let b = server.baseURL(forDocument: b1FileURL("/Users/me/My Docs/é/a.md"))
        #expect(b == "localfile://file/Users/me/My%20Docs/%C3%A9/", "clause 1.1: expected localfile://file/Users/me/My%20Docs/%C3%A9/, got \(b)")
        let c = server.baseURL(forDocument: nil)
        #expect(c == "", "clause 1.1: an untitled document has the empty base URL, got \(c.debugDescription)")
        let d = server.baseURL(forDocument: b1FileURL("/Users/me/a/../b/n.md"))
        #expect(d == "localfile://file/Users/me/b/", "clause 1.1: the folder's path is standardized, expected localfile://file/Users/me/b/, got \(d)")
    }

    // clear-clause: local-files#1.1
    @Test("local-files#1.1: property: the base URL is the encoded, standardized folder path with a trailing slash")
    func baseURLProperty() {
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let server = Rig().server
        let parts = ["Users", "me", "My Docs", "é", "a-b_c", "x.y", "😀", "日本", "Docs", "a b"]
        for _ in 0..<150 {
            let folderParts = (0..<rng.b1Int(1...5)).map { _ in rng.b1Pick(parts) }
            let folder = "/" + folderParts.joined(separator: "/")
            let document = b1FileURL(folder + "/note.md")
            let actual = server.baseURL(forDocument: document)
            let expected = B1Oracle.baseURL(forFolder: folder)
            #expect(actual == expected, "clause 1.1 (seed \(seed)): document \(document.path): expected \(expected), got \(actual)")
            #expect(actual.hasSuffix("/") && !actual.hasSuffix("note.md/") && !actual.contains("note.md"), "clause 1.1 (seed \(seed)): the base must be the folder with a trailing slash, got \(actual)")
        }
    }

    // clear-clause: local-files#1.1, local-files#1.6
    @Test("local-files#1.1: property: any folder name, even with #, ?, % or +, gives a base URL that maps back to the folder")
    func baseURLRoundTripProperty() {
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let server = Rig().server
        let parts = ["a#b", "q?x", "50%", "a+b", "a&b", "a;b", "a=b", "c:d", "e@f", "(x)", "[y]", "it's", "a,b", "$z", "a b", "é", "😀", "!", "*", "~"]
        for _ in 0..<150 {
            let folder = "/" + (0..<rng.b1Int(1...4)).map { _ in rng.b1Pick(parts) }.joined(separator: "/")
            let base = server.baseURL(forDocument: b1FileURL(folder + "/note.md"))
            guard let url = URL(string: base + "pic.png") else {
                Issue.record("clause 1.1 (seed \(seed)): base URL \(base) for \(folder) is not a valid URL")
                continue
            }
            let file = server.fileURL(for: url)
            #expect(file?.path == folder + "/pic.png", "clause 1.1/1.6 (seed \(seed)): \(base)pic.png should map to \(folder)/pic.png, got \(String(describing: file?.path))")
        }
    }

    // clear-clause: local-files#1.4
    @Test("local-files#1.4: a file inside an allowed folder is served with its contents and MIME type")
    func servesFile() {
        let png = b1Bytes(1024)
        let rig = Rig(allowed: ["/Users/me/Docs"], files: ["/Users/me/Docs/a.png": png])
        let result = rig.server.load(URL(string: "localfile://file/Users/me/Docs/a.png")!)
        #expect(result == .file(data: png, mimeType: "image/png"), "clause 1.4: expected the 1,024 byte PNG, got \(result)")
    }

    // clear-clause: local-files#1.4
    @Test("local-files#1.4: blocked, unreadable and not a local file")
    func failures() {
        let rig = Rig(allowed: [], files: ["/Users/me/Docs/a.png": b1Bytes(10)])
        #expect(rig.server.load(URL(string: "localfile://file/Users/me/Docs/a.png")!) == .blocked, "clause 1.4: with nothing allowed the file should be blocked")
        #expect(rig.readPaths.isEmpty, "clause 1.4: a blocked file must not be read, but \(rig.readPaths) were")
        rig.access.allowed = ["/Users/me/Docs"]
        #expect(rig.server.load(URL(string: "localfile://file/Users/me/Docs/b.png")!) == .unreadable, "clause 1.4: a missing file in an allowed folder should be unreadable")
        #expect(rig.server.load(URL(string: "https://example.com/a.png")!) == .notLocalFile, "clause 1.4: a web URL is not a local file")
        #expect(rig.server.load(URL(string: "file:///Users/me/Docs/a.png")!) == .notLocalFile, "clause 1.4: a file: URL is not a local file")
        #expect(rig.server.load(URL(string: "localfile://file/Users/me/Elsewhere/a.png")!) == .blocked, "clause 1.4: a file outside the allowed folder should be blocked")
        #expect(rig.server.load(URL(string: "localfile://file/Users/me/Docs/../Secret/a.png")!) == .blocked, "clause 1.4: a .. path out of the allowed folder should be blocked")
        #expect(rig.server.load(URL(string: "localfile://file/Users/me/Docs2/a.png")!) == .blocked, "clause 1.4: a sibling folder should be blocked")
        // only the missing file in the allowed folder may have been read (to find it unreadable); no blocked URL was
        #expect(rig.readPaths == ["/Users/me/Docs/b.png"], "clause 1.4: only /Users/me/Docs/b.png may be read, but \(rig.readPaths) were")
    }

    // clear-clause: local-files#1.4
    @Test("local-files#1.4: property: only files inside allowed folders are read")
    func onlyAllowedFilesAreRead() {
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let segments = ["a", "ab", "Docs", "Docs2", "x", "..", "."]
        for _ in 0..<150 {
            let allowed = (0..<rng.b1Int(0...2)).map { _ in "/" + (0..<rng.b1Int(1...2)).map { _ in rng.b1Pick(["a", "ab", "Docs", "x"]) }.joined(separator: "/") }
            let path = "/" + (0..<rng.b1Int(1...5)).map { _ in rng.b1Pick(segments) }.joined(separator: "/") + "/f.txt"
            let standardized = B1Oracle.standardized(path)
            let rig = Rig(allowed: allowed, files: [standardized: b1Bytes(5)])
            let result = rig.server.load(b1LocalFileURL(path))
            let inside = allowed.contains { B1Oracle.isInside(file: path, folder: $0) }
            if inside {
                #expect(result == .file(data: b1Bytes(5), mimeType: "text/plain"), "clause 1.4 (seed \(seed)): \(path) inside \(allowed) should be served, got \(result)")
            } else {
                #expect(result == .blocked, "clause 1.4 (seed \(seed)): \(path) outside \(allowed) should be blocked, got \(result)")
                #expect(rig.readPaths.isEmpty, "clause 1.4 (seed \(seed)): \(path) outside \(allowed) was read: \(rig.readPaths)")
            }
        }
    }

    private func run(_ handler: any WKURLSchemeHandler, _ url: URL) async -> B1FakeSchemeTask {
        let task = B1FakeSchemeTask(url: url)
        handler.webView(WKWebView(), start: task)
        _ = await b1WaitUntil { task.isDone }
        return task
    }

    // clear-clause: local-files#1.4
    @Test("local-files#1.4: the scheme handler answers as load does and calls onBlocked only for blocked files")
    func schemeHandler() async {
        let png = b1Bytes(1024)
        let rig = Rig(allowed: ["/Users/me/Docs"], files: ["/Users/me/Docs/a.png": png, "/Users/me/Private/s.png": png])
        var blocked = 0
        let handler = rig.server.makeSchemeHandler(onBlocked: { blocked += 1 })

        let ok = await run(handler, URL(string: "localfile://file/Users/me/Docs/a.png")!)
        #expect(ok.finished && ok.failure == nil, "clause 1.4: the file should be served, failure \(String(describing: ok.failure))")
        #expect(ok.received == png, "clause 1.4: expected the file's bytes, got \(ok.received.count) bytes")
        #expect(ok.response?.mimeType == "image/png", "clause 1.4: expected MIME image/png, got \(String(describing: ok.response?.mimeType))")
        #expect(blocked == 0, "clause 1.4: onBlocked must not be called for a served file")

        let missing = await run(handler, URL(string: "localfile://file/Users/me/Docs/b.png")!)
        #expect((missing.failure as? URLError)?.code == .fileDoesNotExist, "clause 1.4: a missing file should fail with fileDoesNotExist, got \(String(describing: missing.failure))")
        #expect(blocked == 0, "clause 1.4: onBlocked must not be called for a missing file in an allowed folder")

        let outside = await run(handler, URL(string: "localfile://file/Users/me/Private/s.png")!)
        #expect((outside.failure as? URLError)?.code == .noPermissionsToReadFile, "clause 1.4: a blocked file should fail with noPermissionsToReadFile, got \(String(describing: outside.failure))")
        #expect(blocked == 1, "clause 1.4: onBlocked should be called once, was called \(blocked) times")
        #expect(outside.received.isEmpty, "clause 1.4: a blocked file must not send data")

        let web = await run(handler, URL(string: "https://example.com/a.png")!)
        #expect((web.failure as? URLError)?.code == .badURL, "clause 1.4: another URL should fail with badURL, got \(String(describing: web.failure))")
        #expect(blocked == 1, "clause 1.4: onBlocked must not be called for another URL")
    }

    // clear-clause: local-files#1.5
    @Test("local-files#1.5: MIME types of extensions")
    func mimeExamples() {
        let expected = ["png": "image/png", "JPG": "image/jpeg", "css": "text/css", "svg": "image/svg+xml", "js": "text/javascript",
                        "xyz123": "application/octet-stream", "": "application/octet-stream"]
        for (ext, mime) in expected {
            let actual = Unit.mimeType(forPathExtension: ext)
            #expect(actual == mime, "clause 1.5: \(ext.debugDescription) expected \(mime), got \(actual)")
        }
    }

    // clear-clause: local-files#1.5
    @Test("local-files#1.5: property: the MIME type is UTType's preferred one for the lowercased extension, whatever the case")
    func mimeProperty() {
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let known = ["png", "jpg", "jpeg", "gif", "svg", "css", "js", "json", "html", "htm", "txt", "pdf", "woff", "woff2", "ttf", "mp4", "webp", "ico", "md", "csv", "xml", "mov", "mp3", "wav", "zip", "heic", "tiff", "bmp"]
        for _ in 0..<150 {
            let base = rng.b1Chance(75) ? rng.b1Pick(known) : String((0..<rng.b1Int(1...8)).map { _ in rng.b1Pick(Array("abcdefghijklmnopqrstuvwxyz0123456789")) })
            let ext = String(base.map { rng.b1Chance(50) ? Character($0.uppercased()) : $0 })
            let expected = B1Oracle.mimeType(forPathExtension: ext)
            let actual = Unit.mimeType(forPathExtension: ext)
            #expect(actual == expected, "clause 1.5 (seed \(seed)): \(ext) expected \(expected), got \(actual)")
        }
    }

    // clear-clause: local-files#1.5
    @Test("local-files#1.5: a file is served with the MIME type of its extension, not of its contents")
    func mimeFromExtensionOnly() {
        let jpegBytes = Data([0xFF, 0xD8, 0xFF, 0xE0, 0, 0x10, 0x4A, 0x46, 0x49, 0x46])
        let rig = Rig(allowed: ["/Users/me/Docs"], files: ["/Users/me/Docs/a.png": jpegBytes, "/Users/me/Docs/noext": jpegBytes, "/Users/me/Docs/b.JPG": Data([1])])
        #expect(rig.server.load(URL(string: "localfile://file/Users/me/Docs/a.png")!) == .file(data: jpegBytes, mimeType: "image/png"), "clause 1.5: JPEG bytes in a .png file are still image/png")
        #expect(rig.server.load(URL(string: "localfile://file/Users/me/Docs/noext")!) == .file(data: jpegBytes, mimeType: "application/octet-stream"), "clause 1.5: a file without an extension is application/octet-stream")
        #expect(rig.server.load(URL(string: "localfile://file/Users/me/Docs/b.JPG")!) == .file(data: Data([1]), mimeType: "image/jpeg"), "clause 1.5: JPG is image/jpeg")
    }

    // clear-clause: local-files#1.6
    @Test("local-files#1.6: localfile: URLs map to files, other URLs to nil")
    func fileURLMapping() {
        let server = Rig().server
        let a = server.fileURL(for: URL(string: "localfile://file/Users/me/My%20Docs/a.png")!)
        #expect(a?.path == "/Users/me/My Docs/a.png" && a?.isFileURL == true, "clause 1.6: expected /Users/me/My Docs/a.png, got \(String(describing: a))")
        #expect(server.fileURL(for: URL(string: "file:///Users/me/a.png")!) == nil, "clause 1.6: a file: URL must map to nil")
        #expect(server.fileURL(for: URL(string: "https://example.com/a.png")!) == nil, "clause 1.6: an https: URL must map to nil")
        #expect(server.fileURL(for: URL(string: "http://file/Users/me/a.png")!) == nil, "clause 1.6: an http: URL must map to nil")
        let b = server.fileURL(for: URL(string: "localfile://file/Users/me/%C3%A9/%F0%9F%98%80.png")!)
        #expect(b?.path == "/Users/me/é/😀.png", "clause 1.6: expected /Users/me/é/😀.png, got \(String(describing: b?.path))")
    }

    // clear-clause: local-files#1.6
    @Test("local-files#1.6: property: paths round trip through localfile: URLs; other schemes map to nil")
    func fileURLProperty() {
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let server = Rig().server
        let parts = ["a", "My Docs", "é", "😀", "a#b", "q?x", "50%", "a+b", "x.y", "日本"]
        for _ in 0..<150 {
            let path = "/" + (0..<rng.b1Int(1...5)).map { _ in rng.b1Pick(parts) }.joined(separator: "/")
            let url = b1LocalFileURL(path)
            #expect(server.fileURL(for: url)?.path == path, "clause 1.6 (seed \(seed)): \(url.absoluteString) should map to \(path), got \(String(describing: server.fileURL(for: url)?.path))")
            let scheme = rng.b1Pick(["file", "http", "https", "ftp", "data", "about", "x-other", "localfiles"])
            let other = URL(string: "\(scheme)://file\(url.path.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? "")")!
            #expect(server.fileURL(for: other) == nil, "clause 1.6 (seed \(seed)): \(other.absoluteString) should map to nil")
        }
    }
}
