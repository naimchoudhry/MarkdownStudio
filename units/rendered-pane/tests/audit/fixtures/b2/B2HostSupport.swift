import AppKit
import Foundation
import Testing
import WebKit
import FindReplaceContract
import LinkedScrollingContract
import LocalFilesContract
import MarkdownEditingContract
import RenderedPaneContract
import MarkdownEditing
import MarkdownFormat
import SyntaxColouring
import HTMLEditing
import RenderedPane

// Shared harness of audit group b2 for the rendered pane: one editor host in a window, its page driven by script.

func b2Seed() -> UInt64 {
    if let s = ProcessInfo.processInfo.environment["CLEAR_SEED"], let v = UInt64(s) { return v }
    return UInt64.random(in: 0...UInt64.max)
}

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

func b2Sleep(_ ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }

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

/// A find bar stand-in that records what the pane tells it.
@MainActor
final class B2FakeFind: FindCoordinating {
    var registered: [FindTarget] = []
    var active: [FindTarget] = []
    func engine(_ engine: FindEngine, didUpdate result: FindResult) {}
    func paneDidBecomeActive(_ pane: FindTarget) { active.append(pane) }
    func register(_ engine: FindEngine, for pane: FindTarget) { registered.append(pane) }
}

/// A linked-scrolling stand-in that records what the pane tells it.
@MainActor
final class B2FakeScroll: ScrollCoordinating {
    var isLinked = false
    var registered: [ScrollPane] = []
    var reloads = 0
    func register(_ pane: LineScrollable, as role: ScrollPane) { registered.append(role) }
    func pane(_ pane: ScrollPane, didScrollTo line: Double) {}
    func hold(leader pane: ScrollPane, for duration: Duration) {}
    func renderedPaneDidReload() { reloads += 1 }
}

enum B2Resources {
    @MainActor static var value: RenderedPageResources {
        RenderedPageResources(
            markdownPageHTML: MarkdownEditingUnit.editorPageHTML(converterScript: MarkdownFormatUnit.converterScriptSource,
                                                                 tokenizerScript: SyntaxColouringUnit.tokenizerScriptSource),
            htmlEditingScript: HTMLEditingUnit.editingScriptSource)
    }
}

/// A link opener that records what it is handed and opens nothing.
@MainActor
final class B2RecordingOpener: RenderedLinkOpening {
    var opened: [RenderedLinkDestination] = []
    func open(_ destination: RenderedLinkDestination) { opened.append(destination) }
}

@MainActor
final class B2Host {
    let host: any RenderedEditorHosting
    let window: NSWindow
    let controller: (any EditorControlling)?
    let opener = B2RecordingOpener()
    let find: B2FakeFind?
    let scroll: B2FakeScroll?
    var written: [String] = []

    init(text: String?, content: RenderedContent = .markdown, editable: Bool = true, zoom: Double = 1,
         withController: Bool = false, withFind: Bool = false, withScroll: Bool = false, show: Bool = true,
         controller custom: (any EditorControlling)? = nil) {
        _ = NSApplication.shared
        controller = custom ?? (withController ? RenderedPaneUnit.makeEditorController() : nil)
        find = withFind ? B2FakeFind() : nil
        scroll = withScroll ? B2FakeScroll() : nil
        var sink: ((String) -> Void)?
        let config = RenderedEditorConfiguration(content: content, isEditable: editable, zoom: zoom, documentURL: nil,
                                                 resources: B2Resources.value, localFiles: nil, controller: controller,
                                                 find: find, scroll: scroll, opener: opener)
        host = RenderedPaneUnit.makeEditorHost(configuration: config, onTextChange: { text in sink?(text) })
        window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 1000, height: 700), styleMask: [.titled], backing: .buffered, defer: false)
        host.webView.frame = CGRect(x: 0, y: 0, width: 1000, height: 700)
        window.contentView = host.webView
        window.makeKeyAndOrderFront(nil)
        sink = { [weak self] t in self?.written.append(t) }
        if show, let text { host.show(text) }
    }

    static func ready(text: String, content: RenderedContent = .markdown, editable: Bool = true, zoom: Double = 1,
                      withController: Bool = false, withFind: Bool = false, withScroll: Bool = false,
                      controller custom: (any EditorControlling)? = nil) async -> B2Host {
        let h = B2Host(text: text, content: content, editable: editable, zoom: zoom, withController: withController,
                       withFind: withFind, withScroll: withScroll, controller: custom)
        await h.host.waitUntilShown()
        return h
    }

    @discardableResult
    func js(_ body: String, _ args: [String: Any] = [:]) async throws -> Any? {
        try await host.webView.callAsyncJavaScript(body, arguments: args, in: nil, contentWorld: host.contentWorld)
    }
    func string(_ body: String, _ args: [String: Any] = [:]) async throws -> String { (try await js(body, args) as? String) ?? "" }
    func double(_ body: String, _ args: [String: Any] = [:]) async throws -> Double { (try await js(body, args) as? NSNumber)?.doubleValue ?? .nan }
    func bool(_ body: String, _ args: [String: Any] = [:]) async throws -> Bool { (try await js(body, args) as? Bool) ?? false }

    func editorHTML() async throws -> String { try await string("return document.getElementById('editor').innerHTML;") }

    /// Puts the insertion point after `needle`'s first occurrence (or selects it) and gives the editor focus.
    func caret(after needle: String) async throws {
        try await js("""
            const ed = document.getElementById('editor'); ed.focus();
            const w = document.createTreeWalker(ed, NodeFilter.SHOW_TEXT); let n;
            while ((n = w.nextNode())) { const i = n.data.indexOf(needle); if (i >= 0) { getSelection().collapse(n, i + needle.length); return; } }
            throw new Error('B2: not found ' + needle);
            """, ["needle": needle])
    }
    func select(_ needle: String) async throws {
        try await js("""
            const ed = document.getElementById('editor'); ed.focus();
            const w = document.createTreeWalker(ed, NodeFilter.SHOW_TEXT); let n;
            while ((n = w.nextNode())) { const i = n.data.indexOf(needle); if (i >= 0) { getSelection().setBaseAndExtent(n, i, n, i + needle.length); return; } }
            throw new Error('B2: not found ' + needle);
            """, ["needle": needle])
    }
    func type(_ s: String) async throws { try await js("document.execCommand('insertText', false, s);", ["s": s]) }

    func focusPane() { window.makeFirstResponder(host.webView) }
}
