// A WKWebView harness: loads a page, calls its functions, collects the messages it posts.
import AppKit
import Foundation
import Testing
import WebKit
import FindReplaceContract

@MainActor
final class DWebPage: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
    let webView: WKWebView
    let window: NSWindow
    let world: WKContentWorld
    private(set) var messages: [(name: String, body: Any)] = []
    private var loadWaiter: CheckedContinuation<Void, Never>?

    init(world: WKContentWorld, handlers: [String], userScripts: [String] = [], size: CGSize = CGSize(width: 800, height: 600)) {
        _ = NSApplication.shared
        self.world = world
        let configuration = WKWebViewConfiguration()
        webView = WKWebView(frame: CGRect(origin: .zero, size: size), configuration: configuration)
        window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
        super.init()
        for name in handlers { configuration.userContentController.add(self, contentWorld: world, name: name) }
        for source in userScripts {
            configuration.userContentController.addUserScript(WKUserScript(source: source, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: world))
        }
        webView.navigationDelegate = self
        window.contentView = webView
        window.orderBack(nil)
    }

    func close() {
        webView.configuration.userContentController.removeAllScriptMessageHandlers()
        window.orderOut(nil)
    }

    // MARK: Loading

    func load(_ html: String) async {
        await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in
            loadWaiter = c
            webView.loadHTMLString(html, baseURL: nil)
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) { finishLoad() }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) { finishLoad() }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) { finishLoad() }
    private func finishLoad() { loadWaiter?.resume(); loadWaiter = nil }

    // MARK: Messages

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        let name = message.name
        let body = message.body
        messages.append((name, body))
    }

    func messages(named name: String) -> [Any] { messages.filter { $0.name == name }.map(\.body) }
    func clearMessages() { messages.removeAll() }

    /// Waits until a message called `name` beyond the first `skip` arrives.
    func waitForMessage(_ name: String, skipping skip: Int = 0, timeout: Duration = .seconds(2)) async -> Any? {
        let found = await dWait(timeout: timeout) { messages(named: name).count > skip }
        return found ? messages(named: name)[skip] : nil
    }

    // MARK: Scripts

    @discardableResult
    func call(_ body: String, _ arguments: [String: Any] = [:]) async -> Any? {
        do {
            return try await webView.callAsyncJavaScript(body, arguments: arguments, in: nil, contentWorld: world)
        } catch {
            Issue.record("script failed: \(error) in `\(body)`")
            return nil
        }
    }

    func string(_ body: String, _ arguments: [String: Any] = [:]) async -> String? { await call(body, arguments) as? String }
    func number(_ body: String, _ arguments: [String: Any] = [:]) async -> Double? { (await call(body, arguments) as? NSNumber)?.doubleValue }
    func bool(_ body: String, _ arguments: [String: Any] = [:]) async -> Bool? { (await call(body, arguments) as? NSNumber)?.boolValue }

    func wait(ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }

    // MARK: Find API (RenderedFindScriptAPI)

    static func json(_ search: FindSearch) -> [String: Any] {
        ["query": search.query, "isRegex": search.isRegex, "matchCase": search.matchCase, "mode": search.mode.rawValue]
    }

    static func decode(_ text: String?, _ what: String) -> FindResult? {
        guard let text, let data = text.data(using: .utf8), let result = try? JSONDecoder().decode(FindResult.self, from: data) else {
            Issue.record("\(what) did not return a FindResult JSON string: \(String(describing: text))")
            return nil
        }
        return result
    }

    func findSearch(_ search: FindSearch?) async -> FindResult? {
        let text: String?
        if let search { text = await string("return findSearch(s)", ["s": DWebPage.json(search)]) }
        else { text = await string("return findSearch(null)") }
        return DWebPage.decode(text, "findSearch")
    }
    func findSelect(_ index: Int) async -> FindResult? { DWebPage.decode(await string("return findSelect(i)", ["i": index]), "findSelect") }
    func findReplace(_ index: Int, _ replacement: String) async -> FindResult? {
        DWebPage.decode(await string("return findReplace(i, r)", ["i": index, "r": replacement]), "findReplace")
    }
    func findReplaceAll(_ replacement: String) async -> FindResult? {
        DWebPage.decode(await string("return findReplaceAll(r)", ["r": replacement]), "findReplaceAll")
    }
    func selectedText() async -> String? { await string("return selectedText()") }
}

/// Words, for generated page text: no Markdown or HTML syntax characters.
let dPageAlphabet = ["a", "b", "c", "A", "C", "é", "É", "1", "_"]
let dPageMarkdownAlphabet = ["a", "b", "c", "A", "C", "é", "É", "1"]

func dEscapeHTML(_ s: String) -> String {
    s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
}

