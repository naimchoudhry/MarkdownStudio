import AppKit
import Foundation
import Testing
import WebKit
import LocalFilesContract
import HTMLEditingContract
import RenderedPaneContract
import RenderedPane
import HTMLEditing

// html-pages Requirements 1, 2.1, 3 and 4.2 through the rendered pane's editor host and controller.

@MainActor
@Suite("RenderedPaneAudit html-pages showing the page")
struct B3RenderedHTMLPageTests {

    // MARK: 1.1

    /// The sRGB pixel at (x, y), or nil when no snapshot arrives within 3 s (windows that are never visible may not draw).
    private func pixel(of webView: WKWebView, x: Int, y: Int) async -> (r: Int, g: Int, b: Int)? {
        let image: NSImage? = await withCheckedContinuation { continuation in
            var done = false
            webView.takeSnapshot(with: nil) { image, _ in
                if !done { done = true; continuation.resume(returning: image) }
            }
            Task {
                try? await Task.sleep(for: .seconds(3))
                if !done { done = true; continuation.resume(returning: nil) }
            }
        }
        guard let image else { return nil }
        guard let cg = image.cgImage(forProposedRect: nil, context: nil, hints: nil) else { return nil }
        let rep = NSBitmapImageRep(cgImage: cg)
        guard let color = rep.colorAt(x: min(x, rep.pixelsWide - 1), y: min(y, rep.pixelsHigh - 1))?.usingColorSpace(.sRGB) else { return nil }
        return (Int((color.redComponent * 255).rounded()), Int((color.greenComponent * 255).rounded()), Int((color.blueComponent * 255).rounded()))
    }

    /// What a bare browser (no editing script) computes for `source`.
    private func bareStyles(_ source: String, dark: Bool) async throws -> String {
        let web = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600))
        let window = NSWindow(contentRect: NSRect(x: -3000, y: -3000, width: 800, height: 600), styleMask: [.titled], backing: .buffered, defer: false)
        if dark { window.appearance = NSAppearance(named: .darkAqua) }
        window.contentView = web
        defer { window.orderOut(nil) }
        web.loadHTMLString(source, baseURL: nil)
        for _ in 0..<200 where web.isLoading || web.url == nil { try await Task.sleep(for: .milliseconds(10)) }
        try await Task.sleep(for: .milliseconds(100))
        return try await web.evaluateJavaScript("(function () { \(Self.styleProbe) })()") as? String ?? ""
    }

    private static let styleProbe = """
    const b = getComputedStyle(document.body), h = getComputedStyle(document.documentElement);
    return JSON.stringify([b.color, b.backgroundColor, h.backgroundColor, b.fontFamily, b.fontSize, b.margin, b.padding, b.lineHeight, b.maxWidth, b.fontWeight]);
    """

    // clear-clause: html-pages#1.1
    @Test("html-pages#1.1: a page with its own colours shows them, in light and dark mode alike")
    func ownColoursInBothModes() async throws {
        let source = "<!doctype html><html><body style=\"background: navy; color: white\"><p>hi</p></body></html>"
        for dark in [false, true] {
            let h = B3Host(text: source, dark: dark)
            defer { h.tearDown() }
            await h.open(source)
            let color = try await h.string("return getComputedStyle(document.body).color;", page: true)
            let background = try await h.string("return getComputedStyle(document.body).backgroundColor;", page: true)
            #expect(color == "rgb(255, 255, 255)", "clause 1.1 (dark \(dark)): expected white text, got \(color)")
            #expect(background == "rgb(0, 0, 128)", "clause 1.1 (dark \(dark)): expected navy, got \(background)")
            // Colour management shifts snapshot pixels a little; compare with a tolerance.
            if let p = await pixel(of: h.webView, x: 300, y: 300) {
                #expect(p.b >= 100 && p.b <= 170 && p.r <= 40 && p.g <= 50,
                        "clause 1.1 (dark \(dark)): expected navy pixels, got \(p)")
            }
        }
    }

    // clear-clause: html-pages#1.1
    @Test("html-pages#1.1: a page without colours shows black text on white in dark mode too, with no editor or app styles")
    func plainPageBlackOnWhite() async throws {
        let source = "<!doctype html><html><body><p>plain</p></body></html>"
        for dark in [false, true] {
            let h = B3Host(text: source, dark: dark)
            defer { h.tearDown() }
            await h.open(source)
            let color = try await h.string("return getComputedStyle(document.body).color;", page: true)
            #expect(color == "rgb(0, 0, 0)", "clause 1.1 (dark \(dark)): expected black text, got \(color)")
            if let p = await pixel(of: h.webView, x: 600, y: 400) {
                #expect(p.r >= 245 && p.g >= 245 && p.b >= 245, "clause 1.1 (dark \(dark)): expected a white page, got \(p)")
            }
            let probe = try await h.string(Self.styleProbe, page: true)
            let bare = try await bareStyles(source, dark: dark)
            #expect(probe == bare, "clause 1.1 (dark \(dark)): expected the browser's own styles \(bare), got \(probe)")
        }
    }

    // clear-clause: html-pages#1.1
    @Test("html-pages#1.1: the page is drawn at the window's zoom")
    func pageZoom() async throws {
        let source = "<!doctype html><html><body><p>plain</p></body></html>"
        let h = B3Host(text: source, zoom: 1)
        defer { h.tearDown() }
        await h.open(source)
        let normal = try await h.int("return window.innerWidth;", page: true)
        h.host.setZoom(1.5)
        try await Task.sleep(for: .milliseconds(200))
        let zoomed = try await h.int("return window.innerWidth;", page: true)
        let ratio = Double(normal) / Double(max(zoomed, 1))
        #expect(abs(ratio - 1.5) < 0.05 || h.webView.pageZoom == 1.5 || h.webView.magnification == 1.5,
                "clause 1.1: expected the page at zoom 1.5, innerWidth went from \(normal) to \(zoomed)")
    }

    // clear-clause: html-pages#1.1
    @Test("html-pages#1.1: the page's base URL is the document's folder")
    func baseURLIsDocumentFolder() async throws {
        let url = URL(fileURLWithPath: "/tmp/B3Site/page.html")
        let h = B3Host(text: "<p>x</p>", documentURL: url)
        defer { h.tearDown() }
        await h.open("<!doctype html><html><body><p>x</p></body></html>")
        let base = try await h.string("return document.baseURI;", page: true)
        #expect(base == h.server.baseURL(forDocument: url), "clause 1.1: expected base URL \(h.server.baseURL(forDocument: url)), got \(base)")
    }

    // MARK: 1.2

    // clear-clause: html-pages#1.2
    @Test("html-pages#1.2: every window's controller starts with Run Scripts off, remembering nothing")
    func controllerStartsOff() {
        let first = RenderedPaneUnit.makeEditorController()
        #expect(first.runsScripts == false, "clause 1.2: expected Run Scripts off in a new window")
        first.runsScripts = true
        #expect(first.runsScripts == true, "clause 1.2: expected the toggle to hold while the window lives")
        let second = RenderedPaneUnit.makeEditorController()
        #expect(second.runsScripts == false, "clause 1.2: expected Run Scripts off in the next window, not remembered")
        first.runsScripts = false
        let third = RenderedPaneUnit.makeEditorController()
        #expect(third.runsScripts == false, "clause 1.2: expected Run Scripts off in a new window")
    }

    // clear-clause: html-pages#1.2
    @Test("html-pages#1.2: the page's JavaScript is off for an HTML page opened with Run Scripts off")
    func contentJavaScriptOff() {
        #expect(RenderedPaneUnit.allowsContentJavaScript(in: .html(runsScripts: false)) == false, "clause 1.2: expected the page's scripts off")
        #expect(RenderedPaneUnit.allowsContentJavaScript(in: .html(runsScripts: true)) == true, "clause 3.2: expected the page's scripts on while running")
    }

    // clear-clause: html-pages#1.2
    @Test("html-pages#1.2: a script that writes Hello leaves the div empty when the page opens")
    func scriptDoesNotRunOnOpen() async throws {
        let source = "<!doctype html><html><body><div id=\"d\"></div><script>document.getElementById('d').textContent = 'Hello';</script></body></html>"
        let h = B3Host(text: source)
        defer { h.tearDown() }
        await h.open(source)
        let text = try await h.string("return document.getElementById('d').textContent;", page: true)
        #expect(text == "", "clause 1.2: expected the div empty, got \(text.debugDescription)")
    }

    // MARK: 1.3, 1.4

    // clear-clause: html-pages#1.3
    @Test("html-pages#1.3: the pane shows a script as one empty template and nothing it writes")
    func scriptAsTemplateInPane() async throws {
        let source = "<p>x</p><script>document.write('hi')</script>"
        let h = B3Host(text: source)
        defer { h.tearDown() }
        await h.open(source)
        let text = try await h.string("return document.body.innerText.trim();", page: true)
        let templates = try await h.int("return document.querySelectorAll('template[data-markdown-studio-script]').length;", page: true)
        #expect(text == "x", "clause 1.3: expected only \"x\", got \(text.debugDescription)")
        #expect(templates == 1, "clause 1.3: expected one placeholder, got \(templates)")
    }

    // clear-clause: html-pages#1.4
    @Test("html-pages#1.4: new source from the HTML pane shows in place, without reloading, scroll kept")
    func newSourceShownInPlace() async throws {
        func page(_ word: String) -> String {
            var s = "<!doctype html><html><head><title>T</title></head><body>\n"
            for i in 0..<120 { s += "<p>Paragraph \(i) \(i == 60 ? word : "text") here</p>\n" }
            return s + "</body></html>"
        }
        let h = B3Host(text: page("a"))
        defer { h.tearDown() }
        await h.open(page("a"))
        _ = try await h.run("window.scrollTo(0, 1500); window.__b3 = 'alive';")
        try await Task.sleep(for: .milliseconds(100))
        let before = try await h.int("return Math.round(window.scrollY);")
        h.host.show(page("typed"))
        let shown = await h.wait { try await h.bool("return document.body.innerText.includes('Paragraph 60 typed');", page: true) }
        #expect(shown, "clause 1.4: expected the new text shown at once")
        let after = try await h.int("return Math.round(window.scrollY);")
        let alive = try await h.string("return String(window.__b3);")
        #expect(abs(after - before) <= 2, "clause 1.4: expected scroll \(before) kept, got \(after)")
        #expect(alive == "alive", "clause 1.4: expected no reload, but the page's state was reset")
        try await Task.sleep(for: .milliseconds(300))
        #expect(h.log.changes.isEmpty, "clause 1.4: showing source is not an edit, but the pane wrote \(h.log.changes.count) times")
    }

    // MARK: 1.5

    // clear-clause: html-pages#1.5
    @Test("html-pages#1.5: saving into another folder loads the page again so css/site.css resolves there")
    func folderChangeReloads() async throws {
        let source = "<!doctype html><html><head><link rel=\"stylesheet\" href=\"css/site.css\"></head><body><p>x</p></body></html>"
        let files = B3FileLog(contents: ["site.css": "body { background: rgb(1, 2, 3); }"])
        let first = URL(fileURLWithPath: "/tmp/B3Untitled/page.html")
        let second = URL(fileURLWithPath: "/tmp/B3Site/page.html")
        let h = B3Host(text: source, documentURL: first, files: files)
        defer { h.tearDown() }
        await h.open(source)
        _ = try await h.run("window.__b3 = 'old';")
        files.requested.removeAll()
        h.host.setDocumentURL(second)
        await h.host.waitUntilShown()
        let ok = await h.wait { try await h.string("return getComputedStyle(document.body).backgroundColor;", page: true) == "rgb(1, 2, 3)" }
        let base = try await h.string("return document.baseURI;", page: true)
        let marker = try await h.string("return String(window.__b3);")
        #expect(base == h.server.baseURL(forDocument: second), "clause 1.5: expected base URL \(h.server.baseURL(forDocument: second)), got \(base)")
        #expect(marker != "old", "clause 1.5: expected the page loaded again")
        #expect(ok, "clause 1.5: expected the stylesheet to load from the new folder")
        #expect(files.requested.map(\.path).contains("/tmp/B3Site/css/site.css"), "clause 1.5: expected a read of /tmp/B3Site/css/site.css, got \(files.requested.map(\.path))")
        #expect(!files.requested.map(\.path).contains { $0.hasPrefix("/tmp/B3Untitled") }, "clause 1.5: expected nothing resolved against the old folder, got \(files.requested.map(\.path))")
    }

    // MARK: 2.1

    // clear-clause: html-pages#2.1
    @Test("html-pages#2.1: an edit on the page is passed on as the document's whole new source, once")
    func editWritesWholeSource() async throws {
        let h = B3Host(text: b3PaneDoc)
        defer { h.tearDown() }
        await h.open(b3PaneDoc)
        let start = ContinuousClock.now
        _ = try await h.run(B3Host.prelude + "const n = B3textNodes()[1]; const r = document.createRange(); r.setStart(n, n.data.length); r.collapse(true); getSelection().removeAllRanges(); getSelection().addRange(r); document.execCommand('insertText', false, '!');")
        let result = await h.nextChange(timeout: .milliseconds(1200))
        let expected = b3PaneDoc.replacingOccurrences(of: "<p>Second</p>", with: "<p>Second!</p>")
        #expect(result == expected, "clause 2.1: expected \(String(describing: expected.debugDescription)), got \(String(describing: result))")
        #expect(h.log.changes.count == 1, "clause 2.1: expected one write, got \(h.log.changes.count)")
        if let first = h.log.changes.first {
            #expect(first.at - start >= .milliseconds(100), "clause 2.1: expected the write about 120 ms after the change, got \(first.at - start)")
        }
    }

    // MARK: 3.2 - 3.4

    private let scriptPage = "<!doctype html><html><body><div id=\"d\"></div><p>text</p><script>document.getElementById('d').textContent = 'Hello';</script></body></html>"

    // clear-clause: html-pages#3.2
    @Test("html-pages#3.2: Run Scripts on shows what the scripts make, not editable; off shows the empty div, editable again")
    func runScriptsToggle() async throws {
        let h = B3Host(text: scriptPage)
        defer { h.tearDown() }
        await h.open(scriptPage)
        let emptyAtFirst = try await h.string("return document.getElementById('d').textContent;", page: true)
        #expect(emptyAtFirst == "", "clause 3.2: expected the div empty first, got \(emptyAtFirst.debugDescription)")

        h.host.setContent(.html(runsScripts: true))
        await h.host.waitUntilShown()
        let hello = await h.wait { try await h.string("return document.getElementById('d').textContent;", page: true) == "Hello" }
        #expect(hello, "clause 3.2: expected \"Hello\" with scripts running")
        let editableOn = try await h.bool("return document.designMode === 'on' || document.body.isContentEditable;", page: true)
        #expect(!editableOn, "clause 3.2: expected the page not editable while scripts run")
        let before = h.log.changes.count
        _ = try await h.runInPage("""
        const n = document.querySelector('p').firstChild; const r = document.createRange(); r.setStart(n, 0); r.collapse(true);
        getSelection().removeAllRanges(); getSelection().addRange(r); document.execCommand('insertText', false, 'zz');
        """)
        let typed = try await h.string("return document.querySelector('p').textContent;", page: true)
        #expect(typed == "text", "clause 3.2: expected typing to do nothing, page shows \(typed.debugDescription)")
        try await Task.sleep(for: .milliseconds(300))
        #expect(h.log.changes.count == before, "clause 3.2: expected nothing written while scripts run")

        h.host.setContent(.html(runsScripts: false))
        await h.host.waitUntilShown()
        let emptyAgain = await h.wait { try await h.string("return document.getElementById('d').textContent;", page: true) == "" }
        #expect(emptyAgain, "clause 3.2: expected the div empty again with scripts off")
        let scripts = try await h.int("return document.querySelectorAll('template[data-markdown-studio-script]').length;", page: true)
        #expect(scripts == 1, "clause 3.2: expected the script shown as a placeholder again, got \(scripts)")
        h.log.changes.removeAll()
        _ = try await h.run(B3Host.prelude + "const n = B3textNodes()[0]; n.data = 'edited'; document.body.dispatchEvent(new Event('input', {bubbles: true}));")
        let written = await h.nextChange()
        #expect(written?.contains("edited") == true, "clause 3.2: expected the page editable again, got \(String(describing: written))")
    }

    // clear-clause: html-pages#3.3
    @Test("html-pages#3.3: while scripts run, source typed 100 ms apart reloads the page once, 600 ms after the last change")
    func runningPageReloadsAfterQuiet() async throws {
        func source(_ word: String) -> String {
            "<!doctype html><html><body><p id=\"p\">\(word)</p><script>window.__b3 = 'loaded';</script></body></html>"
        }
        let h = B3Host(text: source(""), content: .html(runsScripts: true))
        defer { h.tearDown() }
        await h.open(source(""))
        let ready = await h.wait { try await h.string("return String(window.__b3);", page: true) == "loaded" }
        #expect(ready, "setup: expected the page's script to run")
        _ = try await h.runInPage("window.__b3 = 'first load';")
        var last = ContinuousClock.now
        for word in ["h", "he", "hel", "hell", "hello"] {
            h.host.show(source(word))
            last = .now
            try await Task.sleep(for: .milliseconds(100))
            let marker = try await h.string("return String(window.__b3);", page: true)
            #expect(marker == "first load", "clause 3.3: expected no reload on each keystroke, but the page reloaded after \(word.count) characters")
        }
        let reloaded = await h.wait(timeout: .milliseconds(2500)) { try await h.string("return String(window.__b3);", page: true) == "loaded" }
        let elapsed = ContinuousClock.now - last
        #expect(reloaded, "clause 3.3: expected the page to reload after the source stopped changing")
        #expect(elapsed >= .milliseconds(550), "clause 3.3: expected the reload 600 ms after the last change, got it after \(elapsed)")
        #expect(elapsed <= .milliseconds(1500), "clause 3.3: expected the reload about 600 ms after the last change, got it after \(elapsed)")
        let text = try await h.string("return document.getElementById('p').textContent;", page: true)
        #expect(text == "hello", "clause 3.3: expected the new source shown, got \(text.debugDescription)")
        _ = try await h.runInPage("window.__b3 = 'second load';")
        try await Task.sleep(for: .milliseconds(900))
        let marker = try await h.string("return String(window.__b3);", page: true)
        #expect(marker == "second load", "clause 3.3: expected a single reload, but the page loaded again")
    }

    // clear-clause: html-pages#3.4
    @Test("html-pages#3.4: whatever a running script adds to the page is never written to the source")
    func runningScriptNeverWritten() async throws {
        let source = "<!doctype html><html><body><p>x</p><script>document.body.appendChild(document.createElement('hr')); setInterval(() => document.body.appendChild(document.createElement('div')), 30);</script></body></html>"
        let h = B3Host(text: source, content: .html(runsScripts: true))
        defer { h.tearDown() }
        await h.open(source)
        try await Task.sleep(for: .milliseconds(700))
        let count = try await h.int("return document.querySelectorAll('div').length;", page: true)
        #expect(count > 0, "setup: expected the script to be adding elements, got \(count)")
        #expect(h.log.changes.isEmpty, "clause 3.4: expected the source unchanged, but the pane wrote \(h.log.changes.count) times")
    }

    // MARK: 4.2

    private func navigation(_ url: String, link: Bool = true, frame: RenderedNavigationFrame = .main) -> RenderedNavigation {
        RenderedNavigation(url: URL(string: url), frame: frame, isLinkActivation: link)
    }

    // clear-clause: html-pages#4.2
    @Test("html-pages#4.2: a clicked link does not navigate the editable pane; the page's own first load is allowed")
    func clickedLinkDoesNotNavigate() async throws {
        let h = B3Host(text: "<p>x</p>")
        defer { h.tearDown() }
        let base = h.server.baseURL(forDocument: URL(fileURLWithPath: "/tmp/B3Site/page.html"))
        let click = RenderedPaneUnit.navigationDecision(for: navigation("https://example.com/"), in: .html(runsScripts: false),
                                                        baseURL: base, isLoadingPage: false, localFiles: h.server)
        #expect(click != .allow, "clause 4.2: expected a clicked link not to navigate the pane, got \(click)")
        let load = RenderedPaneUnit.navigationDecision(for: navigation(base, link: false), in: .html(runsScripts: false),
                                                       baseURL: base, isLoadingPage: true, localFiles: h.server)
        #expect(load == .allow, "clause 4.2: expected the page's own load allowed, got \(load)")
    }

    // clear-clause: html-pages#4.2
    @Test("html-pages#4.2: ⌘-clicking a web link opens it in the default browser")
    func commandClickOpensLink() {
        #expect(RenderedPaneUnit.linkToOpen(fromMessage: "https://example.com/") == URL(string: "https://example.com/"),
                "clause 4.2: expected https://example.com/ to open")
        #expect(RenderedPaneUnit.linkToOpen(fromMessage: "mailto:a@example.com") == URL(string: "mailto:a@example.com"),
                "clause 4.2: expected the mail address to open")
        #expect(RenderedPaneUnit.linkToOpen(fromMessage: "javascript:alert(1)") == nil, "clause 4.2: expected a javascript: address not to open")
    }
}

/// The spec's running example (html-pages#2.2).
let b3PaneDoc = """
<!doctype html>
<html>
  <head>
    <title>T</title>
    <script src='a.js'></script>
  </head>
  <body>
    <!-- note -->
    <p class='x'>Hello &copy; world</p>
    <p>Second</p>
    <script>var x = 1 < 2;</script>
  </body>
</html>
"""
