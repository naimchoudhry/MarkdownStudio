// One rendered editor (the host from RenderedPaneUnit.makeEditorHost) in a window, with fake find and scroll coordinators.
import AppKit
import Foundation
import Testing
import WebKit
import FindReplaceContract
import HTMLEditing
import LinkedScrollingContract
import MarkdownEditing
import MarkdownFormat
import RenderedPane
import RenderedPaneContract
import SyntaxColouring

@MainActor
final class DRenderedRig {
    let host: any RenderedEditorHosting
    let window: NSWindow
    let find = DFakeFindCoordinator()
    let scroll = DFakeScrollCoordinator()
    let edits = DTextLog()
    let isMarkdown: Bool

    static var resources: RenderedPageResources {
        RenderedPageResources(
            markdownPageHTML: MarkdownEditingUnit.editorPageHTML(converterScript: MarkdownFormatUnit.converterScriptSource,
                                                                  tokenizerScript: SyntaxColouringUnit.tokenizerScriptSource),
            htmlEditingScript: HTMLEditingUnit.editingScriptSource)
    }

    init(content: RenderedContent, text: String, editable: Bool = true, size: CGSize = CGSize(width: 800, height: 600)) async {
        _ = NSApplication.shared
        isMarkdown = content == .markdown
        let configuration = RenderedEditorConfiguration(content: content, isEditable: editable, zoom: 1, documentURL: nil,
                                                        resources: DRenderedRig.resources, localFiles: nil, controller: nil,
                                                        find: find, scroll: scroll, opener: B3RecordingOpener())
        let log = edits
        host = RenderedPaneUnit.makeEditorHost(configuration: configuration, onTextChange: { log.texts.append($0) })
        window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled], backing: .buffered, defer: false)
        host.webView.frame = CGRect(origin: .zero, size: size)
        window.contentView = host.webView
        window.orderBack(nil)
        host.show(text)
        await host.waitUntilShown()
    }

    func close() { window.orderOut(nil) }

    var engine: (any FindEngine)? { find.engines[.rendered] }
    var pane: (any LineScrollable)? { scroll.registered[.rendered] }

    @discardableResult
    func js(_ body: String, _ arguments: [String: Any] = [:]) async -> Any? {
        do { return try await host.webView.callAsyncJavaScript(body, arguments: arguments, in: nil, contentWorld: host.contentWorld) }
        catch { Issue.record("script failed: \(error) in `\(body)`"); return nil }
    }
    func number(_ body: String, _ arguments: [String: Any] = [:]) async -> Double? { (await js(body, arguments) as? NSNumber)?.doubleValue }
    func string(_ body: String, _ arguments: [String: Any] = [:]) async -> String? { await js(body, arguments) as? String }

    /// Text of the page's document: the editor for Markdown, the body for HTML.
    func documentText() async -> String {
        await string(isMarkdown ? "return document.getElementById('editor').textContent" : "return document.body.textContent") ?? ""
    }

    /// A caret inside the first paragraph at `offset`.
    func caret(_ offset: Int) async {
        await js("""
            const t = document.querySelector('p').firstChild; const r = document.createRange();
            r.setStart(t, o); r.collapse(true); const s = getSelection(); s.removeAllRanges(); s.addRange(r); return null
            """, ["o": offset])
    }

    func wait(ms: Int) async { try? await Task.sleep(for: .milliseconds(ms)) }

    /// Gives the web view (and the page's editor) keyboard focus.
    func focusPage() async {
        window.makeKeyAndOrderFront(nil)
        window.makeFirstResponder(host.webView)
        if isMarkdown { await js("document.getElementById('editor').focus(); return null") }
        await wait(ms: 100)
    }
}

func dHTMLSource(_ paragraphs: [String]) -> String {
    "<!DOCTYPE html><html><body>" + paragraphs.map { "<p>\(dEscapeHTML($0))</p>" }.joined(separator: "\n") + "</body></html>"
}

func dEscapeHTML(_ s: String) -> String {
    s.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
}
