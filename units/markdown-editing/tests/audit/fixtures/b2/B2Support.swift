import AppKit
import Foundation
import Testing
import WebKit
import MarkdownEditingContract
import MarkdownEditing
import MarkdownFormat
import SyntaxColouring

// Shared harness of audit group b2: loads the editor page in a WKWebView and drives it by script.

/// SplitMix64: a small deterministic generator. The seed comes from CLEAR_SEED, else it is random.
struct B2SplitMix64: RandomNumberGenerator {
    private var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

func b2Seed() -> UInt64 {
    if let s = ProcessInfo.processInfo.environment["CLEAR_SEED"], let v = UInt64(s) { return v }
    return UInt64.random(in: 0...UInt64.max)
}

/// A selection or insertion point, described by the rendered text around it.
enum B2Sel {
    /// `"Tit|le"`: the insertion point at the `|`, in the first text node containing "Title" (or the nth match).
    case caret(String, nth: Int = 0)
    /// `"word"`: selects that text (first match, or the nth).
    case select(String, nth: Int = 0)
    /// `"|one"` to `"two|"`: from the first marker to the second.
    case span(String, String)
    /// Everything in the editor.
    case all
    /// The start of the first block (an empty document).
    case start

    var json: String {
        func caretSpec(_ s: String, _ nth: Int) -> [String: Any] {
            let parts = s.components(separatedBy: "|")
            precondition(parts.count == 2, "B2Sel: exactly one | marker needed in \(s)")
            return ["needle": parts[0] + parts[1], "offset": (parts[0] as NSString).length, "nth": nth]
        }
        let obj: [String: Any]
        switch self {
        case .caret(let s, let nth):
            let c = caretSpec(s, nth)
            obj = ["a": c, "b": c]
        case .select(let s, let nth):
            obj = ["a": ["needle": s, "offset": 0, "nth": nth], "b": ["needle": s, "offset": (s as NSString).length, "nth": nth]]
        case .span(let a, let b):
            obj = ["a": caretSpec(a, 0), "b": caretSpec(b, 0)]
        case .all: obj = ["all": true]
        case .start: obj = ["start": true]
        }
        return String(data: try! JSONSerialization.data(withJSONObject: obj), encoding: .utf8)!
    }
}

@MainActor
final class B2MessageSink: NSObject, WKScriptMessageHandler {
    var markdown: [String] = []
    var states: [String] = []
    var links: [String] = []
    var finds: [String] = []
    var scrolls: [Double] = []

    func userContentController(_ controller: WKUserContentController, didReceive message: WKScriptMessage) {
        switch message.name {
        case MarkdownEditorMessage.markdown.rawValue: markdown.append(message.body as? String ?? "")
        case MarkdownEditorMessage.state.rawValue: states.append(message.body as? String ?? "")
        case MarkdownEditorMessage.openLink.rawValue: links.append(message.body as? String ?? "")
        case MarkdownEditorMessage.find.rawValue: finds.append(message.body as? String ?? "")
        case MarkdownEditorMessage.scroll.rawValue: scrolls.append((message.body as? NSNumber)?.doubleValue ?? 0)
        default: break
        }
    }

    var decodedStates: [MarkdownEditorState] {
        states.compactMap { try? JSONDecoder().decode(MarkdownEditorState.self, from: Data($0.utf8)) }
    }
}

@MainActor
final class B2NavigationWaiter: NSObject, WKNavigationDelegate {
    var continuation: CheckedContinuation<Void, Error>?
    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        continuation?.resume(); continuation = nil
    }
    func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
        continuation?.resume(throwing: error); continuation = nil
    }
    func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
        continuation?.resume(throwing: error); continuation = nil
    }
}

struct B2Error: Error, CustomStringConvertible {
    var description: String
    init(_ d: String) { description = d }
}

@MainActor
func b2Wait(timeout: Duration = .seconds(2), poll: Duration = .milliseconds(10), _ condition: () -> Bool) async -> Bool {
    let clock = ContinuousClock()
    let end = clock.now + timeout
    while clock.now < end {
        if condition() { return true }
        try? await Task.sleep(for: poll)
    }
    return condition()
}

func b2Sleep(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }

let b2HelperScript = #"""
const ed = () => document.getElementById('editor');
window.__b2 = {
  texts() { const out = []; const w = document.createTreeWalker(ed(), NodeFilter.SHOW_TEXT); let n; while ((n = w.nextNode())) out.push(n); return out; },
  locate(needle, nth) {
    let c = 0;
    for (const n of this.texts()) {
      let from = 0, i;
      while ((i = n.data.indexOf(needle, from)) >= 0) { if (c === (nth || 0)) return { node: n, index: i }; c++; from = i + 1; }
    }
    throw new Error('B2: text not found: ' + needle);
  },
  select(spec) {
    ed().focus();
    const s = getSelection();
    if (spec.all) { const r = document.createRange(); r.selectNodeContents(ed()); s.removeAllRanges(); s.addRange(r); return; }
    if (spec.start) { s.collapse(ed().firstElementChild, 0); return; }
    const A = this.locate(spec.a.needle, spec.a.nth), B = this.locate(spec.b.needle, spec.b.nth);
    s.setBaseAndExtent(A.node, A.index + spec.a.offset, B.node, B.index + spec.b.offset);
  },
  snap() { const s = getSelection(); return JSON.stringify([s.anchorNode && (s.anchorNode.data || s.anchorNode.nodeName), s.anchorOffset, s.focusNode && (s.focusNode.data || s.focusNode.nodeName), s.focusOffset]); },
  type(text) { return document.execCommand('insertText', false, text); },
  key(k, m) {
    m = m || {};
    const target = document.activeElement && document.activeElement !== document.body ? document.activeElement : ed();
    const ev = new KeyboardEvent('keydown', { key: k, code: k.length === 1 ? 'Key' + k.toUpperCase() : k, metaKey: !!m.meta, shiftKey: !!m.shift, altKey: !!m.alt, ctrlKey: !!m.ctrl, bubbles: true, cancelable: true });
    const notPrevented = target.dispatchEvent(ev);
    if (notPrevented) {
      if (k === 'Enter') document.execCommand('insertParagraph');
      else if (k === 'Backspace') document.execCommand('delete');
      else if (k === 'Delete') document.execCommand(getSelection().isCollapsed ? 'forwardDelete' : 'delete');
    }
    return !notPrevented;
  },
  clip(kind, plain, html) {
    const dt = new DataTransfer();
    if (plain != null) dt.setData('text/plain', plain);
    if (html != null) dt.setData('text/html', html);
    const target = document.activeElement && document.activeElement !== document.body ? document.activeElement : ed();
    const ev = new ClipboardEvent(kind, { clipboardData: dt, bubbles: true, cancelable: true });
    const notPrevented = target.dispatchEvent(ev);
    if (kind === 'paste' && notPrevented) {
      // Stand-in for the browser's own paste when the page leaves it alone.
      if (html != null) document.execCommand('insertHTML', false, html); else if (plain != null) document.execCommand('insertText', false, plain);
    }
    return JSON.stringify({ plain: dt.getData('text/plain'), html: dt.getData('text/html'), prevented: !notPrevented });
  },
  mouse(el, opts) {
    const o = Object.assign({ bubbles: true, cancelable: true, button: 0, view: window }, opts);
    const r = el.getBoundingClientRect();
    if (o.clientX === undefined) { o.clientX = r.left + Math.min(10, r.width / 2); o.clientY = r.top + r.height / 2; }
    el.dispatchEvent(new PointerEvent('pointerdown', o));
    const down = el.dispatchEvent(new MouseEvent('mousedown', o));
    el.dispatchEvent(new PointerEvent('pointerup', o));
    el.dispatchEvent(new MouseEvent('mouseup', o));
    el.dispatchEvent(new MouseEvent('click', o));
    return down;
  },
  label(el) { return el.textContent.replace(/[^A-Za-z0-9 ]/g, '').trim(); },
  heading(text) { return [...ed().children].find(el => /^H[1-6]$/.test(el.tagName) && this.label(el) === text); },
  foldClick(text) {
    const h = this.heading(text);
    if (!h) throw new Error('B2: no heading ' + text);
    const r = h.getBoundingClientRect();
    const x = r.left - 10, y = r.top + r.height / 2;
    const target = document.elementFromPoint(x, y) || h;
    return this.mouse(target, { clientX: x, clientY: y });
  },
  shape() {
    return [...ed().children].map(el => {
      let s = this.label(el);
      if (el.classList.contains('md-collapsed')) s += '[folded]';
      if (el.classList.contains('md-headings-only')) s += '[titles]';
      return el.classList.contains('md-hidden') ? '(' + s + ')' : s;
    }).join(' | ');
  },
  codeText(el) { let out = ''; const walk = n => { for (const c of n.childNodes) { if (c.nodeType === 3) out += c.data; else if (c.nodeName === 'BR') out += '\n'; else walk(c); } }; walk(el); return out; },
  highlights() {
    const out = [];
    for (const [name, h] of CSS.highlights) {
      if (!name.startsWith('syntax-')) continue;
      for (const r of h) out.push({ kind: name.slice(7), text: r.toString() });
    }
    return out;
  },
  coverage(el) {
    // per character of the block's text: the highlight kind drawn, and the kind the tokenizer gives
    const text = this.codeText(el);
    const actual = new Array(text.length).fill('');
    const code = el.querySelector('code') || el;
    for (const [name, h] of CSS.highlights) {
      if (!name.startsWith('syntax-')) continue;
      for (const r of h) {
        if (!code.contains(r.startContainer)) continue;
        const pre = document.createRange(); pre.selectNodeContents(code); pre.setEnd(r.startContainer, r.startOffset);
        const s = pre.toString().length, e = s + r.toString().length;
        for (let i = s; i < e && i < text.length; i++) actual[i] = name.slice(7);
      }
    }
    const lang = el.getAttribute('data-lang') || (code.className.match(/language-(\S+)/) || [])[1] || '';
    const def = Syntax.language(lang);
    const expected = new Array(text.length).fill('');
    if (def) for (const t of Syntax.tokenize(text, def)) for (let i = t.start; i < t.end; i++) expected[i] = t.type;
    for (let i = 0; i < text.length; i++) if (/\s/.test(text[i])) { actual[i] = ''; expected[i] = ''; }
    return JSON.stringify({ text, actual, expected });
  }
};
"""#

/// The editor page in a web view, with its messages recorded.
@MainActor
final class B2EditorPage {
    let webView: WKWebView
    let window: NSWindow
    let sink = B2MessageSink()
    private let nav = B2NavigationWaiter()

    static var pageHTML: String {
        MarkdownEditingUnit.editorPageHTML(converterScript: MarkdownFormatUnit.converterScriptSource,
                                           tokenizerScript: SyntaxColouringUnit.tokenizerScriptSource)
    }

    static func make(editable: Bool = true, dark: Bool = false,
                     size: CGSize = CGSize(width: 1000, height: 700)) async throws -> B2EditorPage {
        _ = NSApplication.shared
        let page = B2EditorPage(size: size, dark: dark)
        try await page.load()
        if !editable { _ = try await page.js("setEditable(false);") }
        return page
    }

    private init(size: CGSize, dark: Bool) {
        let config = WKWebViewConfiguration()
        let sink = self.sink
        for name in MarkdownEditorMessage.allCases { config.userContentController.add(sink, contentWorld: .page, name: name.rawValue) }
        webView = WKWebView(frame: CGRect(origin: .zero, size: size), configuration: config)
        webView.appearance = NSAppearance(named: dark ? .darkAqua : .aqua)
        window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
        window.contentView = webView
        webView.navigationDelegate = nav
    }

    private func load() async throws {
        window.makeKeyAndOrderFront(nil)
        try await withCheckedThrowingContinuation { (c: CheckedContinuation<Void, Error>) in
            nav.continuation = c
            webView.loadHTMLString(Self.pageHTML, baseURL: nil)
        }
        _ = try await js(b2HelperScript)
    }

    // MARK: script

    @discardableResult
    func js(_ body: String, _ args: [String: Any] = [:]) async throws -> Any? {
        try await webView.callAsyncJavaScript(body, arguments: args, in: nil, contentWorld: .page)
    }
    func string(_ body: String, _ args: [String: Any] = [:]) async throws -> String { (try await js(body, args) as? String) ?? "" }
    func bool(_ body: String, _ args: [String: Any] = [:]) async throws -> Bool { (try await js(body, args) as? Bool) ?? false }
    func double(_ body: String, _ args: [String: Any] = [:]) async throws -> Double { (try await js(body, args) as? NSNumber)?.doubleValue ?? .nan }

    // MARK: document

    func setMarkdown(_ md: String) async throws { try await js("setMarkdown(md);", ["md": md]) }
    func setEditable(_ e: Bool) async throws { try await js("setEditable(e);", ["e": e]) }
    func editorHTML() async throws -> String { try await string("return document.getElementById('editor').innerHTML;") }
    func editorText() async throws -> String { try await string("return document.getElementById('editor').innerText;") }
    func fromDOM() async throws -> String { try await string("return Markdown.fromDOM(document.getElementById('editor'));") }
    func shape() async throws -> String { try await string("return __b2.shape();") }
    /// Waits for the next frame, at most 100 ms: in the test environment the windows are never visible, so frames may not come.
    func frame() async throws { try await js("await new Promise(r => { setTimeout(r, 100); requestAnimationFrame(() => r()); });") }

    // MARK: input

    func focus() async throws { window.makeKeyAndOrderFront(nil); try await js("document.getElementById('editor').focus();") }
    func select(_ sel: B2Sel) async throws {
        window.makeKeyAndOrderFront(nil)
        try await js("__b2.select(JSON.parse(spec));", ["spec": sel.json])
    }
    func snapshot() async throws -> String { try await string("return __b2.snap();") }
    func type(_ s: String) async throws { try await js("__b2.type(s);", ["s": s]) }
    func typeSlowly(_ s: String, everyMs ms: Int) async throws {
        for ch in s { try await type(String(ch)); await b2Sleep(ms) }
    }
    struct Mods { var meta = false, shift = false, alt = false, ctrl = false }
    @discardableResult
    func key(_ k: String, _ m: Mods = Mods()) async throws -> Bool {
        try await bool("return __b2.key(k, m);", ["k": k, "m": ["meta": m.meta, "shift": m.shift, "alt": m.alt, "ctrl": m.ctrl]])
    }
    func command(_ name: MarkdownEditorCommand, _ value: String = "") async throws {
        try await js("editorCommand(n, v);", ["n": name.rawValue, "v": value])
    }
    struct Clip: Equatable { var plain: String; var html: String; var prevented: Bool }
    func clip(_ kind: String, plain: String? = nil, html: String? = nil) async throws -> Clip {
        let s = try await string("return __b2.clip(kind, plain, html);", ["kind": kind, "plain": plain as Any? ?? NSNull(), "html": html as Any? ?? NSNull()])
        let o = try JSONSerialization.jsonObject(with: Data(s.utf8)) as! [String: Any]
        return Clip(plain: o["plain"] as? String ?? "", html: o["html"] as? String ?? "", prevented: o["prevented"] as? Bool ?? false)
    }

    // MARK: messages

    /// The Markdown the page wrote after `mark` (a count of earlier writes): the last write within the wait, or,
    /// when it wrote nothing, the Markdown of the page as it stands.
    func result(after mark: Int, wait ms: Int = 500) async throws -> String {
        _ = await b2Wait(timeout: .milliseconds(ms)) { sink.markdown.count > mark }
        if sink.markdown.count > mark { await b2Sleep(40); return sink.markdown.last! }
        return try await fromDOM()
    }
    func nextWrite(after mark: Int, wait ms: Int = 600) async -> String? {
        _ = await b2Wait(timeout: .milliseconds(ms)) { sink.markdown.count > mark }
        return sink.markdown.count > mark ? sink.markdown.last : nil
    }
    func lastState(waiting ms: Int = 500, where predicate: (MarkdownEditorState) -> Bool = { _ in true }) async -> MarkdownEditorState? {
        _ = await b2Wait(timeout: .milliseconds(ms)) { sink.decodedStates.last.map(predicate) ?? false }
        return sink.decodedStates.last
    }
}

/// Sets up `md`, selects `sel`, runs a command and checks the Markdown the page ends with.
@MainActor
func b2Expect(clause: String, md: String, sel: B2Sel, _ command: MarkdownEditorCommand, _ value: String = "",
              gives expected: String, editable: Bool = true, sourceLocation: SourceLocation = #_sourceLocation) async throws {
    let page = try await B2EditorPage.make(editable: editable)
    try await page.setMarkdown(md)
    try await page.select(sel)
    let mark = page.sink.markdown.count
    try await page.command(command, value)
    let got = try await page.result(after: mark)
    #expect(got == expected, "clause \(clause): \(command.rawValue) \(value) on \(md.debugDescription): expected \(expected.debugDescription), got \(got.debugDescription)", sourceLocation: sourceLocation)
}
