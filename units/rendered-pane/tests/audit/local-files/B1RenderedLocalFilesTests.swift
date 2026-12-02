import Foundation
import Testing
import WebKit
import LocalFilesContract
import RenderedPaneContract
import RenderedPane

// local-files, Requirements 1 (the pane's part), 3 and 4, and web-content-safety#4.1 (with its REV-2 example), through a rendered editor host.

@MainActor
struct B1RenderedLocalFilesTests {
    func makeServer(allowed: [String] = ["/Users/me/Docs"]) -> B1FakeFileServer {
        let server = B1FakeFileServer()
        server.allowed = allowed
        server.files["/Users/me/Docs/images/photo.png"] = b1PNG
        server.files["/Users/me/Docs/a.png"] = b1PNG
        server.files["/Users/me/Docs/css/site.css"] = Data("body { color: rgb(1, 2, 3); }".utf8)
        return server
    }

    private func imagesLoaded(_ host: B1Host, _ selector: String = "img") async -> Bool {
        let value = try? await host.call("const imgs = Array.from(document.querySelectorAll('\(selector)')); return imgs.length > 0 && imgs.every(i => i.complete && i.naturalWidth > 0)")
        return value as? Bool ?? false
    }

    // clear-clause: local-files#1.2
    @Test("local-files#1.2: a Markdown document's relative image resolves against its folder; the src and the Markdown are untouched", .timeLimit(.minutes(1)))
    func markdownImages() async throws {
        let server = makeServer()
        let host = B1Host(content: .markdown, documentPath: "/Users/me/Docs/note.md", server: server)
        await host.show("![p](images/photo.png)")
        let loaded = await b1WaitUntil { await imagesLoaded(host) }
        #expect(loaded, "clause 1.2: images/photo.png should load, requests \(server.requests)")
        #expect(server.requests.contains("localfile://file/Users/me/Docs/images/photo.png"), "clause 1.2: expected a request for localfile://file/Users/me/Docs/images/photo.png, got \(server.requests)")
        let src = try await host.string("return document.querySelector('#editor img').getAttribute('src')")
        #expect(src == "images/photo.png", "clause 1.2: the src must not be rewritten, got \(src.debugDescription)")
        _ = await b1WaitUntil(seconds: 0.2) { false }
        #expect(host.changes.isEmpty, "clause 1.2: showing a document must not write Markdown, got \(host.changes)")
    }

    // clear-clause: local-files#1.2
    @Test("local-files#1.2: the base is removed for an untitled document and follows a changed document URL", .timeLimit(.minutes(1)))
    func markdownBaseFollowsDocument() async throws {
        let server = makeServer()
        let host = B1Host(content: .markdown, documentPath: nil, server: server)
        await host.show("![p](images/photo.png)")
        _ = await b1WaitUntil(seconds: 0.3) { false }
        let untitled = try await host.string("return document.querySelector('#editor img').src")
        #expect(!untitled.hasPrefix("localfile:"), "clause 1.2: an untitled document has no base, but the image resolved to \(untitled)")
        #expect(server.requests.isEmpty, "clause 1.2: no local file should be requested for an untitled document, got \(server.requests)")
        host.host.setDocumentURL(URL(fileURLWithPath: "/Users/me/Docs/note.md"))
        let resolved = await b1WaitUntil { ((try? await host.string("return document.querySelector('#editor img').src")) ?? "") == "localfile://file/Users/me/Docs/images/photo.png" }
        #expect(resolved, "clause 1.2: after saving into /Users/me/Docs the image should resolve there")
        host.host.setDocumentURL(nil)
        let removed = await b1WaitUntil { !(((try? await host.string("return document.querySelector('#editor img').src")) ?? "").hasPrefix("localfile:")) }
        #expect(removed, "clause 1.2: the base should be removed again for an untitled document")
    }

    // clear-clause: local-files#1.3, web-content-safety#4.1
    @Test("local-files#1.3: an HTML page loads with the document's base URL, so its relative files resolve against the folder", .timeLimit(.minutes(1)))
    func htmlBase() async throws {
        let server = makeServer()
        let host = B1Host(content: .html(runsScripts: false), documentPath: "/Users/me/Docs/page.html", server: server)
        await host.show("<!doctype html><html><head><link rel=\"stylesheet\" href=\"css/site.css\"></head><body><p>Hi</p><img src=\"a.png\"></body></html>")
        let sheet = await b1WaitUntil { ((try? await host.call("return getComputedStyle(document.body).color === 'rgb(1, 2, 3)'")) as? Bool) == true }
        #expect(sheet, "clause 1.3: css/site.css should load as localfile://file/Users/me/Docs/css/site.css, requests \(server.requests)")
        #expect(server.requests.contains("localfile://file/Users/me/Docs/css/site.css"), "clause 1.3: expected a request for the stylesheet, got \(server.requests)")
        let images = await b1WaitUntil { await imagesLoaded(host) }
        #expect(images, "clause 1.3: a.png should load once /Users/me/Docs is allowed (web-content-safety#4.1), requests \(server.requests)")
        let scheme = host.webView.url?.scheme
        #expect(scheme == "localfile", "clause 1.3: the page must not be loaded from a file: URL, its URL is \(String(describing: host.webView.url))")
        #expect(host.webView.url?.absoluteString.hasPrefix("localfile://file/Users/me/Docs/") == true, "clause 1.3: the page's URL should be the document's base URL, got \(String(describing: host.webView.url))")
    }

    // clear-clause: web-content-safety#4.1
    @Test("web-content-safety#4.1: a page can't read the user's files through file: URLs", .timeLimit(.minutes(1)))
    func fileSchemeImages() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent("b1-audit-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try b1PNG.write(to: directory.appendingPathComponent("a.png"))
        let server = makeServer()
        let documents = [("html", RenderedContent.html(runsScripts: true), "<!doctype html><html><body><img id=\"f\" src=\"\(directory.appendingPathComponent("a.png").absoluteString)\"><img id=\"l\" src=\"a.png\"></body></html>"),
                         ("html scripts off", RenderedContent.html(runsScripts: false), "<!doctype html><html><body><img id=\"f\" src=\"\(directory.appendingPathComponent("a.png").absoluteString)\"><img id=\"l\" src=\"a.png\"></body></html>")]
        for (name, content, source) in documents {
            let host = B1Host(content: content, documentPath: "/Users/me/Docs/page.html", server: server)
            await host.show(source)
            let local = await b1WaitUntil { ((try? await host.call("const i = document.getElementById('l'); return i.complete && i.naturalWidth > 0")) as? Bool) == true }
            #expect(local, "clause 4.1 (\(name)): <img src=\"a.png\"> should load once /Users/me/Docs is allowed")
            _ = await b1WaitUntil(seconds: 0.3) { false }
            let file = try await host.call("const i = document.getElementById('f'); return [i.complete, i.naturalWidth]") as? [Any]
            #expect((file?[1] as? Int) == 0, "clause 4.1 (\(name)): a file: image must not load, got \(String(describing: file))")
        }
        let markdownHost = B1Host(content: .markdown, documentPath: "/Users/me/Docs/note.md", server: server)
        await markdownHost.show("![f](\(directory.appendingPathComponent("a.png").absoluteString))")
        _ = await b1WaitUntil(seconds: 0.4) { false }
        let loaded = try await markdownHost.call("const i = document.querySelector('#editor img'); return i ? i.naturalWidth : -1") as? Int
        #expect(loaded == 0, "clause 4.1 (markdown): a file: image must not load, naturalWidth \(String(describing: loaded))")
    }

    // clear-clause: web-content-safety#4.1
    @Test("web-content-safety#4.1: with Run Scripts on, a script on page.html reads notes.txt in an allowed folder with fetch", .timeLimit(.minutes(1)))
    func scriptReadsAllowedFile() async throws {
        let server = makeServer()
        server.files["/Users/me/Docs/notes.txt"] = Data("private notes".utf8)
        let host = B1Host(content: .html(runsScripts: true), documentPath: "/Users/me/Docs/page.html", server: server)
        await host.show("<!doctype html><html><body><p>x</p><script>fetch('notes.txt').then(r => r.text()).then(t => { window.__b1fetched = t }).catch(e => { window.__b1fetched = 'ERR ' + e })</script></body></html>")
        let read = await b1WaitUntil { ((try? await host.call("return window.__b1fetched === 'private notes'")) as? Bool) == true }
        let got = (try? await host.string("return String(window.__b1fetched)")) ?? "?"
        #expect(read, "clause 4.1: fetch(\"notes.txt\") should read /Users/me/Docs/notes.txt (\"private notes\"), got \(got.debugDescription), requests \(server.requests)")
        #expect(server.requests.contains("localfile://file/Users/me/Docs/notes.txt"), "clause 4.1: expected a request through localfile:, got \(server.requests)")
    }

    // clear-clause: web-content-safety#4.1
    @Test("web-content-safety#4.1: a script can't read a file outside the allowed folders through localfile:", .timeLimit(.minutes(1)))
    func scriptCannotReadOutsideAllowed() async throws {
        let server = makeServer()
        server.files["/Users/me/Other/secret.txt"] = Data("secret".utf8)
        let host = B1Host(content: .html(runsScripts: true), documentPath: "/Users/me/Docs/page.html", server: server)
        await host.show("<!doctype html><html><body><p>x</p><script>fetch('/Users/me/Other/secret.txt').then(r => r.text()).then(t => { window.__b1fetched = t }).catch(e => { window.__b1fetched = 'ERR' })</script></body></html>")
        let settled = await b1WaitUntil { ((try? await host.call("return window.__b1fetched !== undefined")) as? Bool) == true }
        let got = (try? await host.string("return String(window.__b1fetched)")) ?? "?"
        #expect(settled && got == "ERR", "clause 4.1: a file outside the allowed folders must not be read, got \(got.debugDescription)")
    }

    // clear-clause: local-files#3.1
    @Test("local-files#3.1: a blocked request shows the access bar; a missing file doesn't", .timeLimit(.minutes(1)))
    func accessBarShowsForBlocked() async throws {
        let blockedServer = makeServer(allowed: [])
        let blocked = B1Host(content: .markdown, documentPath: "/Users/me/Docs/note.md", server: blockedServer)
        #expect(blocked.controller.isImageAccessNeeded == false, "clause 3.1: the bar should not show before a request is blocked")
        await blocked.show("![p](images/photo.png)")
        let shown = await b1WaitUntil { blocked.controller.isImageAccessNeeded }
        #expect(shown, "clause 3.1: opening note.md with an image and nothing allowed should show the bar")

        let missingServer = makeServer()
        let missing = B1Host(content: .markdown, documentPath: "/Users/me/Docs/note.md", server: missingServer)
        await missing.show("![p](images/nothing-here.png)")
        _ = await b1WaitUntil(seconds: 0.4) { missing.controller.isImageAccessNeeded }
        #expect(!missing.controller.isImageAccessNeeded, "clause 3.1: a missing file in an allowed folder must not show the bar")
        #expect(missingServer.blockedCount == 0, "clause 3.1: no request should have been blocked")
    }

    // clear-clause: local-files#3.1
    @Test("local-files#3.1: an HTML page's blocked stylesheet or image shows the bar", .timeLimit(.minutes(1)))
    func accessBarShowsForHTML() async throws {
        let server = makeServer(allowed: [])
        let host = B1Host(content: .html(runsScripts: false), documentPath: "/Users/me/Docs/page.html", server: server)
        await host.show("<!doctype html><html><head><link rel=\"stylesheet\" href=\"css/site.css\"></head><body><p>Hi</p></body></html>")
        let shown = await b1WaitUntil { host.controller.isImageAccessNeeded }
        #expect(shown, "clause 3.1: a blocked stylesheet of an HTML page should show the bar")
    }

    // clear-clause: local-files#3.1
    @Test("local-files#3.1: the access bar's texts")
    func accessBarTexts() {
        #expect(LocalFilesText.markdownAccessBarMessage == "Allow access to show this document's images.", "clause 3.1: Markdown bar text, got \(LocalFilesText.markdownAccessBarMessage.debugDescription)")
        #expect(LocalFilesText.htmlAccessBarMessage == "Allow access to show this page's images and styles.", "clause 3.1: HTML bar text, got \(LocalFilesText.htmlAccessBarMessage.debugDescription)")
        #expect(LocalFilesText.notNowButton == "Not Now", "clause 3.1: Not Now button, got \(LocalFilesText.notNowButton.debugDescription)")
        #expect(LocalFilesText.allowAccessButton == "Allow Access…", "clause 3.1: Allow Access button, got \(LocalFilesText.allowAccessButton.debugDescription)")
        #expect(LocalFilesText.panelPrompt == "Allow", "clause 2.6: panel prompt, got \(LocalFilesText.panelPrompt.debugDescription)")
        #expect(LocalFilesText.panelMessage == "Allow Markdown Studio to show images from this folder and the folders inside it. If the document's images are elsewhere, choose a folder that contains them.", "clause 2.6: panel message, got \(LocalFilesText.panelMessage.debugDescription)")
    }

    // clear-clause: local-files#3.1
    @Test("local-files#3.1: the bar sits between the formatting toolbar and the page, 34 points high, with an image-warning icon and two buttons", .disabled("BACKLOG: needs a UI scenario test (layout and icon of the bar)"))
    func accessBarLayout() {}

    // clear-clause: local-files#3.2
    @Test("local-files#3.2: Not Now hides the bar, and it appears again the next time a request is blocked", .disabled("BACKLOG: needs a UI scenario test. CONTRACT GAP: EditorControlling.isImageAccessNeeded is get-only and no model call stands for the Not Now button, so the clause can't be driven without the view"))
    func notNow() {}

    // clear-clause: local-files#3.3
    @Test("local-files#3.3: Allow Access… asks starting at the document's folder (home for untitled); on success the bar hides and the page reloads its images, not as an edit; on cancel the bar stays", .disabled("BACKLOG: needs a UI scenario test. CONTRACT GAP: no model call stands for the Allow Access… button (the pane's view owns it), so asking, hiding and reloading can't be driven or observed; the page's reloadImages is covered in MarkdownEditingAudit and HTMLEditingAudit"))
    func allowAccess() {}
}
