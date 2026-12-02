import AppKit
import WebKit
import FindReplaceContract
import LinkedScrollingContract
import LocalFilesContract
import HTMLEditingContract
import RenderedPaneContract
import RenderedPane
import HTMLEditing
import LocalFiles

/// Every text the host passed to `onTextChange`, with when.
@MainActor
final class B3ChangeLog {
    var changes: [(text: String, at: ContinuousClock.Instant)] = []
    var texts: [String] { changes.map(\.text) }
}

/// Allows every file, as a user who has given access.
@MainActor
final class B3Access: FolderAccessing {
    func canRead(_ file: URL) -> Bool { true }
    func requestAccess(startingAt folder: URL, in window: NSWindow?) async -> Bool { true }
}

/// The files the server was asked to read, in order.
@MainActor
final class B3FileLog {
    var requested: [URL] = []
    let contents: [String: String]
    init(contents: [String: String] = [:]) { self.contents = contents }
}

/// A link opener that opens nothing, so no test opens a real address or file.
@MainActor
final class B3RecordingOpener: RenderedLinkOpening {
    var opened: [RenderedLinkDestination] = []
    func open(_ destination: RenderedLinkDestination) { opened.append(destination) }
}

/// One rendered editor for an HTML document, driven directly through `RenderedPaneUnit.makeEditorHost`.
@MainActor
final class B3Host {
    let host: any RenderedEditorHosting
    let log = B3ChangeLog()
    let controller: any EditorControlling
    let window: NSWindow
    let server: any LocalFileServing
    let files: B3FileLog
    var webView: WKWebView { host.webView }

    init(text: String, content: RenderedContent = .html(runsScripts: false), documentURL: URL? = nil, zoom: Double = 1,
         files: B3FileLog = B3FileLog(), dark: Bool = false) {
        self.files = files
        let log = files
        server = LocalFilesUnit.makeFileServer(access: B3Access(), readFile: { url in
            MainActor.assumeIsolated { log.requested.append(url) }
            if let text = MainActor.assumeIsolated({ log.contents[url.lastPathComponent] }) { return Data(text.utf8) }
            throw URLError(.fileDoesNotExist)
        })
        controller = RenderedPaneUnit.makeEditorController()
        let resources = RenderedPageResources(markdownPageHTML: "<!doctype html><html><body></body></html>",
                                              htmlEditingScript: HTMLEditingUnit.editingScriptSource)
        let configuration = RenderedEditorConfiguration(
            content: content, isEditable: true, zoom: zoom, documentURL: documentURL, resources: resources,
            localFiles: RenderedPaneLocalFiles(access: B3Access(), server: server), controller: controller,
            find: nil, scroll: nil, opener: B3RecordingOpener())
        let changeLog = self.log
        host = RenderedPaneUnit.makeEditorHost(configuration: configuration, onTextChange: { text in
            MainActor.assumeIsolated { changeLog.changes.append((text, .now)) }
        })
        window = NSWindow(contentRect: NSRect(x: -3000, y: -3000, width: 800, height: 600), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = host.webView
        if dark { window.appearance = NSAppearance(named: .darkAqua) }
        window.orderFrontRegardless()
    }

    /// Shows `text` and waits until the page shows it.
    func open(_ text: String) async {
        host.show(text)
        await host.waitUntilShown()
    }

    func tearDown() { window.orderOut(nil) }

    /// Runs a function body in the editing script's content world.
    @discardableResult
    func run(_ body: String, _ arguments: [String: Any] = [:]) async throws -> Any? {
        try await host.webView.callAsyncJavaScript(body, arguments: arguments, in: nil, contentWorld: host.contentWorld)
    }

    /// Runs a function body in the page's own world.
    @discardableResult
    func runInPage(_ body: String, _ arguments: [String: Any] = [:]) async throws -> Any? {
        try await host.webView.callAsyncJavaScript(body, arguments: arguments, in: nil, contentWorld: .page)
    }

    func string(_ body: String, page: Bool = false) async throws -> String {
        let value = page ? try await runInPage(body) : try await run(body)
        return (value as? String) ?? ""
    }

    func int(_ body: String, page: Bool = false) async throws -> Int {
        let value = page ? try await runInPage(body) : try await run(body)
        return (value as? NSNumber)?.intValue ?? -1
    }

    func bool(_ body: String, page: Bool = false) async throws -> Bool {
        let value = page ? try await runInPage(body) : try await run(body)
        return (value as? NSNumber)?.boolValue ?? false
    }

    /// Waits until `condition` holds (up to `timeout`); returns whether it did.
    func wait(timeout: Duration = .milliseconds(1500), until condition: () async throws -> Bool) async -> Bool {
        let deadline = ContinuousClock.now + timeout
        while ContinuousClock.now < deadline {
            if (try? await condition()) == true { return true }
            try? await Task.sleep(for: .milliseconds(20))
        }
        return (try? await condition()) == true
    }

    /// Waits for the next text the host writes (and a short quiet period after it).
    func nextChange(timeout: Duration = .milliseconds(900)) async -> String? {
        let before = log.changes.count
        let deadline = ContinuousClock.now + timeout
        while log.changes.count == before && ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        guard log.changes.count > before else { return nil }
        try? await Task.sleep(for: .milliseconds(150))
        return log.texts.last
    }

    static let prelude = """
    function B3textNodes() {
      const out = [];
      const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_ELEMENT, {
        acceptNode(n) {
          if (n.nodeType === 1) { const t = n.tagName; return (t === 'SCRIPT' || t === 'TEMPLATE') ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_SKIP; }
          return /\\S/.test(n.data) ? NodeFilter.FILTER_ACCEPT : NodeFilter.FILTER_SKIP;
        }
      });
      while (walker.nextNode()) out.push(walker.currentNode);
      return out;
    }
    function B3select(node, from, to) {
      const r = document.createRange(); r.setStart(node, from); r.setEnd(node, to);
      const s = getSelection(); s.removeAllRanges(); s.addRange(r);
    }
    """

    func select(node: Int, from: Int, to: Int) async throws {
        _ = try await run(Self.prelude + "B3select(B3textNodes()[node], from, to);", ["node": node, "from": from, "to": to])
    }
}
