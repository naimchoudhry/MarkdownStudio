import Foundation
import WebKit
import MarkdownEditingContract
import MarkdownEditing
import MarkdownFormat
import SyntaxColouring

/// The Markdown editor page (`MarkdownEditingUnit.editorPageHTML`) loaded in an offscreen web view, with every
/// message handler registered and a `localfile:` scheme handler the evidence controls.
final class B1EditorPage {
    let webView: WKWebView
    let log = B1MessageLog()
    let scheme = B1LocalFileScheme()
    private let waiter = B1LoadWaiter()

    init() async throws {
        let configuration = WKWebViewConfiguration()
        configuration.setURLSchemeHandler(scheme, forURLScheme: "localfile")
        for message in MarkdownEditorMessage.allCases {
            configuration.userContentController.add(log, name: message.rawValue)
        }
        webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 800, height: 600), configuration: configuration)
        let html = MarkdownEditingUnit.editorPageHTML(converterScript: MarkdownFormatUnit.converterScriptSource,
                                                      tokenizerScript: SyntaxColouringUnit.tokenizerScriptSource)
        try await waiter.load(html: html, in: webView, baseURL: URL(fileURLWithPath: "/Applications/Markdown Studio.app/Contents/Resources/editor.html"))
    }

    func setMarkdown(_ markdown: String) async throws {
        try await webView.b1Call("\(MarkdownEditorScriptAPI.setMarkdown)(m)", ["m": markdown])
    }

    func setBaseURL(_ url: String) async throws {
        try await webView.b1Call("\(MarkdownEditorScriptAPI.setBaseURL)(u)", ["u": url])
    }

    func reloadImages() async throws {
        try await webView.b1Call("\(MarkdownEditorScriptAPI.reloadImages)()")
    }

    func string(_ body: String, _ arguments: [String: Any] = [:]) async throws -> String {
        (try await webView.b1Call(body, arguments)) as? String ?? ""
    }

    /// Whether every `img` in the editor has loaded.
    func allImagesLoaded() async -> Bool {
        let value = try? await webView.b1Call("const imgs = Array.from(document.querySelectorAll('#\(MarkdownEditorPage.editorElementID) img')); return imgs.length > 0 && imgs.every(i => i.complete && i.naturalWidth > 0)")
        return value as? Bool ?? false
    }
}
