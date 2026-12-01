// The Markdown editor page in a web view, driven through MarkdownEditingUnit and its script API.
import Foundation
import Testing
import WebKit
import FindReplaceContract
import LinkedScrollingContract
import MarkdownEditing
import MarkdownEditingContract
import MarkdownFormat
import SyntaxColouring

@MainActor
protocol DFindPageHarness: AnyObject {
    var page: DWebPage { get }
    /// The page shows one paragraph per entry.
    func show(_ paragraphs: [String]) async
    /// The text of the document as the page shows it.
    func documentText() async -> String
    /// Shows a document given as Markdown or as an HTML source, whichever the page takes.
    func showRich(markdown: String, html: String) async
    var isMarkdown: Bool { get }
    static func make() async -> Self
}

@MainActor
final class DMarkdownPage: DFindPageHarness {
    let page: DWebPage
    var isMarkdown: Bool { true }

    init(page: DWebPage) { self.page = page }

    static func make() async -> DMarkdownPage { await make(size: CGSize(width: 800, height: 600)) }

    static func make(size: CGSize) async -> DMarkdownPage {
        let html = MarkdownEditingUnit.editorPageHTML(converterScript: MarkdownFormatUnit.converterScriptSource,
                                                      tokenizerScript: SyntaxColouringUnit.tokenizerScriptSource)
        let page = DWebPage(world: .page, handlers: MarkdownEditorMessage.allCases.map(\.rawValue), size: size)
        await page.load(html)
        await page.call("setEditable(true); return null")
        return DMarkdownPage(page: page)
    }

    func show(_ paragraphs: [String]) async { await showMarkdown(paragraphs.joined(separator: "\n\n")) }

    func showMarkdown(_ markdown: String) async {
        await page.call("setMarkdown(m); return null", ["m": markdown])
    }

    func showRich(markdown: String, html: String) async { await showMarkdown(markdown) }

    func documentText() async -> String {
        await page.string("return document.getElementById('editor').textContent") ?? ""
    }
}
