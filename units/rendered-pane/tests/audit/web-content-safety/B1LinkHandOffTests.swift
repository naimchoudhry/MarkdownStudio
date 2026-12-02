import Foundation
import Testing
import WebKit
import RenderedPaneContract
import RenderedPane

// web-content-safety#2.5 (⌘-click), #2.7 and #2.8 (followed links), #3.4 (javascript: links); local-files#4.2, #4.3;
// rendered-editing#9.2: what a rendered editor host hands to its opener, observed through a recording opener.
// Every host here gets a recording opener, so no test opens a real address or file.

/// A destination as a comparable string: WebKit writes an address without a path with a trailing slash
/// (`https://example.com` → `https://example.com/`), which the clause's examples leave out.
func b1Canon(_ destination: RenderedLinkDestination) -> String {
    func canon(_ url: URL) -> String {
        guard var parts = URLComponents(url: url, resolvingAgainstBaseURL: false) else { return url.absoluteString }
        if parts.path == "/" { parts.path = "" }
        return parts.string ?? url.absoluteString
    }
    switch destination {
    case .system(let url): return "system:" + canon(url)
    case .document(let url): return "document:" + canon(url)
    }
}

func b1Canon(_ destinations: [RenderedLinkDestination]) -> [String] { destinations.map(b1Canon) }

@MainActor
struct B1LinkHandOffTests {
    static let htmlPath = "/Users/me/Docs/page.html"

    /// An HTML page with Run Scripts on, holding one link, with a recording opener.
    private func htmlHost(link href: String) async -> B1Host {
        let server = B1FakeFileServer()
        server.allowed = ["/Users/me/Docs"]
        let host = B1Host(content: .html(runsScripts: true), documentPath: Self.htmlPath, server: server)
        await host.show("<!doctype html><html><body><p>text</p><a id=\"link\" href=\"\(href)\">link</a></body></html>")
        return host
    }

    private func click(_ host: B1Host, _ selector: String = "#link") async throws {
        _ = try await host.call("const a = document.querySelector(sel); if (!a) throw new Error('no link ' + sel); a.click();", ["sel": selector])
    }

    private func commandClick(_ host: B1Host, _ selector: String) async throws {
        _ = try await host.call("""
        const a = document.querySelector(sel); if (!a) throw new Error('no link ' + sel);
        for (const type of ['mousedown', 'mouseup', 'click']) {
          a.dispatchEvent(new MouseEvent(type, { bubbles: true, cancelable: true, view: window, metaKey: true, button: 0 }));
        }
        """, ["sel": selector])
    }

    /// Waits for `count` destinations, then a little longer so a second hand-off for the same click would show.
    private func settle(_ host: B1Host, expecting count: Int) async {
        if count > 0 { _ = await b1WaitUntil(seconds: 5) { host.opener.opened.count >= count } }
        _ = await b1WaitUntil(seconds: count > 0 ? 0.4 : 0.6) { false }
    }

    private func expect(_ host: B1Host, _ expected: [String], clause: String, _ what: String) {
        let actual = b1Canon(host.opener.opened)
        #expect(actual == expected, "clause \(clause): \(what): expected \(expected), the opener was handed \(actual)")
    }

    // MARK: 2.8 on an HTML page with Run Scripts on

    // clear-clause: web-content-safety#2.8
    @Test("web-content-safety#2.8: clicking a web link hands .system(url) to the opener once", .timeLimit(.minutes(1)))
    func htmlWebLink() async throws {
        let host = await htmlHost(link: "https://example.com/")
        try await click(host)
        await settle(host, expecting: 1)
        expect(host, ["system:https://example.com"], clause: "2.8", "<a href=\"https://example.com/\">")
        #expect(host.webView.url?.scheme == "localfile", "clause 2.8: the pane must stay on its page, now \(String(describing: host.webView.url))")
    }

    // clear-clause: web-content-safety#2.8, local-files#4.3
    @Test("web-content-safety#2.8: clicking a relative link hands .document(file) to the opener once", .timeLimit(.minutes(1)))
    func htmlRelativeLink() async throws {
        let host = await htmlHost(link: "other.md")
        try await click(host)
        await settle(host, expecting: 1)
        expect(host, ["document:file:///Users/me/Docs/other.md"], clause: "2.8", "<a href=\"other.md\">")
        #expect(host.webView.url?.scheme == "localfile", "clause 2.8: the pane must stay on its page, now \(String(describing: host.webView.url))")
    }

    // clear-clause: web-content-safety#2.8, web-content-safety#2.7, web-content-safety#2.6
    @Test("web-content-safety#2.7: a target=\"_blank\" link hands .system(url) to the opener once and opens no window; a file: one hands nothing", .timeLimit(.minutes(2)))
    func htmlTargetBlank() async throws {
        let web = await htmlHost(link: "https://example.com/\" target=\"_blank")
        try await click(web)
        await settle(web, expecting: 1)
        expect(web, ["system:https://example.com"], clause: "2.7", "<a href=\"https://example.com/\" target=\"_blank\">")
        #expect(web.webView.url?.scheme == "localfile", "clause 2.7: the pane must stay on its page, now \(String(describing: web.webView.url))")
        let file = await htmlHost(link: "file:///etc/hosts\" target=\"_blank")
        try await click(file)
        await settle(file, expecting: 0)
        expect(file, [], clause: "2.7", "<a href=\"file:///etc/hosts\" target=\"_blank\">")
    }

    // clear-clause: web-content-safety#2.8, web-content-safety#2.7
    @Test("web-content-safety#2.8: clicking a file: link hands nothing on", .timeLimit(.minutes(1)))
    func htmlFileLink() async throws {
        let host = await htmlHost(link: "file:///etc/hosts")
        try await click(host)
        await settle(host, expecting: 0)
        expect(host, [], clause: "2.8", "<a href=\"file:///etc/hosts\">")
        #expect(host.webView.url?.scheme == "localfile", "clause 2.7: the pane must stay on its page, now \(String(describing: host.webView.url))")
    }

    // clear-clause: web-content-safety#2.8, web-content-safety#2.7
    @Test("web-content-safety#2.8: a mailto link goes to the system; ftp:, tel: and javascript: links hand nothing on", .timeLimit(.minutes(2)))
    func htmlOtherSchemes() async throws {
        let mail = await htmlHost(link: "mailto:me@example.com")
        try await click(mail)
        await settle(mail, expecting: 1)
        expect(mail, ["system:mailto:me@example.com"], clause: "2.7", "<a href=\"mailto:me@example.com\">")
        for href in ["ftp://example.com/f", "tel:123", "javascript:window.__b1ran=1"] {
            let host = await htmlHost(link: href)
            try await click(host)
            await settle(host, expecting: 0)
            expect(host, [], clause: "2.7", "<a href=\"\(href)\">")
        }
    }

    // MARK: local-files#4.3 on an HTML page with Run Scripts on

    // clear-clause: local-files#4.3
    @Test("local-files#4.3: clicking <a href=\"other.html\"> hands .document(other.html) to the opener", .timeLimit(.minutes(1)))
    func linkToOtherHTML() async throws {
        let host = await htmlHost(link: "other.html")
        try await click(host)
        await settle(host, expecting: 1)
        expect(host, ["document:file:///Users/me/Docs/other.html"], clause: "4.3", "<a href=\"other.html\">")
        #expect(host.webView.url?.scheme == "localfile" && host.webView.url?.lastPathComponent != "other.html", "clause 4.3: the pane must not load the linked file, now \(String(describing: host.webView.url))")
    }

    // clear-clause: local-files#4.3
    @Test("local-files#4.3: clicking <a href=\"notes.md#part\"> hands .document(notes.md) to the opener", .timeLimit(.minutes(1)))
    func linkWithFragment() async throws {
        let host = await htmlHost(link: "notes.md#part")
        try await click(host)
        await settle(host, expecting: 1)
        expect(host, ["document:file:///Users/me/Docs/notes.md"], clause: "4.3", "<a href=\"notes.md#part\">")
    }

    // clear-clause: local-files#4.3
    @Test("local-files#4.3: clicking <a href=\"tools/run.command\"> hands .document(run.command) to the opener, never .system", .timeLimit(.minutes(1)))
    func linkToCommandFile() async throws {
        let host = await htmlHost(link: "tools/run.command")
        try await click(host)
        await settle(host, expecting: 1)
        expect(host, ["document:file:///Users/me/Docs/tools/run.command"], clause: "4.3", "<a href=\"tools/run.command\">")
    }

    // clear-clause: local-files#4.3
    @Test("local-files#4.3: clicking <a href=\"#intro\"> does nothing and hands nothing to the opener", .timeLimit(.minutes(1)))
    func linkWithinThisPage() async throws {
        let host = await htmlHost(link: "#intro")
        try await click(host)
        await settle(host, expecting: 0)
        expect(host, [], clause: "4.3", "<a href=\"#intro\">")
        #expect(host.webView.url?.scheme == "localfile", "clause 4.3: the pane must stay on its page, now \(String(describing: host.webView.url))")
    }

    // clear-clause: web-content-safety#2.8
    @Test("web-content-safety#2.8: with no opener given, clicking <a href=\"other.md\"> opens /Users/me/Docs/other.md in a Markdown Studio window", .disabled("BACKLOG: needs a UI scenario test (the default opener asks NSDocumentController to open a real file in a real window; the evidence never lets a test open a file or an app)"))
    func defaultOpenerOpensDocument() {}

    // MARK: 2.8 and 9.2 in a read-only view

    private func readOnlyHost(_ markdown: String) async -> B1Host {
        let host = B1Host(content: .markdown, documentPath: nil, isEditable: false, servesLocalFiles: false)
        await host.show(markdown)
        return host
    }

    // clear-clause: web-content-safety#2.8, rendered-editing#9.2, web-content-safety#2.7
    @Test("web-content-safety#2.8: clicking [site](https://example.com) in a read-only view records [.system(https://example.com)]", .timeLimit(.minutes(1)))
    func readOnlyWebLink() async throws {
        let host = await readOnlyHost("[site](https://example.com)\n")
        let before = host.webView.url
        try await click(host, "#editor a")
        await settle(host, expecting: 1)
        expect(host, ["system:https://example.com"], clause: "2.8/9.2", "clicking [site](https://example.com) in a read-only view")
        #expect(host.webView.url == before, "clause 9.2: the view must stay on its page: was \(String(describing: before)), now \(String(describing: host.webView.url))")
    }

    // clear-clause: rendered-editing#9.2, web-content-safety#2.7
    @Test("rendered-editing#9.2: clicking [x](file:///etc/hosts) in a read-only view does nothing and hands nothing on", .timeLimit(.minutes(1)))
    func readOnlyFileLink() async throws {
        let host = await readOnlyHost("[x](file:///etc/hosts)\n")
        let before = host.webView.url
        try await click(host, "#editor a")
        await settle(host, expecting: 0)
        expect(host, [], clause: "9.2", "clicking [x](file:///etc/hosts) in a read-only view")
        #expect(host.webView.url == before, "clause 9.2: the view must stay on its page: was \(String(describing: before)), now \(String(describing: host.webView.url))")
    }

    // clear-clause: rendered-editing#9.2, web-content-safety#2.7
    @Test("rendered-editing#9.2: a read-only view hands a mailto link to the system and nothing else of ftp:, tel: or a relative file", .timeLimit(.minutes(2)))
    func readOnlyOtherLinks() async throws {
        let mail = await readOnlyHost("[m](mailto:me@example.com)\n")
        try await click(mail, "#editor a")
        await settle(mail, expecting: 1)
        expect(mail, ["system:mailto:me@example.com"], clause: "9.2", "clicking a mailto link")
        for target in ["ftp://example.com/f", "tel:123"] {
            let host = await readOnlyHost("[x](\(target))\n")
            try await click(host, "#editor a")
            await settle(host, expecting: 0)
            expect(host, [], clause: "9.2", "clicking [x](\(target))")
        }
    }

    // MARK: 2.5 ⌘-click in an editable pane

    private func editableHost(_ markdown: String) async -> B1Host {
        let server = B1FakeFileServer()
        server.allowed = ["/Users/me/Docs"]
        let host = B1Host(content: .markdown, documentPath: "/Users/me/Docs/note.md", server: server)
        await host.show(markdown)
        return host
    }

    // clear-clause: web-content-safety#2.5, web-content-safety#2.8, rendered-editing#6.4
    @Test("web-content-safety#2.5: ⌘-clicking [docs](https://example.com/docs) records [.system(https://example.com/docs)]", .timeLimit(.minutes(1)))
    func commandClickWebLink() async throws {
        let host = await editableHost("[docs](https://example.com/docs)\n")
        try await commandClick(host, "#editor a")
        await settle(host, expecting: 1)
        expect(host, ["system:https://example.com/docs"], clause: "2.5", "⌘-clicking [docs](https://example.com/docs)")
    }

    // clear-clause: web-content-safety#2.5, web-content-safety#2.8
    @Test("web-content-safety#2.5: ⌘-clicking [x](file:///etc/hosts) records nothing", .timeLimit(.minutes(1)))
    func commandClickFileLink() async throws {
        let host = await editableHost("[x](file:///etc/hosts)\n")
        try await commandClick(host, "#editor a")
        await settle(host, expecting: 0)
        expect(host, [], clause: "2.5", "⌘-clicking [x](file:///etc/hosts)")
    }

    // clear-clause: web-content-safety#2.5, local-files#4.2
    @Test("web-content-safety#2.5: ⌘-clicking a mailto link is handed to the system; a link to a local file, ftp: and tel: records nothing", .timeLimit(.minutes(2)))
    func commandClickOthers() async throws {
        let mail = await editableHost("[m](mailto:me@example.com)\n")
        try await commandClick(mail, "#editor a")
        await settle(mail, expecting: 1)
        expect(mail, ["system:mailto:me@example.com"], clause: "2.5", "⌘-clicking a mailto link")
        for target in ["other.md", "ftp://example.com/f", "tel:123", "localfile://file/Users/me/Docs/other.md"] {
            let host = await editableHost("[x](\(target))\n")
            try await commandClick(host, "#editor a")
            await settle(host, expecting: 0)
            expect(host, [], clause: "2.5/local-files#4.2", "⌘-clicking [x](\(target))")
        }
    }

    // MARK: 3.4 javascript: links

    // clear-clause: web-content-safety#3.4, web-content-safety#2.7
    @Test("web-content-safety#3.4: in a read-only view, clicking or ⌘-clicking [x](javascript:document.title='ran') runs nothing and hands nothing on", .timeLimit(.minutes(2)))
    func readOnlyJavascriptLink() async throws {
        let host = await readOnlyHost("[x](javascript:document.title='ran')\n")
        let titleBefore = try await host.string("return document.title")
        let urlBefore = host.webView.url
        try await click(host, "#editor a")
        _ = await b1WaitUntil(seconds: 0.8) { false }
        var title = try await host.string("return document.title")
        #expect(title == titleBefore, "clause 3.4: after a click the page's title should still be \(titleBefore.debugDescription), got \(title.debugDescription)")
        try await commandClick(host, "#editor a")
        _ = await b1WaitUntil(seconds: 0.8) { false }
        title = try await host.string("return document.title")
        #expect(title == titleBefore, "clause 3.4: after a ⌘-click the page's title should still be \(titleBefore.debugDescription), got \(title.debugDescription)")
        #expect(host.webView.url == urlBefore, "clause 3.4: the page must stay: was \(String(describing: urlBefore)), now \(String(describing: host.webView.url))")
        #expect(!host.webView.isLoading, "clause 3.4: no load should have started")
        expect(host, [], clause: "3.4", "clicking and ⌘-clicking a javascript: link in a read-only view")
    }

    // clear-clause: web-content-safety#3.4, web-content-safety#2.5
    @Test("web-content-safety#3.4: in the editable pane, clicking or ⌘-clicking [x](javascript:document.title='ran') runs nothing and hands nothing on", .timeLimit(.minutes(2)))
    func editableJavascriptLink() async throws {
        let host = await editableHost("[x](javascript:document.title='ran')\n")
        let titleBefore = try await host.string("return document.title")
        try await click(host, "#editor a")
        _ = await b1WaitUntil(seconds: 0.8) { false }
        try await commandClick(host, "#editor a")
        _ = await b1WaitUntil(seconds: 0.8) { false }
        let title = try await host.string("return document.title")
        #expect(title == titleBefore, "clause 3.4: the page's title should still be \(titleBefore.debugDescription), got \(title.debugDescription)")
        expect(host, [], clause: "3.4", "clicking and ⌘-clicking a javascript: link in the editable pane")
        #expect(host.changes.isEmpty, "clause 3.4: a click is not an edit, but the pane wrote \(host.changes)")
    }
}
