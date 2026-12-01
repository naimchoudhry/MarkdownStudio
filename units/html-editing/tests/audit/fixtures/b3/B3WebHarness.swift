import AppKit
import WebKit
import HTMLEditingContract
import HTMLEditing

/// Loads a page into a WKWebView and installs the editing script exactly as `HTMLEditingContract` describes:
/// a user script at document end, main frame only, in the named content world, with a handler for each message.
@MainActor
final class B3Page: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
    struct Message {
        let name: String
        let body: Any
        let at: ContinuousClock.Instant
    }

    let webView: WKWebView
    let window: NSWindow
    let world = WKContentWorld.world(name: HTMLEditingScript.contentWorldName)
    private(set) var messages: [Message] = []
    private(set) var loadCount = 0
    private var pageScriptsAllowed = false
    private var loadWaiter: CheckedContinuation<Void, Never>?

    override init() {
        let configuration = WKWebViewConfiguration()
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600), configuration: configuration)
        window = NSWindow(contentRect: NSRect(x: -3000, y: -3000, width: 800, height: 600),
                          styleMask: [.titled], backing: .buffered, defer: false)
        super.init()
        let script = WKUserScript(source: HTMLEditingUnit.editingScriptSource, injectionTime: .atDocumentEnd,
                                  forMainFrameOnly: true, in: world)
        configuration.userContentController.addUserScript(script)
        for message in HTMLEditorMessage.allCases {
            configuration.userContentController.add(self, contentWorld: world, name: message.rawValue)
        }
        webView.navigationDelegate = self
        window.contentView = webView
        window.orderFrontRegardless()
    }

    func tearDown() {
        for message in HTMLEditorMessage.allCases {
            webView.configuration.userContentController.removeScriptMessageHandler(forName: message.rawValue, contentWorld: world)
        }
        window.orderOut(nil)
        webView.navigationDelegate = nil
    }

    // MARK: Loading

    /// Loads `source` as the page, then calls `adoptSource` as the contract says. `editable: false` is a page whose
    /// scripts run.
    func load(_ source: String, editable: Bool = true, baseURL: URL? = nil) async throws {
        pageScriptsAllowed = !editable
        loadCount += 1
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            loadWaiter = continuation
            webView.loadHTMLString(source, baseURL: baseURL ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true))
        }
        _ = try await webView.callAsyncJavaScript("return window.adoptSource(source, editable);",
                                                  arguments: ["source": source, "editable": editable],
                                                  in: nil, contentWorld: world)
        window.makeFirstResponder(webView)
        messages.removeAll()
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 preferences: WKWebpagePreferences) async -> (WKNavigationActionPolicy, WKWebpagePreferences) {
        preferences.allowsContentJavaScript = pageScriptsAllowed
        return (.allow, preferences)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loadWaiter?.resume()
        loadWaiter = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        loadWaiter?.resume()
        loadWaiter = nil
    }

    // MARK: Messages

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        messages.append(Message(name: message.name, body: message.body, at: .now))
    }

    var sources: [String] { messages.filter { $0.name == HTMLEditorMessage.source.rawValue }.compactMap { $0.body as? String } }
    var sourceMessages: [Message] { messages.filter { $0.name == HTMLEditorMessage.source.rawValue } }

    func clearMessages() { messages.removeAll() }

    /// Waits for the next source write (up to `timeout`), then a short quiet period, and returns the last source
    /// written, or nil when nothing was written.
    func nextSource(timeout: Duration = .milliseconds(900), quiet: Duration = .milliseconds(150)) async -> String? {
        let before = sourceMessages.count
        let deadline = ContinuousClock.now + timeout
        while sourceMessages.count == before && ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        guard sourceMessages.count > before else { return nil }
        try? await Task.sleep(for: quiet)
        return sources.last
    }

    /// How many sources are written in `duration`.
    func writes(during duration: Duration) async -> [String] {
        let before = sourceMessages.count
        try? await Task.sleep(for: duration)
        return Array(sources.dropFirst(before))
    }

    /// The last message of `name` posted since the last `clearMessages()` (it may have arrived while a script call was
    /// still running), waiting up to `timeout` for one.
    func messageSince(named name: String, timeout: Duration = .milliseconds(900)) async -> Any? {
        let deadline = ContinuousClock.now + timeout
        while !messages.contains(where: { $0.name == name }) && ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        return messages.last(where: { $0.name == name })?.body
    }

    /// Waits for a message of `name` (up to `timeout`).
    func nextMessage(named name: String, timeout: Duration = .milliseconds(900)) async -> Any? {
        let before = messages.filter { $0.name == name }.count
        let deadline = ContinuousClock.now + timeout
        while messages.filter({ $0.name == name }).count == before && ContinuousClock.now < deadline {
            try? await Task.sleep(for: .milliseconds(10))
        }
        let all = messages.filter { $0.name == name }
        return all.count > before ? all.last?.body : nil
    }

    // MARK: Scripting

    /// Runs a function body in the editing script's content world.
    @discardableResult
    func run(_ body: String, _ arguments: [String: Any] = [:]) async throws -> Any? {
        try await webView.callAsyncJavaScript(body, arguments: arguments, in: nil, contentWorld: world)
    }

    func string(_ body: String, _ arguments: [String: Any] = [:]) async throws -> String {
        (try await run(body, arguments) as? String) ?? ""
    }

    func int(_ body: String, _ arguments: [String: Any] = [:]) async throws -> Int {
        (try await run(body, arguments) as? NSNumber)?.intValue ?? -1
    }

    func bool(_ body: String, _ arguments: [String: Any] = [:]) async throws -> Bool {
        (try await run(body, arguments) as? NSNumber)?.boolValue ?? false
    }

    /// Runs a function body in the page's own world (what the page's scripts would see).
    func pageString(_ body: String) async throws -> String {
        (try await webView.callAsyncJavaScript(body, arguments: [:], in: nil, contentWorld: .page) as? String) ?? ""
    }
}

/// DOM operations the evidence uses to edit "on the page". Text nodes are the non-blank text nodes of the body, in
/// document order, outside `<script>` and `<template>`; elements are the body's elements in document order, outside
/// those too.
enum B3JS {
    static let prelude = """
    function B3textNodes() {
      const out = [];
      const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT | NodeFilter.SHOW_ELEMENT, {
        acceptNode(n) {
          if (n.nodeType === 1) {
            const t = n.tagName;
            return (t === 'SCRIPT' || t === 'TEMPLATE') ? NodeFilter.FILTER_REJECT : NodeFilter.FILTER_SKIP;
          }
          return /\\S/.test(n.data) ? NodeFilter.FILTER_ACCEPT : NodeFilter.FILTER_SKIP;
        }
      });
      while (walker.nextNode()) out.push(walker.currentNode);
      return out;
    }
    function B3elements() {
      return Array.from(document.body.querySelectorAll('*')).filter(e => !e.closest('script, template'));
    }
    function B3changed() { document.body.dispatchEvent(new Event('input', { bubbles: true })); }
    function B3caret(node, offset) {
      const r = document.createRange();
      r.setStart(node, offset); r.collapse(true);
      const s = getSelection(); s.removeAllRanges(); s.addRange(r);
    }
    function B3select(node, from, to) {
      const r = document.createRange();
      r.setStart(node, from); r.setEnd(node, to);
      const s = getSelection(); s.removeAllRanges(); s.addRange(r);
    }
    """

    /// Replaces the data of text node `index` (a script-made edit of the text).
    static func setText(_ page: B3Page, node index: Int, to text: String) async throws {
        _ = try await page.run(prelude + "B3textNodes()[index].data = text; B3changed();",
                               ["index": index, "text": text])
    }

    /// Types `text` at the end of text node `index` with the browser's editing commands.
    static func type(_ page: B3Page, at index: Int, text: String) async throws {
        _ = try await page.run(prelude + """
        const n = B3textNodes()[index]; B3caret(n, n.data.length);
        document.execCommand('insertText', false, text);
        """, ["index": index, "text": text])
    }

    static func remove(_ page: B3Page, element index: Int) async throws {
        _ = try await page.run(prelude + "B3elements()[index].remove(); B3changed();", ["index": index])
    }

    /// Inserts `<tag>text</tag>` after element `index`.
    static func addAfter(_ page: B3Page, element index: Int, tag: String, text: String) async throws {
        _ = try await page.run(prelude + """
        const e = document.createElement(tag); if (text) e.textContent = text;
        B3elements()[index].after(e); B3changed();
        """, ["index": index, "tag": tag, "text": text])
    }

    static func setAttribute(_ page: B3Page, element index: Int, name: String, value: String) async throws {
        _ = try await page.run(prelude + "B3elements()[index].setAttribute(name, value); B3changed();",
                               ["index": index, "name": name, "value": value])
    }

    /// Selects `from..<to` of text node `index`.
    static func select(_ page: B3Page, node index: Int, from: Int, to: Int) async throws {
        _ = try await page.run(prelude + "B3select(B3textNodes()[index], from, to);",
                               ["index": index, "from": from, "to": to])
    }

    static func command(_ page: B3Page, _ name: String, _ value: String = "") async throws {
        _ = try await page.run("window.editorCommand(name, value);", ["name": name, "value": value])
    }
}
