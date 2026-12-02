import AppKit
import Foundation
import Observation
import Testing
import WebKit
import LocalFilesContract
import RenderedPaneContract
import RenderedPane
import MarkdownEditing
import MarkdownFormat
import SyntaxColouring
import HTMLEditing

// Builder tests (not evidence): web-content-safety#2.5, #2.7, #2.8, #3.4; rendered-editing#6.5, #9.2, #10.3. Nothing
// here opens a real address: every host gets a recording opener.

private final class RecordingOpener: RenderedLinkOpening {
    var opened: [RenderedLinkDestination] = []
    func open(_ destination: RenderedLinkDestination) { opened.append(destination) }
}

/// Serves nothing, but knows `localfile:` addresses, as the real server does.
private final class EmptyFileServer: LocalFileServing {
    func baseURL(forDocument document: URL?) -> String {
        guard let folder = document?.deletingLastPathComponent().path else { return "" }
        return "localfile://file" + folder + "/"
    }
    func fileURL(for url: URL) -> URL? {
        url.scheme == LocalFileScheme.scheme ? URL(fileURLWithPath: url.path(percentEncoded: false)) : nil
    }
    func load(_ url: URL) -> LocalFileLoadResult { fileURL(for: url) == nil ? .notLocalFile : .blocked }
    func makeSchemeHandler(onBlocked: @escaping @MainActor () -> Void) -> any WKURLSchemeHandler {
        EmptySchemeHandler(onBlocked: onBlocked)
    }
}

private final class EmptySchemeHandler: NSObject, WKURLSchemeHandler {
    let onBlocked: @MainActor () -> Void
    init(onBlocked: @escaping @MainActor () -> Void) { self.onBlocked = onBlocked }
    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        onBlocked()
        task.didFailWithError(URLError(.noPermissionsToReadFile))
    }
    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}
}

private final class NoAccess: FolderAccessing {
    func canRead(_ file: URL) -> Bool { false }
    func requestAccess(startingAt folder: URL, in window: NSWindow?) async -> Bool { false }
}

/// A controller written apart from the pane's own (rendered-editing#10.3's example).
@Observable
private final class TestController: EditorControlling {
    var formattingState = FormattingState()
    var isEditingLink = false
    var runsScripts = false
    var isImageAccessNeeded = false
    @ObservationIgnored weak var editor: (any RenderedEditorCommanding)?
    func perform(_ command: EditorCommand) { editor?.run(command) }
    func toggleBulletList() {}
    func toggleNumberedList() {}
}

@MainActor
private final class Rig {
    let host: any RenderedEditorHosting
    let opener = RecordingOpener()
    let window: NSWindow
    var written: [String] = []

    init(_ content: RenderedContent, editable: Bool = true, document: String? = "/Users/me/Docs/page.html",
         controller: (any EditorControlling)? = nil) {
        let resources = RenderedPageResources(
            markdownPageHTML: MarkdownEditingUnit.editorPageHTML(converterScript: MarkdownFormatUnit.converterScriptSource,
                                                                 tokenizerScript: SyntaxColouringUnit.tokenizerScriptSource),
            htmlEditingScript: HTMLEditingUnit.editingScriptSource)
        let configuration = RenderedEditorConfiguration(
            content: content, isEditable: editable, zoom: 1, documentURL: document.map { URL(fileURLWithPath: $0) },
            resources: resources, localFiles: editable ? RenderedPaneLocalFiles(access: NoAccess(), server: EmptyFileServer()) : nil,
            controller: controller, find: nil, scroll: nil, opener: opener)
        var box: Rig?
        host = RenderedPaneUnit.makeEditorHost(configuration: configuration) { box?.written.append($0) }
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 800, height: 600), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host.webView
        box = self
    }

    func show(_ text: String) async {
        host.show(text)
        await host.waitUntilShown()
    }

    func js(_ body: String, _ arguments: [String: Any] = [:]) async -> Any? {
        try? await host.webView.callAsyncJavaScript(body, arguments: arguments, contentWorld: .page)
    }

    /// Clicks the element with `id` as a user would, with ⌘ held or not.
    func click(_ id: String, command: Bool = false) async {
        _ = await js("""
        document.getElementById(id).dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, view: window, metaKey: command }));
        """, ["id": id, "command": command])
        try? await Task.sleep(for: .milliseconds(400))
    }
}

private func decide(_ url: String, _ frame: RenderedNavigationFrame = .main, link: Bool = true,
                    _ content: RenderedContent = .html(runsScripts: true)) -> RenderedNavigationDecision {
    RenderedPaneUnit.navigationDecision(
        for: RenderedNavigation(url: URL(string: url), frame: frame, isLinkActivation: link), in: content,
        baseURL: "localfile://file/Users/me/Docs/", isLoadingPage: false, localFiles: EmptyFileServer())
}

@MainActor
struct RenderedPaneLinkTests {
    @Test func followedLinkDecisions() {
        #expect(decide("https://example.com/docs") == .cancelAndOpen(.system(URL(string: "https://example.com/docs")!)))
        #expect(decide("MAILTO:me@example.com") == .cancelAndOpen(.system(URL(string: "MAILTO:me@example.com")!)))
        #expect(decide("localfile://file/Users/me/Docs/other.html") == .cancelAndOpen(.document(URL(fileURLWithPath: "/Users/me/Docs/other.html"))))
        #expect(decide("localfile://file/Users/me/Docs/other.md#part") == .cancelAndOpen(.document(URL(fileURLWithPath: "/Users/me/Docs/other.md"))))
        #expect(decide("localfile://file/Users/me/Docs/#intro") == .cancel)
        for url in ["file:///Applications/Calculator.app", "file:///Users/me/Docs/run.command", "javascript:alert(1)",
                    "ftp://example.com/f", "tel:123", "x-apple.systempreferences:", "data:text/html,x"] {
            #expect(decide(url) == .cancel, "\(url)")
        }
        #expect(decide("https://example.com/", .newWindow) == .cancelAndOpen(.system(URL(string: "https://example.com/")!)))
        #expect(decide("file:///etc/hosts", .newWindow) == .cancel)
        #expect(decide("HTTPS://Example.com/a", .main, .markdown) == .cancelAndOpen(.system(URL(string: "HTTPS://Example.com/a")!)))
    }

    @Test func htmlPageWithScriptsHandsLinksToTheOpener() async {
        let rig = Rig(.html(runsScripts: true))
        await rig.show(##"<p><a id="web" href="https://example.com/">w</a> <a id="rel" href="other.md">r</a> <a id="file" href="file:///etc/hosts">f</a> <a id="frag" href="#intro">i</a></p>"##)
        let page = rig.host.webView.url
        for id in ["web", "rel", "file", "frag"] { await rig.click(id) }
        #expect(rig.opener.opened == [.system(URL(string: "https://example.com/")!),
                                      .document(URL(fileURLWithPath: "/Users/me/Docs/other.md"))])
        // WebKit scrolls to #intro in the page itself without asking the pane: the page stays, only its fragment changes.
        #expect(rig.host.webView.url?.absoluteString.replacingOccurrences(of: "#intro", with: "") == page?.absoluteString)
    }

    @Test func readOnlyViewHandsLinksOnAndNeverRunsJavaScript() async {
        let rig = Rig(.markdown, editable: false, document: nil)
        await rig.show("[site](https://example.com) [x](javascript:document.title='ran') [f](file:///etc/hosts)\n")
        _ = await rig.js("document.title = 'before'; document.querySelectorAll('a').forEach((a, i) => a.id = 'a' + i)")
        await rig.click("a0")
        await rig.click("a1")
        await rig.click("a1", command: true)
        await rig.click("a2")
        // WebKit gives the link's address in its normalised form.
        #expect(rig.opener.opened == [.system(URL(string: "https://example.com/")!)], "\(rig.opener.opened)")
        #expect(await rig.js("return document.title") as? String == "before")
        #expect(await rig.js("return document.getElementById('editor') !== null") as? Bool == true)
    }

    @Test func editableMarkdownOpensOnlyCommandClickedWebLinks() async {
        let rig = Rig(.markdown, document: "/Users/me/Docs/note.md")
        await rig.show("<div><a id=\"raw\" href=\"https://example.com\">x</a></div>\n\n[docs](https://example.com/docs) [f](file:///etc/hosts) [j](javascript:document.title='ran')\n")
        _ = await rig.js("document.title = 'before'; document.querySelectorAll('p a').forEach((a, i) => a.id = 'p' + i)")
        await rig.click("raw")
        await rig.click("p0")
        await rig.click("p2")
        #expect(rig.opener.opened.isEmpty)
        await rig.click("p0", command: true)
        await rig.click("p1", command: true)
        await rig.click("p2", command: true)
        #expect(rig.opener.opened == [.system(URL(string: "https://example.com/docs")!)])
        #expect(await rig.js("return document.title") as? String == "before")
    }

    @Test func substitutionsAreOffInAnEditablePane() async throws {
        for content in [RenderedContent.markdown, .html(runsScripts: false)] {
            let rig = Rig(content, document: content == .markdown ? "/Users/me/Docs/note.md" : "/Users/me/Docs/page.html")
            await rig.show(content == .markdown ? "\"x\"\n" : "<p>say</p>")
            rig.window.makeFirstResponder(rig.host.webView)
            for action in [#selector(NSTextView.toggleAutomaticQuoteSubstitution(_:)),
                           #selector(NSTextView.toggleAutomaticDashSubstitution(_:)),
                           #selector(NSTextView.toggleAutomaticTextReplacement(_:))] {
                let item = NSMenuItem(title: "", action: action, keyEquivalent: "")
                _ = rig.host.webView.validateUserInterfaceItem(item)
                #expect(item.state == .off, "\(action) in \(content)")
            }
            // Type at the end of the text, as a key press would insert it.
            _ = await rig.js("""
            const el = document.querySelector('#editor p, body p'); el.focus?.();
            const r = document.createRange(); r.selectNodeContents(el); r.collapse(false);
            getSelection().removeAllRanges(); getSelection().addRange(r);
            """)
            rig.host.webView.insertText(content == .markdown ? "\"a\"--b's" : "\"hi\"")
            try await Task.sleep(for: .milliseconds(800))
            #expect(rig.written.last == (content == .markdown ? "\"x\"\"a\"--b's\n" : "<p>say\"hi\"</p>"), "\(rig.written)")
        }
    }

    @Test func anyConformingControllerWorks() async throws {
        let controller = TestController()
        let rig = Rig(.markdown, document: "/Users/me/Docs/note.md", controller: controller)
        await rig.show("a word b\n![p](images/photo.png)\n")
        #expect(controller.editor != nil)
        rig.window.makeFirstResponder(rig.host.webView)
        _ = await rig.js("""
        const t = document.querySelector('#editor p').firstChild; const r = document.createRange();
        r.setStart(t, 2); r.setEnd(t, 6); getSelection().removeAllRanges(); getSelection().addRange(r);
        document.dispatchEvent(new Event('selectionchange'));
        """)
        controller.perform(.bold)
        try await Task.sleep(for: .milliseconds(800))
        #expect(rig.written.last?.hasPrefix("a **word** b") == true, "\(rig.written)")
        #expect(controller.isImageAccessNeeded)
    }
}
