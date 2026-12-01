import Foundation
import Testing
import RenderedPaneContract
import RenderedPane

// syntax-colouring, Requirement 4.5: HTML pages keep their own styles; read-only Markdown views are coloured.

@Suite("syntax-colouring: rendered pane hosts")
@MainActor
struct B2ColouringHostTests {
    // clear-clause: syntax-colouring#4.5
    @Test("syntax-colouring#4.5: a <pre><code class=\"language-swift\"> in an HTML page is not coloured and not restyled")
    func htmlNotColoured() async throws {
        let html = "<html><head><style>pre { color: rgb(1, 2, 3); }</style></head><body><pre><code class=\"language-swift\">let x = 1</code></pre></body></html>"
        let h = await B2Host.ready(text: html, content: .html(runsScripts: false))
        await b2Sleep(200)
        let s = try await h.host.webView.callAsyncJavaScript("""
            const names = []; for (const [n] of CSS.highlights) names.push(n);
            const pre = document.querySelector('pre');
            return JSON.stringify({ names, color: getComputedStyle(pre).color, inner: pre.innerHTML });
            """, arguments: [:], in: nil, contentWorld: .page) as? String ?? ""
        #expect(!s.contains("syntax-"), "clause 4.5: an HTML page must have no code colours, got \(s)")
        #expect(s.contains("rgb(1, 2, 3)"), "clause 4.5: the page's own style must stay, got \(s)")
        #expect(s.contains("<code class=\\\"language-swift\\\">let x = 1</code>"), "clause 4.5: the code markup must stay as the page wrote it, got \(s)")
    }

    // clear-clause: syntax-colouring#4.5
    @Test("syntax-colouring#4.5: a read-only Markdown view (Help, Version History) colours its swift blocks")
    func readOnlyViewColoured() async throws {
        let h = await B2Host.ready(text: "# Guide\n\n```swift\nlet x = 1\n```\n", editable: false)
        let s = try await h.string("""
            await new Promise(r => { setTimeout(r, 100); requestAnimationFrame(() => r()); });
            const out = []; for (const [n, hl] of CSS.highlights) if (n.startsWith('syntax-')) for (const r of hl) out.push(n.slice(7) + ':' + r.toString());
            return JSON.stringify(out);
            """)
        #expect(s.contains("keyword:let") && s.contains("number:1"), "clause 4.5: expected the read-only view coloured, got \(s)")
    }

    // clear-clause: syntax-colouring#4.5
    @Test("syntax-colouring#4.5: Help's guide examples are coloured", .disabled("BACKLOG: needs a UI scenario test; Help's guide text belongs to the help unit"))
    func helpGuide() async throws {}

    // clear-clause: syntax-colouring#4.4
    @Test("syntax-colouring#4.4: a document shown through the pane host is coloured, and again after the text changes from outside")
    func hostColoursAfterShow() async throws {
        let h = await B2Host.ready(text: "```swift\nlet x = 1\n```\n")
        var s = try await h.string("""
            await new Promise(r => { setTimeout(r, 100); requestAnimationFrame(() => r()); });
            return JSON.stringify([...CSS.highlights].filter(([n]) => n.startsWith('syntax-')).flatMap(([n, hl]) => [...hl].map(r => n.slice(7) + ':' + r.toString())));
            """)
        #expect(s.contains("keyword:let"), "clause 4.4: expected let coloured, got \(s)")
        h.host.show("```swift\nvar y = 2\n```\n")
        await h.host.waitUntilShown()
        s = try await h.string("""
            await new Promise(r => { setTimeout(r, 100); requestAnimationFrame(() => r()); });
            return JSON.stringify([...CSS.highlights].filter(([n]) => n.startsWith('syntax-')).flatMap(([n, hl]) => [...hl].map(r => n.slice(7) + ':' + r.toString())));
            """)
        #expect(s.contains("keyword:var") && !s.contains("keyword:let"), "clause 4.4: expected var coloured and the old colours gone, got \(s)")
    }
}
