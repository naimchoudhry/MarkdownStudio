// An HTML page with the editing script installed in its own content world, as HTMLEditingScript describes.
import Foundation
import Testing
import WebKit
import FindReplaceContract
import HTMLEditing
import HTMLEditingContract
import LinkedScrollingContract

@MainActor
protocol DFindPageHarness: AnyObject {
    var page: DWebPage { get }
    func show(_ paragraphs: [String]) async
    func documentText() async -> String
    /// Shows a document given as Markdown or as an HTML source, whichever the page takes.
    func showRich(markdown: String, html: String) async
    var isMarkdown: Bool { get }
    static func make() async -> Self
}

@MainActor
final class DHTMLPage: DFindPageHarness {
    let page: DWebPage
    var isMarkdown: Bool { false }
    private var adopted = false

    init(page: DWebPage) { self.page = page }

    static func make() async -> DHTMLPage {
        let world = WKContentWorld.world(name: HTMLEditingScript.contentWorldName)
        let page = DWebPage(world: world, handlers: HTMLEditorMessage.allCases.map(\.rawValue),
                            userScripts: [HTMLEditingUnit.editingScriptSource])
        return DHTMLPage(page: page)
    }

    static func source(_ paragraphs: [String]) -> String {
        "<!DOCTYPE html><html><head><title>t</title></head><body>" + paragraphs.map { "<p>\(dEscapeHTML($0))</p>" }.joined(separator: "\n") + "</body></html>"
    }

    func show(_ paragraphs: [String]) async {
        let source = DHTMLPage.source(paragraphs)
        if adopted { await updateSource(source) } else { await showSource(source) }
    }

    /// Loads `source` (the first time) or shows it in place, editable.
    func showSource(_ source: String, editable: Bool = true) async {
        await page.load(source)
        await page.call("adoptSource(s, e); return null", ["s": source, "e": editable])
        adopted = true
    }

    /// Shows new source in the page that is already adopted.
    func updateSource(_ source: String) async {
        await page.call("setSource(s); return null", ["s": source])
    }

    func showRich(markdown: String, html: String) async {
        if adopted { await updateSource(html) } else { await showSource(html) }
    }

    func documentText() async -> String {
        await page.string("return document.body.textContent") ?? ""
    }
}
