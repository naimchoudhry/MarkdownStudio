import Foundation
import Testing
import WebKit
import RenderedPaneContract
import RenderedPane

// web-content-safety#3.4 and rendered-editing#6.4: a plain click on a link in the editable Markdown pane.

@MainActor
struct B1RawLinkClickTests {
    // clear-clause: web-content-safety#3.4, rendered-editing#6.4
    @Test("web-content-safety#3.4: a plain click on a link inside a raw HTML block leaves the pane on its page and changes nothing", .timeLimit(.minutes(1)))
    func plainClickOnRawBlockLink() async throws {
        let server = B1FakeFileServer()
        server.allowed = ["/Users/me/Docs"]
        let host = B1Host(content: .markdown, documentPath: "/Users/me/Docs/note.md", server: server)
        await host.show("<div><a id=\"web\" href=\"https://example.com/x\">web</a> <a id=\"rel\" href=\"other.md\">rel</a> <a id=\"js\" href=\"javascript:window.__b1ran=1\">js</a></div>\n\ntext\n")
        let before = host.webView.url
        let beforeEditor = try await host.string("return document.getElementById('editor').innerHTML")
        for id in ["web", "rel", "js"] {
            _ = try await host.call("""
            const a = document.getElementById(id);
            if (!a) throw new Error('no link ' + id);
            a.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, view: window }));
            """, ["id": id])
        }
        // give a wrongly allowed navigation time to start and commit
        _ = await b1WaitUntil(seconds: 1.0) { host.webView.url != before || host.webView.isLoading }
        #expect(host.webView.url == before, "clause 3.4/6.4: a plain click must not navigate the pane: was \(String(describing: before)), now \(String(describing: host.webView.url))")
        #expect(!host.webView.isLoading, "clause 3.4/6.4: a plain click must not start a load")
        let ran = try await host.string("return String(window.__b1ran)")
        #expect(ran == "undefined", "clause 3.4: the javascript: link ran in the app's page")
        let afterEditor = try await host.string("return document.getElementById('editor') ? document.getElementById('editor').innerHTML : 'GONE'")
        #expect(afterEditor == beforeEditor, "clause 6.4: the page must stay as it was after the clicks.\nbefore: \(beforeEditor)\nafter: \(afterEditor)")
        #expect(host.changes.isEmpty, "clause 6.4: a click is not an edit, but the pane wrote \(host.changes)")
    }

    // clear-clause: web-content-safety#3.4, rendered-editing#6.4
    @Test("rendered-editing#6.4: a plain click on a link in an editable pane opens nothing with the system", .disabled("CONTRACT GAP: the host has no injectable opener (NSWorkspace.open) and no record of what it opened, so \"opened\" can't be observed through makeEditorHost; the navigation decision for a followed link is covered by navigationDecision tests"))
    func plainClickOpensNothing() {}
}
