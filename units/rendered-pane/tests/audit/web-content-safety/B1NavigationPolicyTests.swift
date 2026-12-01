import Foundation
import Testing
import LocalFilesContract
import RenderedPaneContract
import RenderedPane

// web-content-safety, Requirements 1 (the policy functions) and 2: scripts, navigation and links; local-files,
// Requirement 4: links to local files.

@MainActor
struct B1NavigationPolicyTests {
    typealias Unit = RenderedPaneUnit
    static let base = "localfile://file/Users/me/Docs/"
    let server = B1FakeFileServer()

    func nav(_ url: String?, _ frame: RenderedNavigationFrame, link: Bool) -> RenderedNavigation {
        RenderedNavigation(url: url.flatMap { URL(string: $0) }, frame: frame, isLinkActivation: link)
    }

    func decide(_ navigation: RenderedNavigation, _ content: RenderedContent, loading: Bool = false, base: String = B1NavigationPolicyTests.base) -> RenderedNavigationDecision {
        Unit.navigationDecision(for: navigation, in: content, baseURL: base, isLoadingPage: loading, localFiles: server)
    }

    static let htmlContents: [RenderedContent] = [.html(runsScripts: false), .html(runsScripts: true)]
    static let urls = ["https://evil.example/", "http://example.com/a?b=1", "file:///etc/hosts", "localfile://file/Users/me/Docs/", "localfile://file/Users/me/Docs/other.html",
                       "data:text/html,hi", "about:blank", "javascript:alert(1)", "mailto:me@example.com", "ftp://example.com/f", "https://www.youtube.com/embed/x", "x-other://thing"]

    // clear-clause: web-content-safety#1.1
    @Test("web-content-safety#1.1: JavaScript is off for an HTML page unless Run Scripts is on")
    func scriptsOffForHTML() {
        #expect(Unit.allowsContentJavaScript(in: .html(runsScripts: false)) == false, "clause 1.1: .html(runsScripts: false) should not allow JavaScript")
        #expect(Unit.allowsContentJavaScript(in: .html(runsScripts: true)) == true, "clause 1.1: .html(runsScripts: true) should allow JavaScript")
    }

    // clear-clause: web-content-safety#1.1
    @Test("web-content-safety#1.1: with Run Scripts off, no script runs in the page or in its frames", .timeLimit(.minutes(1)))
    func scriptsOffInFrames() async throws {
        let server = B1FakeFileServer()
        server.allowed = ["/Users/me/Docs"]
        server.files["/Users/me/Docs/x.js"] = Data("window.__b1scriptFile = 1;".utf8)
        let source = """
        <!doctype html><html><body>
        <script>window.__b1ran = 1</script>
        <script src="x.js"></script>
        <iframe id="f" srcdoc="<script>window.__b1frame = 1</script><p>frame</p>"></iframe>
        <p>text</p>
        </body></html>
        """
        let host = B1Host(content: .html(runsScripts: false), documentPath: "/Users/me/Docs/page.html", server: server)
        await host.show(source)
        _ = await b1WaitUntil(seconds: 0.5) { false }
        let result = try await host.string("""
        const frame = document.getElementById('f');
        const fw = frame && frame.contentWindow;
        return JSON.stringify({ ran: String(window.__b1ran), file: String(window.__b1scriptFile), frame: String(fw ? fw.__b1frame : 'noframe') });
        """)
        #expect(result == #"{"ran":"undefined","file":"undefined","frame":"undefined"}"#, "clause 1.1: with Run Scripts off no script may run (page, file, frame), got \(result)")
    }

    // clear-clause: web-content-safety#1.1
    @Test("web-content-safety#1.1: with Run Scripts on, the page's scripts do run", .timeLimit(.minutes(1)))
    func scriptsOnRun() async throws {
        let server = B1FakeFileServer()
        server.allowed = ["/Users/me/Docs"]
        server.files["/Users/me/Docs/x.js"] = Data("window.__b1scriptFile = 1;".utf8)
        let source = "<!doctype html><html><body><script>window.__b1ran = 1</script><script src=\"x.js\"></script><p>text</p></body></html>"
        let host = B1Host(content: .html(runsScripts: true), documentPath: "/Users/me/Docs/page.html", server: server)
        await host.show(source)
        let ran = await b1WaitUntil { ((try? await host.call("return window.__b1ran === 1 && window.__b1scriptFile === 1")) as? Bool) == true }
        #expect(ran, "clause 1.1: with Run Scripts on the page's inline and file scripts should run")
    }

    // clear-clause: web-content-safety#1.2
    @Test("web-content-safety#1.2: JavaScript is allowed in the Markdown editor page")
    func scriptsOnForMarkdown() {
        #expect(Unit.allowsContentJavaScript(in: .markdown) == true, "clause 1.2: .markdown should allow JavaScript")
    }

    // clear-clause: web-content-safety#1.3
    @Test("web-content-safety#1.3: the editing script and its handlers are in the MarkdownStudio world, not the page's", .timeLimit(.minutes(1)))
    func contentWorld() async throws {
        let server = B1FakeFileServer()
        server.allowed = ["/Users/me/Docs"]
        let source = """
        <!doctype html><html><body><p>x</p>
        <script>
        window.__b1probe = [typeof window.adoptSource, typeof window.editorCommand, typeof (window.webkit && window.webkit.messageHandlers && window.webkit.messageHandlers.markdown)];
        try { window.webkit.messageHandlers.markdown.postMessage('<p>evil</p>'); } catch (e) { window.__b1threw = true; }
        try { window.webkit.messageHandlers.openLink.postMessage('https://evil.example/'); } catch (e) { }
        </script></body></html>
        """
        let host = B1Host(content: .html(runsScripts: true), documentPath: "/Users/me/Docs/page.html", server: server)
        await host.show(source)
        _ = await b1WaitUntil(seconds: 0.5) { false }
        #expect(host.host.contentWorld.name == "MarkdownStudio", "clause 1.3: the content world should be named MarkdownStudio, got \(String(describing: host.host.contentWorld.name))")
        let probe = try await host.string("return JSON.stringify(window.__b1probe)")
        #expect(probe == #"["undefined","undefined","undefined"]"#, "clause 1.3: the page's script should find adoptSource, editorCommand and the markdown handler undefined, got \(probe)")
        let inWorld = try await host.call("return [typeof window.adoptSource, typeof window.editorCommand]", world: host.host.contentWorld) as? [String]
        #expect(inWorld == ["function", "function"], "clause 1.3: the editing script should be installed in its world, got \(String(describing: inWorld))")
        #expect(!host.changes.contains { $0.contains("evil") }, "clause 1.3: a page script posted its own message to the app: \(host.changes)")
    }

    // clear-clause: web-content-safety#2.1
    @Test("web-content-safety#2.1: an HTML page's own load is allowed; any other main-frame navigation that isn't a link is cancelled")
    func htmlMainFrameNavigation() {
        for content in Self.htmlContents {
            #expect(decide(nav(Self.base, .main, link: false), content, loading: true) == .allow, "clause 2.1: the page load should be allowed (\(content))")
            #expect(decide(nav("https://evil.example/", .main, link: false), content, loading: false) == .cancel, "clause 2.1: a script navigating the page should be cancelled (\(content))")
            #expect(decide(nav(Self.base, .main, link: false), content, loading: false) == .cancel, "clause 2.1: reloading the page by script should be cancelled (\(content))")
        }
    }

    // clear-clause: web-content-safety#2.1
    @Test("web-content-safety#2.1: property: after the page loaded, no URL navigates the main frame unless a link is followed")
    func htmlMainFrameProperty() {
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        for _ in 0..<150 {
            let url = rng.b1Pick(Self.urls) + (rng.b1Chance(30) ? "#frag" : "")
            let content = rng.b1Pick(Self.htmlContents)
            let decision = decide(nav(url, .main, link: false), content, loading: false)
            #expect(decision == .cancel, "clause 2.1 (seed \(seed)): \(url) in the main frame without a link gave \(decision), expected cancel (\(content))")
        }
    }

    // clear-clause: web-content-safety#2.2
    @Test("web-content-safety#2.2: a Markdown pane allows only file: navigations that aren't links")
    func markdownNavigation() {
        let page = "file:///Applications/Markdown%20Studio.app/Contents/Resources/editor.html"
        #expect(decide(nav(page, .main, link: false), .markdown) == .allow, "clause 2.2: the app's own editor page should be allowed")
        #expect(decide(nav("https://example.com/", .main, link: false), .markdown) == .cancel, "clause 2.2: a web address should be cancelled")
    }

    // clear-clause: web-content-safety#2.2
    @Test("web-content-safety#2.2: property: in a Markdown pane only file: URLs are allowed when not followed as links")
    func markdownNavigationProperty() {
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let urls = Self.urls + ["file:///Applications/Markdown%20Studio.app/Contents/Resources/editor.html", "file:///tmp/x.html", "https://example.com/"]
        for _ in 0..<150 {
            let url = rng.b1Pick(urls)
            let decision = decide(nav(url, .main, link: false), .markdown, loading: rng.b1Chance(50))
            let expected: RenderedNavigationDecision = url.hasPrefix("file:") ? .allow : .cancel
            #expect(decision == expected, "clause 2.2 (seed \(seed)): \(url) gave \(decision), expected \(expected)")
        }
    }

    // clear-clause: web-content-safety#2.3
    @Test("web-content-safety#2.3: frames inside an HTML page load and navigate as in a browser")
    func subFrames() {
        for content in Self.htmlContents {
            #expect(decide(nav("https://www.youtube.com/embed/x", .sub, link: false), content) == .allow, "clause 2.3: an embedded video should load (\(content))")
            #expect(decide(nav("https://example.com/", .sub, link: true), content) == .allow, "clause 2.3: a link followed inside a frame should be allowed (\(content))")
        }
    }

    // clear-clause: web-content-safety#2.3
    @Test("web-content-safety#2.3: property: every navigation of a sub-frame is allowed, with or without a link")
    func subFramesProperty() {
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        for _ in 0..<150 {
            let url = rng.b1Pick(Self.urls)
            let content = rng.b1Pick(Self.htmlContents)
            let link = rng.b1Chance(50)
            let decision = decide(nav(url, .sub, link: link), content, loading: rng.b1Chance(30))
            #expect(decision == .allow, "clause 2.3 (seed \(seed)): \(url) in a sub-frame (link: \(link)) gave \(decision), expected allow (\(content))")
        }
    }

    // clear-clause: web-content-safety#2.4
    @Test("web-content-safety#2.4: a followed link is cancelled and opened with the system")
    func followedLinks() {
        let https = URL(string: "https://example.com/docs")!
        for content in [RenderedContent.markdown] + Self.htmlContents {
            #expect(decide(nav("https://example.com/docs", .main, link: true), content) == .cancelAndOpen(https), "clause 2.4: a web link should open as it is (\(content))")
            let local = decide(nav("localfile://file/Users/me/Docs/other.html", .main, link: true), content)
            #expect(local == .cancelAndOpen(URL(string: "file:///Users/me/Docs/other.html")!), "clause 2.4: a local link should open the file, got \(local) (\(content))")
            #expect(decide(nav("localfile://file/Users/me/Docs/#intro", .main, link: true), content) == .cancel, "clause 2.4: a link to #intro in this document should do nothing (\(content))")
            #expect(decide(nav("https://example.com/", .newWindow, link: true), content) == .cancelAndOpen(URL(string: "https://example.com/")!), "clause 2.4: target=_blank should open the address with the system (\(content))")
        }
        let spaced = decide(nav("localfile://file/Users/me/Docs/My%20File.html", .main, link: true), .markdown)
        if case .cancelAndOpen(let url) = spaced {
            #expect(url.isFileURL && url.path == "/Users/me/Docs/My File.html", "clause 2.4: expected the file /Users/me/Docs/My File.html, got \(url)")
        } else {
            Issue.record("clause 2.4: a local link with an encoded space should open the file, got \(spaced)")
        }
    }

    // clear-clause: web-content-safety#2.4, local-files#4.1
    @Test("web-content-safety#2.4: property: a followed link never navigates the pane away; web links open unchanged")
    func followedLinksProperty() {
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let webLinks = ["https://example.com/docs", "http://example.com/a?b=1&c=2#x", "mailto:me@example.com", "tel:+15551234", "https://例え.example/パス", "https://example.com/a%20b"]
        for _ in 0..<150 {
            let url = rng.b1Pick(Self.urls + webLinks)
            let content = rng.b1Pick([RenderedContent.markdown] + Self.htmlContents)
            let frame = rng.b1Pick([RenderedNavigationFrame.main, .newWindow])
            let decision = decide(nav(url, frame, link: true), content)
            #expect(decision != .allow, "clause 2.4 (seed \(seed)): following \(url) was allowed to navigate the pane (\(content), \(frame))")
            if webLinks.contains(url), let expected = URL(string: url) {
                #expect(decision == .cancelAndOpen(expected), "clause 2.4 (seed \(seed)): \(url) expected to open as it is, got \(decision)")
            }
        }
    }

    // clear-clause: web-content-safety#2.5, web-content-safety#3.4, local-files#4.2
    @Test("web-content-safety#2.5: ⌘-click opens only http, https and mailto addresses")
    func commandClickExamples() {
        #expect(Unit.linkToOpen(fromMessage: "HTTPS://Example.com/a")?.absoluteString == "HTTPS://Example.com/a", "clause 2.5: HTTPS://Example.com/a should open as it is, got \(String(describing: Unit.linkToOpen(fromMessage: "HTTPS://Example.com/a")))")
        #expect(Unit.linkToOpen(fromMessage: "mailto:me@example.com")?.absoluteString == "mailto:me@example.com", "clause 2.5: a mailto address should open")
        for body in ["javascript:alert(1)", "localfile://file/Users/me/Docs/a.md", "ftp://example.com/f", "file:///etc/hosts", "", "not a url", "tel:+1555", "data:text/html,x", "x-apple.systempreferences:", "JAVASCRIPT:alert(1)"] {
            #expect(Unit.linkToOpen(fromMessage: body) == nil, "clause 2.5: \(body.debugDescription) must not be opened, got \(String(describing: Unit.linkToOpen(fromMessage: body)))")
        }
    }

    // clear-clause: web-content-safety#2.5
    @Test("web-content-safety#2.5: property: only http, https and mailto in any case open; every other scheme is ignored")
    func commandClickProperty() {
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        func mixed(_ text: String) -> String { String(text.map { rng.b1Chance(50) ? Character($0.uppercased()) : $0 }) }
        let rest = ["//example.com/a?b=1#c", "//example.com", "//user@example.com:8080/p", "me@example.com", "//例え.example/"]
        for _ in 0..<150 {
            let scheme = mixed(rng.b1Pick(["http", "https", "mailto"]))
            let allowed = scheme.lowercased() == "mailto" ? "\(scheme):me@example.com" : "\(scheme):\(rng.b1Pick(rest.filter { $0.hasPrefix("//") }))"
            let url = Unit.linkToOpen(fromMessage: allowed)
            #expect(url != nil && url?.absoluteString == URL(string: allowed)?.absoluteString, "clause 2.5 (seed \(seed)): \(allowed) should open, got \(String(describing: url))")
            let other = mixed(rng.b1Pick(["javascript", "file", "localfile", "ftp", "data", "tel", "about", "x-other", "sms", "vbscript", "blob", "https2", "ssh"]))
            let blocked = "\(other):\(rng.b1Pick(rest))"
            #expect(Unit.linkToOpen(fromMessage: blocked) == nil, "clause 2.5 (seed \(seed)): \(blocked) must not open, got \(String(describing: Unit.linkToOpen(fromMessage: blocked)))")
        }
    }

    // clear-clause: web-content-safety#2.6
    @Test("web-content-safety#2.6: a request for a new window is never allowed")
    func newWindowsNeverAllowed() {
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        for _ in 0..<150 {
            let url = rng.b1Pick(Self.urls)
            let content = rng.b1Pick([RenderedContent.markdown] + Self.htmlContents)
            let link = rng.b1Chance(50)
            let decision = decide(nav(url, .newWindow, link: link), content, loading: rng.b1Chance(30))
            #expect(decision != .allow, "clause 2.6 (seed \(seed)): a new window for \(url) (link: \(link)) was allowed (\(content))")
        }
    }

    // clear-clause: web-content-safety#2.6
    @Test("web-content-safety#2.6: window.open with Run Scripts on opens nothing", .timeLimit(.minutes(1)))
    func windowOpen() async throws {
        let server = B1FakeFileServer()
        server.allowed = ["/Users/me/Docs"]
        let source = "<!doctype html><html><body><p>x</p><script>window.__b1open = String(window.open('https://example.com'))</script></body></html>"
        let host = B1Host(content: .html(runsScripts: true), documentPath: "/Users/me/Docs/page.html", server: server)
        await host.show(source)
        _ = await b1WaitUntil(seconds: 0.3) { false }
        let opened = try await host.string("return String(window.__b1open)")
        #expect(opened == "null", "clause 2.6: window.open should return null (no window), got \(opened)")
        #expect(host.webView.url?.scheme == "localfile", "clause 2.6: the pane must stay on its page, now \(String(describing: host.webView.url))")
    }

    // clear-clause: local-files#4.1
    @Test("local-files#4.1: following a link to a local file opens it with the default app; a #fragment link to this document does nothing")
    func localLinks() {
        for content in [RenderedContent.markdown] + Self.htmlContents {
            let open = decide(nav("localfile://file/Users/me/Docs/other.html", .main, link: true), content)
            #expect(open == .cancelAndOpen(URL(string: "file:///Users/me/Docs/other.html")!), "clause 4.1: <a href=\"other.html\"> should open /Users/me/Docs/other.html, got \(open) (\(content))")
            let fragment = decide(nav("localfile://file/Users/me/Docs/#intro", .main, link: true), content)
            #expect(fragment == .cancel, "clause 4.1: <a href=\"#intro\"> should do nothing, got \(fragment) (\(content))")
            #expect(open != .allow && fragment != .allow, "clause 4.1: the pane must stay on its page")
        }
    }

    // clear-clause: local-files#4.2
    @Test("local-files#4.2: ⌘-clicking a link to a local file does not open it")
    func commandClickLocal() {
        #expect(Unit.linkToOpen(fromMessage: "localfile://file/Users/me/Docs/other.md") == nil, "clause 4.2: ⌘-click on [next](other.md) must do nothing")
    }
}
