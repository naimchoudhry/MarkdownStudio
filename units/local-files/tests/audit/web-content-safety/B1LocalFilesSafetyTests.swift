import Foundation
import Testing
import LocalFilesContract
import LocalFiles

// web-content-safety, Requirement 4 (local files), as the file server and folder access keep it.

@MainActor
struct B1LocalFilesSafetyTests {
    typealias Unit = LocalFilesUnit

    // clear-clause: web-content-safety#4.1
    @Test("web-content-safety#4.1: the file server serves only files inside folders the user allowed")
    func servesOnlyAllowedFolders() async {
        let bookmarks = B1FakeBookmarks()
        let defaults = b1MakeDefaults()
        let chooser = B1FakeChooser()
        let access = Unit.makeFolderAccess(defaults: defaults, bookmarks: bookmarks, chooser: chooser)
        var reads: [String] = []
        let server = Unit.makeFileServer(access: access, readFile: { url in reads.append(url.path); return Data([1, 2, 3]) })

        // nothing allowed yet: every file is blocked and nothing is read
        for path in ["/Users/me/Docs/a.png", "/etc/hosts", "/Users/me/.ssh/id_rsa", "/"] {
            #expect(server.load(b1LocalFileURL(path)) == .blocked, "clause 4.1: \(path) must be blocked when nothing is allowed")
        }
        #expect(reads.isEmpty, "clause 4.1: nothing may be read before the user allows a folder, read \(reads)")

        // the user allows one folder
        chooser.result = b1FileURL("/Users/me/Docs")
        _ = await access.requestAccess(startingAt: b1FileURL("/Users/me/Docs"), in: nil)
        #expect(server.load(b1LocalFileURL("/Users/me/Docs/a.png")) == .file(data: Data([1, 2, 3]), mimeType: "image/png"), "clause 4.1: a file in the allowed folder should load")
        for path in ["/etc/hosts", "/Users/me/.ssh/id_rsa", "/Users/me/Docs/../.ssh/id_rsa", "/Users/me/Docs2/a.png", "/Users/me/Docs"] {
            #expect(server.load(b1LocalFileURL(path)) == .blocked, "clause 4.1: \(path) must stay blocked")
        }
        #expect(reads == ["/Users/me/Docs/a.png"], "clause 4.1: only the allowed file may be read, read \(reads)")
    }

    // clear-clause: web-content-safety#4.1
    @Test("web-content-safety#4.1: a file: URL is not served and maps to no file")
    func fileSchemeNotServed() {
        let access = B1FixedAccess()
        access.allowed = ["/"]
        let server = Unit.makeFileServer(access: access, readFile: { _ in Data([1]) })
        let url = URL(string: "file:///Users/me/Docs/a.png")!
        #expect(server.load(url) == .notLocalFile, "clause 4.1: file: access must not be given to pages, even with everything allowed")
        #expect(server.fileURL(for: url) == nil, "clause 4.1: file: URLs map to no file")
    }
}
