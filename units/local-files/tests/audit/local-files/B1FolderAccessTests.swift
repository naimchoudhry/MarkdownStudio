import AppKit
import Foundation
import Testing
import LocalFilesContract
import LocalFiles

// local-files, Requirement 2: folder access.

@MainActor
struct B1FolderAccessTests {
    typealias Unit = LocalFilesUnit

    struct Rig {
        var defaults: UserDefaults
        var bookmarks: B1FakeBookmarks
        var chooser: B1FakeChooser
        var access: any FolderAccessing
    }

    func rig(stored: [String: Data] = [:], bookmarks: B1FakeBookmarks = B1FakeBookmarks()) -> Rig {
        let defaults = b1MakeDefaults()
        if !stored.isEmpty { defaults.set(stored, forKey: FolderAccessStorage.bookmarksKey) }
        let chooser = B1FakeChooser()
        return Rig(defaults: defaults, bookmarks: bookmarks, chooser: chooser,
                   access: Unit.makeFolderAccess(defaults: defaults, bookmarks: bookmarks, chooser: chooser))
    }

    // clear-clause: local-files#2.1
    @Test("local-files#2.1: a file is inside a folder by path prefix and slash")
    func insideExamples() {
        let bookmarks = B1FakeBookmarks()
        let r = rig(stored: ["/Users/me/Docs": bookmarks.token(for: "/Users/me/Docs")], bookmarks: bookmarks)
        #expect(r.access.canRead(b1FileURL("/Users/me/Docs/images/a.png")), "clause 2.1: /Users/me/Docs/images/a.png should be inside /Users/me/Docs")
        #expect(!r.access.canRead(b1FileURL("/Users/me/Docs")), "clause 2.1: /Users/me/Docs itself should not be inside /Users/me/Docs")
        #expect(!r.access.canRead(b1FileURL("/Users/me/Docs2/a.png")), "clause 2.1: /Users/me/Docs2/a.png must not count as inside /Users/me/Docs")
        #expect(!r.access.canRead(b1FileURL("/Users/me/Doc/a.png")), "clause 2.1: /Users/me/Doc/a.png is outside")
        #expect(!r.access.canRead(b1FileURL("/Users/me/Docs/../Other/a.png")), "clause 2.1: a .. path that leaves the folder is outside once standardized")
        #expect(r.access.canRead(b1FileURL("/Users/me/Docs/x/../a.png")), "clause 2.1: a .. path that stays inside is inside once standardized")
    }

    // clear-clause: local-files#2.1
    @Test("local-files#2.1: the root folder holds every file")
    func rootFolder() {
        let bookmarks = B1FakeBookmarks()
        let r = rig(stored: ["/": bookmarks.token(for: "/")], bookmarks: bookmarks)
        #expect(r.access.canRead(b1FileURL("/Users/me/Docs/a.png")), "clause 2.1: every file is inside /")
        #expect(r.access.canRead(b1FileURL("/a.png")), "clause 2.1: /a.png is inside /")
    }

    // clear-clause: local-files#2.1
    @Test("local-files#2.1: property: inside-ness agrees with the standardized-prefix rule")
    func insideProperty() {
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let segments = ["a", "ab", "a.b", "b", "My Docs", "é", "Docs", "Docs2", "x"]
        for _ in 0..<150 {
            let folderParts = (0..<rng.b1Int(0...3)).map { _ in rng.b1Pick(segments) }
            let folder = "/" + folderParts.joined(separator: "/")
            var fileParts: [String] = []
            if rng.b1Chance(70) { fileParts = folderParts }
            if rng.b1Chance(30), !fileParts.isEmpty { fileParts.removeLast() }
            for _ in 0..<rng.b1Int(0...3) { fileParts.append(rng.b1Chance(15) ? rng.b1Pick(["..", "."]) : rng.b1Pick(segments)) }
            let file = "/" + fileParts.joined(separator: "/")
            let bookmarks = B1FakeBookmarks()
            let r = rig(stored: [folder: bookmarks.token(for: folder)], bookmarks: bookmarks)
            let expected = B1Oracle.isInside(file: file, folder: folder)
            let actual = r.access.canRead(b1FileURL(file))
            #expect(actual == expected, "clause 2.1 (seed \(seed)): file \(file) in folder \(folder): expected \(expected), got \(actual)")
        }
    }

    // clear-clause: local-files#2.2
    @Test("local-files#2.2: a folder allowed in this run is allowed without reading the bookmarks again")
    func allowedInThisRun() {
        let bookmarks = B1FakeBookmarks()
        let r = rig(stored: ["/Users/me/Docs": bookmarks.token(for: "/Users/me/Docs")], bookmarks: bookmarks)
        #expect(r.access.canRead(b1FileURL("/Users/me/Docs/a.png")), "clause 2.2: first read should be allowed from the stored bookmark")
        let resolved = bookmarks.resolveCalls.count
        r.defaults.removeObject(forKey: FolderAccessStorage.bookmarksKey)
        for name in ["b.png", "images/c.png", "deep/er/d.png"] {
            #expect(r.access.canRead(b1FileURL("/Users/me/Docs/\(name)")), "clause 2.2: \(name) should be allowed without the stored bookmarks")
        }
        #expect(bookmarks.resolveCalls.count == resolved, "clause 2.2: bookmarks were resolved again (\(bookmarks.resolveCalls.count) calls, expected \(resolved))")
        #expect(r.chooser.calls.isEmpty, "clause 2.2: the user was asked again")
    }

    // clear-clause: local-files#2.2
    @Test("local-files#2.2: a folder allowed by the user stays allowed in this run without stored bookmarks")
    func allowedByUserInThisRun() async {
        let r = rig()
        r.chooser.result = b1FileURL("/Users/me/Docs")
        #expect(await r.access.requestAccess(startingAt: b1FileURL("/Users/me/Docs"), in: nil), "clause 2.2: the user chose a folder")
        r.defaults.removeObject(forKey: FolderAccessStorage.bookmarksKey)
        #expect(r.access.canRead(b1FileURL("/Users/me/Docs/a.png")), "clause 2.2: the chosen folder should stay allowed")
        #expect(r.bookmarks.resolveCalls.isEmpty, "clause 2.2: no stored bookmark needed reading, got \(r.bookmarks.resolveCalls.count) calls")
    }

    // clear-clause: local-files#2.3
    @Test("local-files#2.3: a stored bookmark is resolved, started and allowed for the run")
    func storedBookmark() {
        let bookmarks = B1FakeBookmarks()
        let r = rig(stored: ["/Users/me/Docs": bookmarks.token(for: "/Users/me/Docs")], bookmarks: bookmarks)
        #expect(r.access.canRead(b1FileURL("/Users/me/Docs/a.png")), "clause 2.3: images under a bookmarked folder should load without asking")
        #expect(bookmarks.startCalls.map { $0.standardizedFileURL.path } == ["/Users/me/Docs"], "clause 2.3: expected access started once for /Users/me/Docs, got \(bookmarks.startCalls)")
        #expect(!r.access.canRead(b1FileURL("/Users/me/Other/a.png")), "clause 2.3: a file outside the bookmarked folder must not be allowed")
        #expect(!r.access.canRead(b1FileURL("/Users/me/Docs2/a.png")), "clause 2.3: a sibling folder with the same prefix must not be allowed")
        #expect(r.chooser.calls.isEmpty, "clause 2.3: the user must not be asked")
    }

    // clear-clause: local-files#2.3
    @Test("local-files#2.3: no stored bookmarks allow nothing and start nothing")
    func noBookmarks() {
        let bookmarks = B1FakeBookmarks()
        let r = rig(bookmarks: bookmarks)
        #expect(!r.access.canRead(b1FileURL("/Users/me/Docs/a.png")), "clause 2.3: nothing is allowed without bookmarks")
        #expect(bookmarks.startCalls.isEmpty, "clause 2.3: access started without any bookmark: \(bookmarks.startCalls)")
    }

    // clear-clause: local-files#2.4
    @Test("local-files#2.4: a broken bookmark is removed and the answer is not allowed")
    func brokenOnly() {
        let bookmarks = B1FakeBookmarks()
        let r = rig(stored: ["/Users/me/Docs": bookmarks.brokenToken(for: "/Users/me/Docs")], bookmarks: bookmarks)
        #expect(!r.access.canRead(b1FileURL("/Users/me/Docs/a.png")), "clause 2.4: a broken bookmark must not allow the file")
        #expect(b1Bookmarks(in: r.defaults)["/Users/me/Docs"] == nil, "clause 2.4: the broken entry should be removed, defaults hold \(b1Bookmarks(in: r.defaults).keys.sorted())")
    }

    // clear-clause: local-files#2.4
    @Test("local-files#2.4: a bookmark whose access can't be started is removed")
    func unstartable() {
        let bookmarks = B1FakeBookmarks()
        bookmarks.unstartable = ["/Users/me/Docs"]
        let r = rig(stored: ["/Users/me/Docs": bookmarks.token(for: "/Users/me/Docs")], bookmarks: bookmarks)
        #expect(!r.access.canRead(b1FileURL("/Users/me/Docs/a.png")), "clause 2.4: a bookmark that can't start must not allow the file")
        #expect(b1Bookmarks(in: r.defaults)["/Users/me/Docs"] == nil, "clause 2.4: the entry should be removed")
    }

    // clear-clause: local-files#2.4
    @Test("local-files#2.4: a broken entry and a good enclosing one: allowed, good one kept, broken one removed if tried")
    func brokenAndGood() {
        let bookmarks = B1FakeBookmarks()
        let broken = bookmarks.brokenToken(for: "/Users/me/Docs")
        let r = rig(stored: ["/Users/me/Docs": broken, "/Users/me": bookmarks.token(for: "/Users/me")], bookmarks: bookmarks)
        #expect(r.access.canRead(b1FileURL("/Users/me/Docs/a.png")), "clause 2.4: the good bookmark for /Users/me should allow the file")
        let left = b1Bookmarks(in: r.defaults)
        #expect(left["/Users/me"] != nil, "clause 2.4: the good entry must be kept, defaults hold \(left.keys.sorted())")
        let tried = bookmarks.resolveCalls.contains(broken)
        #expect((left["/Users/me/Docs"] == nil) == tried, "clause 2.4: the broken entry was \(tried ? "tried and should be removed" : "not tried and should stay"), defaults hold \(left.keys.sorted())")
    }

    // clear-clause: local-files#2.4
    @Test("local-files#2.4: property: bad entries that were tried are removed, good ones stay, unrelated ones are untouched")
    func entriesProperty() {
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let levels = ["/", "/Users", "/Users/me", "/Users/me/Docs", "/Users/me/Docs/sub"]
        for _ in 0..<120 {
            let bookmarks = B1FakeBookmarks()
            var stored: [String: Data] = [:]
            var kind: [String: String] = [:]
            for folder in levels + ["/Users/other", "/Users/me/Elsewhere"] where rng.b1Chance(60) {
                switch rng.b1Pick(["good", "broken", "unstartable"]) {
                case "good": stored[folder] = bookmarks.token(for: folder); kind[folder] = "good"
                case "broken": stored[folder] = bookmarks.brokenToken(for: folder); kind[folder] = "broken"
                default: stored[folder] = bookmarks.token(for: folder); bookmarks.unstartable.insert(folder); kind[folder] = "bad"
                }
            }
            let r = rig(stored: stored, bookmarks: bookmarks)
            let file = "/Users/me/Docs/sub/a.png"
            let enclosing = stored.keys.filter { B1Oracle.isInside(file: file, folder: $0) }
            let anyGood = enclosing.contains { kind[$0] == "good" }
            let allowed = r.access.canRead(b1FileURL(file))
            let left = b1Bookmarks(in: r.defaults)
            #expect(allowed == anyGood, "clause 2.4 (seed \(seed)): expected allowed=\(anyGood), got \(allowed) for \(kind)")
            for (folder, token) in stored {
                let isEnclosing = enclosing.contains(folder)
                let tried = bookmarks.resolveCalls.contains(token)
                if kind[folder] == "good" {
                    #expect(left[folder] != nil, "clause 2.4 (seed \(seed)): good entry \(folder) was removed; entries \(kind)")
                } else if !isEnclosing {
                    #expect(left[folder] != nil && !tried, "clause 2.4 (seed \(seed)): unrelated entry \(folder) was touched; entries \(kind)")
                } else if !anyGood {
                    #expect(left[folder] == nil, "clause 2.4 (seed \(seed)): bad entry \(folder) was not removed though nothing allowed the file; entries \(kind)")
                } else {
                    #expect((left[folder] == nil) == tried, "clause 2.4 (seed \(seed)): bad entry \(folder) tried=\(tried) but stored=\(left[folder] != nil); entries \(kind)")
                }
            }
        }
    }

    // clear-clause: local-files#2.5
    @Test("local-files#2.5: a stale bookmark allows the folder and is replaced under the same key")
    func staleBookmark() {
        let bookmarks = B1FakeBookmarks()
        let stale = bookmarks.token(for: "/Users/me/Docs", stale: true)
        let r = rig(stored: ["/Users/me/Docs": stale], bookmarks: bookmarks)
        #expect(r.access.canRead(b1FileURL("/Users/me/Docs/a.png")), "clause 2.5: a stale bookmark must not deny access")
        let left = b1Bookmarks(in: r.defaults)
        #expect(left["/Users/me/Docs"] != nil && left["/Users/me/Docs"] != stale, "clause 2.5: expected a fresh bookmark under /Users/me/Docs, got \(String(describing: left["/Users/me/Docs"]))")
        #expect(bookmarks.created.map { $0.standardizedFileURL.path } == ["/Users/me/Docs"], "clause 2.5: expected one fresh bookmark for /Users/me/Docs, got \(bookmarks.created)")
        #expect(left.count == 1, "clause 2.5: expected one entry, got \(left.keys.sorted())")
    }

    // clear-clause: local-files#2.5
    @Test("local-files#2.5: a stale bookmark still allows the folder when a fresh one can't be made")
    func staleBookmarkWithoutRefresh() {
        let bookmarks = B1FakeBookmarks()
        bookmarks.failsCreating = true
        let r = rig(stored: ["/Users/me/Docs": bookmarks.token(for: "/Users/me/Docs", stale: true)], bookmarks: bookmarks)
        #expect(r.access.canRead(b1FileURL("/Users/me/Docs/a.png")), "clause 2.5: failing to refresh a stale bookmark must not deny access")
    }

    // clear-clause: local-files#2.5
    @Test("local-files#2.5: a stale bookmark that moved is stored under the resolved folder's path")
    func staleBookmarkMoved() {
        let bookmarks = B1FakeBookmarks()
        let stale = bookmarks.token(for: "/Users/me/Moved", stale: true)
        let r = rig(stored: ["/Users/me/Docs": stale], bookmarks: bookmarks)
        _ = r.access.canRead(b1FileURL("/Users/me/Docs/a.png"))
        let left = b1Bookmarks(in: r.defaults)
        #expect(left["/Users/me/Moved"] != nil && left["/Users/me/Moved"] != stale, "clause 2.5: expected a fresh bookmark under /Users/me/Moved, defaults hold \(left.keys.sorted())")
    }

    // clear-clause: local-files#2.6
    @Test("local-files#2.6: choosing a folder allows it at once and stores its bookmark")
    func requestAccessChosen() async {
        let r = rig()
        r.chooser.result = b1FileURL("/Users/me")
        let result = await r.access.requestAccess(startingAt: b1FileURL("/Users/me/Docs"), in: nil)
        #expect(result, "clause 2.6: choosing a folder should return true")
        #expect(r.access.canRead(b1FileURL("/Users/me/Docs/a.png")), "clause 2.6: /Users/me/Docs/a.png should be allowed after choosing /Users/me")
        let stored = b1Bookmarks(in: r.defaults)
        #expect(stored.keys.sorted() == ["/Users/me"], "clause 2.6: defaults should gain \"/Users/me\", hold \(stored.keys.sorted())")
        if let data = stored["/Users/me"] {
            #expect(r.bookmarks.created.count == 1 && (try? r.bookmarks.resolve(data).url.path) == "/Users/me", "clause 2.6: the stored bookmark should be one made for /Users/me")
        }
        #expect(r.chooser.calls.count == 1, "clause 2.6: expected one panel, got \(r.chooser.calls.count)")
    }

    // clear-clause: local-files#2.6
    @Test("local-files#2.6: the panel starts at the given folder with the specified prompt and message, on the window")
    func requestAccessPanel() async {
        _ = NSApplication.shared
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 100, height: 100), styleMask: [.titled], backing: .buffered, defer: true)
        let r = rig()
        r.chooser.result = nil
        _ = await r.access.requestAccess(startingAt: b1FileURL("/Users/me/Docs"), in: window)
        _ = await r.access.requestAccess(startingAt: b1FileURL("/Users/me/Other"), in: nil)
        #expect(r.chooser.calls.count == 2, "clause 2.6: expected two panels, got \(r.chooser.calls.count)")
        guard r.chooser.calls.count == 2 else { return }
        let message = "Allow Markdown Studio to show images from this folder and the folders inside it. If the document's images are elsewhere, choose a folder that contains them."
        for call in r.chooser.calls {
            #expect(call.prompt == "Allow", "clause 2.6: prompt expected \"Allow\", got \(call.prompt.debugDescription)")
            #expect(call.message == message, "clause 2.6: message expected \(message.debugDescription), got \(call.message.debugDescription)")
        }
        #expect(r.chooser.calls[0].folder.standardizedFileURL.path == "/Users/me/Docs" && r.chooser.calls[0].window === window, "clause 2.6: first panel should start at /Users/me/Docs on the window")
        #expect(r.chooser.calls[1].folder.standardizedFileURL.path == "/Users/me/Other" && r.chooser.calls[1].window == nil, "clause 2.6: second panel should start at /Users/me/Other without a window")
    }

    // clear-clause: local-files#2.6
    @Test("local-files#2.6: cancelling stores nothing, allows nothing and reports false")
    func requestAccessCancelled() async {
        let r = rig()
        r.chooser.result = nil
        let result = await r.access.requestAccess(startingAt: b1FileURL("/Users/me/Docs"), in: nil)
        #expect(!result, "clause 2.6: cancelling should return false")
        #expect(b1Bookmarks(in: r.defaults).isEmpty, "clause 2.6: nothing should be stored, got \(b1Bookmarks(in: r.defaults).keys.sorted())")
        #expect(r.bookmarks.created.isEmpty, "clause 2.6: no bookmark should be made")
        #expect(!r.access.canRead(b1FileURL("/Users/me/Docs/a.png")), "clause 2.6: nothing should be allowed after cancelling")
        #expect(!r.access.canRead(b1FileURL("/Users/me/a.png")), "clause 2.6: nothing should be allowed after cancelling")
    }

    // clear-clause: local-files#2.6
    @Test("local-files#2.6: choosing keeps the bookmarks stored earlier")
    func requestAccessKeepsOthers() async {
        let bookmarks = B1FakeBookmarks()
        let earlier = bookmarks.token(for: "/Users/me/Docs")
        let r = rig(stored: ["/Users/me/Docs": earlier], bookmarks: bookmarks)
        r.chooser.result = b1FileURL("/Volumes/Data/Pics")
        _ = await r.access.requestAccess(startingAt: b1FileURL("/Volumes/Data"), in: nil)
        let stored = b1Bookmarks(in: r.defaults)
        #expect(stored["/Users/me/Docs"] == earlier && stored["/Volumes/Data/Pics"] != nil, "clause 2.6: expected both folders stored, got \(stored.keys.sorted())")
    }

    // clear-clause: local-files#2.6
    @Test("local-files#2.6: the Open panel chooses exactly one folder, as a sheet or a modal panel", .disabled("BACKLOG: needs a UI scenario test; CONTRACT GAP: the real panel's configuration (one folder, no files, sheet or modal) isn't observable through makeOpenPanelChooser()"))
    func openPanelConfiguration() {}

    // clear-clause: local-files#2.7
    @Test("local-files#2.7: one folder access serves every window, and a later run reads the same bookmarks")
    func appWide() async {
        let bookmarks = B1FakeBookmarks()
        let r = rig(bookmarks: bookmarks)
        // two "windows" share the access through their file servers
        let serverA = Unit.makeFileServer(access: r.access, readFile: { _ in Data([1]) })
        let serverB = Unit.makeFileServer(access: r.access, readFile: { _ in Data([2]) })
        r.chooser.result = b1FileURL("/Users/me/Docs")
        _ = await r.access.requestAccess(startingAt: b1FileURL("/Users/me/Docs"), in: nil)
        let url = URL(string: "localfile://file/Users/me/Docs/other.png")!
        #expect(serverA.load(url) == .file(data: Data([1]), mimeType: "image/png"), "clause 2.7: window A should show the image from the allowed folder")
        #expect(serverB.load(url) == .file(data: Data([2]), mimeType: "image/png"), "clause 2.7: window B should show the image from the same folder")
        // a later run: a new access over the same defaults and bookmarks
        let later = Unit.makeFolderAccess(defaults: r.defaults, bookmarks: bookmarks, chooser: B1FakeChooser())
        #expect(later.canRead(b1FileURL("/Users/me/Docs/a.png")), "clause 2.7: the folder should stay allowed in later runs")
    }
}
