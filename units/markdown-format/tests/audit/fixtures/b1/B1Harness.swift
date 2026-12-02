import Foundation
import Testing
import WebKit
import MarkdownFormatContract
import MarkdownFormat

struct B1ScriptError: Error, CustomStringConvertible {
    let message: String
    var description: String { message }
}

/// Waits for a web view's page load.
final class B1LoadDelegate: NSObject, WKNavigationDelegate {
    private var continuation: CheckedContinuation<Void, Error>?

    func load(html: String, in webView: WKWebView, baseURL: URL? = nil) async throws {
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
            continuation = c
            webView.navigationDelegate = self
            webView.loadHTMLString(html, baseURL: baseURL)
        }
    }

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        continuation?.resume()
        continuation = nil
    }

    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: any Error) {
        continuation?.resume(throwing: error)
        continuation = nil
    }

    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: any Error) {
        continuation?.resume(throwing: error)
        continuation = nil
    }
}

/// The harness page (`MarkdownFormatUnit.harnessPageHTML`) in an offscreen web view, driven through the
/// `MarkdownHarnessScriptAPI` functions.
final class B1Harness {
    private static var task: Task<B1Harness, Error>?

    static func shared() async throws -> B1Harness {
        if let task { return try await task.value }
        let task = Task { @MainActor () throws -> B1Harness in
            let harness = B1Harness()
            try await harness.loader.load(html: MarkdownFormatUnit.harnessPageHTML, in: harness.webView)
            _ = try await harness.eval(B1Harness.helperScript)
            return harness
        }
        self.task = task
        return try await task.value
    }

    /// A harness of its own, for inputs that may hang the page (the shared one would stay stuck).
    static func makeFresh() async throws -> B1Harness {
        let harness = B1Harness()
        try await harness.loader.load(html: MarkdownFormatUnit.harnessPageHTML, in: harness.webView)
        _ = try await harness.eval(B1Harness.helperScript)
        return harness
    }

    let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 800, height: 600))
    private let loader = B1LoadDelegate()

    /// Helpers defined in the harness page by the evidence (not by the unit under test).
    static let helperScript = """
    window.b1Parse = function (html) { return new DOMParser().parseFromString('<body>' + html + '</body>', 'text/html'); };
    // A rendering signature: block and attribute tokens plus runs of characters with their inline formatting, with
    // white space collapsed outside <pre>, so two HTML strings that render alike have equal signatures.
    window.b1Signature = function (html) {
      const doc = b1Parse(html);
      const INLINE = { STRONG: 'strong', B: 'strong', EM: 'em', I: 'em', DEL: 'del', S: 'del', CODE: 'code', A: 'a' };
      const items = [];
      function walk(node, fmt, inPre) {
        if (node.nodeType === 3) {
          const text = inPre ? node.nodeValue : node.nodeValue.replace(/\\s+/g, ' ');
          for (const ch of text) items.push({ ch: ch, fmt: Array.from(fmt).sort().join(',') });
          return;
        }
        if (node.nodeType !== 1) return;
        const tag = node.tagName;
        if (INLINE[tag] && !(tag === 'CODE' && inPre)) {
          const next = new Set(fmt);
          next.add(INLINE[tag] + (tag === 'A' ? '[' + node.getAttribute('href').replace(/ /g, '%20') + '|' + (node.getAttribute('title') || '') + ']' : ''));
          node.childNodes.forEach(c => walk(c, next, inPre));
          return;
        }
        const attrs = Array.from(node.attributes).filter(a => a.name !== 'data-line').map(a => a.name + '=' + a.value).sort().join(' ');
        items.push({ tok: '<' + tag + ' ' + attrs + '>' });
        node.childNodes.forEach(c => walk(c, fmt, inPre || tag === 'PRE'));
        items.push({ tok: '</' + tag + '>' });
      }
      doc.body.childNodes.forEach(c => walk(c, new Set(), false));
      // runs, dropping white space next to block tokens
      const out = [];
      for (const it of items) {
        if (it.tok !== undefined) { out.push(it.tok); continue; }
        const last = out[out.length - 1];
        if (typeof last === 'object' && last.fmt === it.fmt) last.text += it.ch;
        else out.push({ fmt: it.fmt, text: it.ch });
      }
      const result = [];
      for (let i = 0; i < out.length; i++) {
        const item = out[i];
        if (typeof item === 'string') { result.push(item); continue; }
        let text = item.text;
        const prev = out[i - 1], next = out[i + 1];
        const inPre = false;
        if (prev === undefined || typeof prev === 'string') text = text.replace(/^ +/, '');
        if (next === undefined || typeof next === 'string') text = text.replace(/ +$/, '');
        if (text !== '') result.push(item.fmt + '|' + text);
      }
      return JSON.stringify(result);
    };
    """

    /// Runs a function body in the harness page's world and returns its result.
    @discardableResult
    func eval(_ body: String, _ arguments: [String: Any] = [:]) async throws -> Any? {
        do {
            return try await webView.callAsyncJavaScript(body, arguments: arguments, contentWorld: .page)
        } catch {
            let ns = error as NSError
            let message = (ns.userInfo["WKJavaScriptExceptionMessage"] as? String) ?? ns.localizedDescription
            throw B1ScriptError(message: message)
        }
    }

    func string(_ body: String, _ arguments: [String: Any] = [:]) async throws -> String {
        let value = try await eval(body, arguments)
        guard let text = value as? String else { throw B1ScriptError(message: "expected a String, got \(String(describing: value))") }
        return text
    }

    func toHTML(_ markdown: String) async throws -> String {
        try await string("return \(MarkdownHarnessScriptAPI.toHTML)(m)", ["m": markdown])
    }

    func fromHTML(_ html: String) async throws -> String {
        try await string("return \(MarkdownHarnessScriptAPI.fromHTML)(h)", ["h": html])
    }

    func roundTrip(_ markdown: String) async throws -> String {
        try await string("return \(MarkdownHarnessScriptAPI.roundTrip)(m)", ["m": markdown])
    }

    func strings(_ function: String, _ inputs: [String]) async throws -> [String] {
        let value = try await eval("return list.map(\(function))", ["list": inputs])
        guard let array = value as? [String] else { throw B1ScriptError(message: "expected [String], got \(String(describing: value))") }
        return array
    }

    func toHTMLs(_ inputs: [String]) async throws -> [String] { try await strings(MarkdownHarnessScriptAPI.toHTML, inputs) }
    func fromHTMLs(_ inputs: [String]) async throws -> [String] { try await strings(MarkdownHarnessScriptAPI.fromHTML, inputs) }
    func roundTrips(_ inputs: [String]) async throws -> [String] { try await strings(MarkdownHarnessScriptAPI.roundTrip, inputs) }

    /// The rendering signature (see `helperScript`) of an HTML string.
    func signature(_ html: String) async throws -> String {
        try await string("return b1Signature(h)", ["h": html])
    }

    // MARK: Expectations

    func html(_ markdown: String, _ expected: String, _ clause: String, sourceLocation: SourceLocation = #_sourceLocation) async {
        do {
            let actual = try await toHTML(markdown)
            #expect(actual == expected, "clause \(clause): toHTML(\(markdown.debugDescription)) expected \(expected.debugDescription), got \(actual.debugDescription)", sourceLocation: sourceLocation)
        } catch {
            Issue.record("clause \(clause): toHTML(\(markdown.debugDescription)) threw \(error)", sourceLocation: sourceLocation)
        }
    }

    /// `toHTML` output must contain each fragment.
    func htmlContains(_ markdown: String, _ fragments: [String], _ clause: String, sourceLocation: SourceLocation = #_sourceLocation) async {
        do {
            let actual = try await toHTML(markdown)
            for fragment in fragments {
                #expect(actual.contains(fragment), "clause \(clause): toHTML(\(markdown.debugDescription)) expected to contain \(fragment.debugDescription), got \(actual.debugDescription)", sourceLocation: sourceLocation)
            }
        } catch {
            Issue.record("clause \(clause): toHTML(\(markdown.debugDescription)) threw \(error)", sourceLocation: sourceLocation)
        }
    }

    func md(_ html: String, _ expected: String, _ clause: String, sourceLocation: SourceLocation = #_sourceLocation) async {
        do {
            let actual = try await fromHTML(html)
            #expect(actual == expected, "clause \(clause): fromHTML(\(html.debugDescription)) expected \(expected.debugDescription), got \(actual.debugDescription)", sourceLocation: sourceLocation)
        } catch {
            Issue.record("clause \(clause): fromHTML(\(html.debugDescription)) threw \(error)", sourceLocation: sourceLocation)
        }
    }

    func rt(_ markdown: String, _ expected: String, _ clause: String, sourceLocation: SourceLocation = #_sourceLocation) async {
        do {
            let actual = try await roundTrip(markdown)
            #expect(actual == expected, "clause \(clause): roundTrip(\(markdown.debugDescription)) expected \(expected.debugDescription), got \(actual.debugDescription)", sourceLocation: sourceLocation)
        } catch {
            Issue.record("clause \(clause): roundTrip(\(markdown.debugDescription)) threw \(error)", sourceLocation: sourceLocation)
        }
    }

    /// The shown (sanitised) HTML, the `data-raw` source and every element under the first raw HTML block that
    /// `toHTML(markdown)` writes, or nil without one.
    struct RawBlock {
        struct Element { var tag: String; var attributes: [[String]] }
        var shown: String
        var source: String
        var elements: [Element]
    }

    func rawBlock(_ markdown: String) async throws -> RawBlock? {
        let json = try await string("""
        const doc = b1Parse(harnessToHTML(m));
        const raw = doc.querySelector('div.md-raw');
        if (!raw) return 'null';
        const elements = Array.from(raw.querySelectorAll('*')).map(e => ({ tag: e.tagName.toLowerCase(), attributes: Array.from(e.attributes).map(a => [a.name, a.value]) }));
        return JSON.stringify({ shown: raw.innerHTML, source: raw.getAttribute('data-raw'), elements: elements });
        """, ["m": markdown])
        if json == "null" { return nil }
        struct Wire: Decodable { struct E: Decodable { var tag: String; var attributes: [[String]] }; var shown: String; var source: String; var elements: [E] }
        let wire = try JSONDecoder().decode(Wire.self, from: Data(json.utf8))
        return RawBlock(shown: wire.shown, source: wire.source, elements: wire.elements.map { .init(tag: $0.tag, attributes: $0.attributes) })
    }
}
