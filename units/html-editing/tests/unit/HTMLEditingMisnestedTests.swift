// Builder tests: a check while building, never evidence.
import AppKit
import Foundation
import Testing
import WebKit
import HTMLEditingContract
import HTMLEditing

/// A page in a web view with the editing script installed as the contract describes.
@MainActor
final class MisnestedTestPage: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
    let webView: WKWebView
    let world = WKContentWorld.world(name: HTMLEditingScript.contentWorldName)
    private(set) var sources: [String] = []
    private var loadWaiter: CheckedContinuation<Void, Never>?

    override init() {
        let configuration = WKWebViewConfiguration()
        webView = WKWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600), configuration: configuration)
        super.init()
        configuration.userContentController.addUserScript(WKUserScript(
            source: HTMLEditingUnit.editingScriptSource, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: world))
        configuration.userContentController.add(self, contentWorld: world, name: HTMLEditorMessage.source.rawValue)
        webView.navigationDelegate = self
    }

    func tearDown() {
        webView.configuration.userContentController.removeScriptMessageHandler(forName: HTMLEditorMessage.source.rawValue, contentWorld: world)
        webView.navigationDelegate = nil
    }

    func load(_ source: String) async throws {
        await withCheckedContinuation { (continuation: CheckedContinuation<Void, Never>) in
            loadWaiter = continuation
            webView.loadHTMLString(source, baseURL: URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true))
        }
        _ = try await webView.callAsyncJavaScript("return window.adoptSource(source, true);", arguments: ["source": source],
                                                  in: nil, contentWorld: world)
        sources.removeAll()
    }

    func webView(_ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction,
                 preferences: WKWebpagePreferences) async -> (WKNavigationActionPolicy, WKWebpagePreferences) {
        preferences.allowsContentJavaScript = false
        return (.allow, preferences)
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        loadWaiter?.resume()
        loadWaiter = nil
    }

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        if let body = message.body as? String { sources.append(body) }
    }

    /// Runs `body` in the script's world, with `node` (the text node whose trimmed text is `word`) defined, and
    /// returns the source written back, or nil when nothing is written within a second.
    func edit(_ word: String, _ body: String) async throws -> String? {
        _ = try await webView.callAsyncJavaScript("""
            const walker = document.createTreeWalker(document.body, NodeFilter.SHOW_TEXT);
            let node = null;
            while (walker.nextNode()) if (walker.currentNode.data.trim() === word) { node = walker.currentNode; break; }
            if (!node) throw new Error('no text ' + word);
            const caret = offset => {
              const range = document.createRange(); range.setStart(node, offset); range.collapse(true);
              getSelection().removeAllRanges(); getSelection().addRange(range);
            };
            \(body)
            """, arguments: ["word": word], in: nil, contentWorld: world)
        let deadline = ContinuousClock.now + .seconds(1)
        while sources.isEmpty && ContinuousClock.now < deadline { try await Task.sleep(for: .milliseconds(10)) }
        try await Task.sleep(for: .milliseconds(150))
        return sources.last
    }

    func type(after word: String, _ text: String = "!") async throws -> String? {
        try await edit(word, "caret(node.data.indexOf(word) + word.length); document.execCommand('insertText', false, \(text.debugDescription));")
    }

    func delete(_ word: String) async throws -> String? {
        try await edit(word, "node.data = '';")
    }
}

@MainActor
@Suite(.serialized)
struct HTMLEditingMisnestedTests {
    let doctype = "<!DOCTYPE html>\n"

    func typed(_ source: String, after word: String) async throws -> String? {
        let page = MisnestedTestPage()
        defer { page.tearDown() }
        try await page.load(source)
        return try await page.type(after: word)
    }

    // html-pages#2.10 Examples

    @Test func typingAfterTheOverlap() async throws {
        let source = doctype + "<b><p>x</b>y</p>\n"
        #expect(try await typed(source, after: "y") == doctype + "<b><p>x</b>y!</p>\n")
        #expect(try await typed(source, after: "x") == doctype + "<b><p>x!</b>y</p>\n")
    }

    @Test func deletingAfterTheOverlap() async throws {
        let page = MisnestedTestPage()
        defer { page.tearDown() }
        try await page.load(doctype + "<b><p>x</b>y</p>\n")
        #expect(try await page.delete("y") == doctype + "<b><p>x</b></p>\n")
    }

    @Test func overlappingInlineElements() async throws {
        #expect(try await typed("<p><b>a<i>b</b>c</i></p>", after: "c") == "<p><b>a<i>b</b>c!</i></p>")
    }

    @Test func editingAWellFormedPartOfTheSamePage() async throws {
        #expect(try await typed("<b><p>x</b>y</p>\n<p>z</p>", after: "z") == "<b><p>x</b>y</p>\n<p>z!</p>")
    }

    // White space WebKit drops next to the typed text stays in the source.

    @Test func whiteSpaceAfterTheEditStays() async throws {
        #expect(try await typed("<i><b>one</i>two</b>\n<p>three</p>", after: "two") == "<i><b>one</i>two!</b>\n<p>three</p>")
    }

    @Test func formattingAWordInTheOverlap() async throws {
        let page = MisnestedTestPage()
        defer { page.tearDown() }
        try await page.load(doctype + "<b><p>x</b>y</p>\n")
        let result = try await page.edit("y", """
            const range = document.createRange(); range.setStart(node, 0); range.setEnd(node, 1);
            getSelection().removeAllRanges(); getSelection().addRange(range);
            window.editorCommand('italic', '');
            """)
        #expect(result == doctype + "<b><p>x</b><i>y</i></p>\n")
    }

    @Test func addingABlockAfterTheOverlap() async throws {
        let page = MisnestedTestPage()
        defer { page.tearDown() }
        try await page.load("<b><p>x</b>y</p>\n<p>z</p>")
        let result = try await page.edit("z", "node.parentNode.after(document.createElement('hr'));")
        #expect(result == "<b><p>x</b>y</p>\n<p>z</p>\n<hr>")
    }

    @Test func changingAnAttributeBesideTheOverlap() async throws {
        let page = MisnestedTestPage()
        defer { page.tearDown() }
        try await page.load("<b><p>x</b>y</p>\n<p class='a'>z</p>")
        let result = try await page.edit("z", "node.parentNode.setAttribute('id', 'q');")
        #expect(result == "<b><p>x</b>y</p>\n<p class=\"a\" id=\"q\">z</p>")
    }

    // Pages like the evidence's generated ones: every edit changes only the edited word.

    @Test func generatedPages() async throws {
        var state: UInt64 = 2_010
        func next(_ range: ClosedRange<Int>) -> Int {
            state = state &* 6_364_136_223_846_793_005 &+ 1_442_695_040_888_963_407
            return range.lowerBound + Int((state >> 33) % UInt64(range.count))
        }
        let page = MisnestedTestPage()
        defer { page.tearDown() }
        var counter = 0
        var failures: [String] = []
        for _ in 0..<160 {
            var words: [String] = []
            var parts: [String] = []
            for _ in 0..<next(1...4) {
                let w = (0..<3).map { _ in counter += 1; return "k\(counter)z" }
                switch next(0...7) {
                case 0: parts.append("<b><p>\(w[0])</b>\(w[1])</p>"); words += [w[0], w[1]]
                case 1: parts.append("<p><b>\(w[0])<i>\(w[1])</b>\(w[2])</i></p>"); words += w
                case 2: parts.append("<b>\(w[0])<p>\(w[1])</b>\(w[2])</p>"); words += w
                case 3: parts.append("<i><b>\(w[0])</i>\(w[1])</b>"); words += [w[0], w[1]]
                case 4: parts.append("<p>\(w[0])<b>\(w[1])</p>\(w[2])</b>"); words += w
                case 5: parts.append("<div><b>\(w[0])</div>\(w[1])</b>"); words += [w[0], w[1]]
                case 6: parts.append("<p>\(w[0])</p>"); words += [w[0]]
                default: parts.append("<ul>\n  <li><i>\(w[0])<b>\(w[1])</i>\(w[2])</b></li>\n</ul>"); words += w
                }
            }
            let source = (next(0...1) == 0 ? doctype : "") + parts.joined(separator: next(0...1) == 0 ? "\n" : "\n\n")
                + (next(0...1) == 0 ? "\n" : "")
            let word = words[next(0...(words.count - 1))]
            let deleting = next(0...9) < 3
            try await page.load(source)
            let result = deleting ? try await page.delete(word) : try await page.type(after: word)
            let expected = source.replacingOccurrences(of: word, with: deleting ? "" : word + "!")
            if result != expected {
                failures.append("\(deleting ? "deleting" : "typing after") \(word) in \(source.debugDescription): got \(result.debugDescription)")
            }
        }
        #expect(failures.isEmpty, "\(failures.count) failed:\n\(failures.prefix(5).joined(separator: "\n"))")
    }
}
