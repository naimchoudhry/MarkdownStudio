import AppKit
import Foundation
import Testing
import RenderedPaneContract
import MarkdownEditingContract
import RenderedPane

// outline-folding: the View ▸ Outline menu model, the controller's outline commands and the state they publish.

private let b2D = "intro\n\n# A\n\ntext a\n\n## A1\n\ntext a1\n\n### A1x\n\nx\n\n# B\n\ntext b\n"

private func b2Items(_ entries: [MenuEntry]) -> [(String, MenuShortcut?, MenuAction)?] {
    entries.map { if case .item(let t, let s, let a) = $0 { return (t, s, a) } else { return nil } }
}

@Suite("outline-folding: menu, controller and state")
@MainActor
struct B2OutlineHostTests {
    // clear-clause: outline-folding#2.2
    @Test("outline-folding#2.2: View ▸ Outline holds the listed items with ⌃⌘0 to ⌃⌘6")
    func outlineMenu() async throws {
        let ctrlCmd: MenuModifiers = [.command, .control]
        let expected: [(String, MenuShortcut?, MenuAction)?] = [
            ("Show Everything", MenuShortcut("0", ctrlCmd), .command(.outline(.showEverything))),
            nil,
            ("Title 1 Only", MenuShortcut("1", ctrlCmd), .command(.outline(.titles1))),
            ("Titles 1–2", MenuShortcut("2", ctrlCmd), .command(.outline(.titles2))),
            ("Titles 1–3", MenuShortcut("3", ctrlCmd), .command(.outline(.titles3))),
            ("Titles 1–4", MenuShortcut("4", ctrlCmd), .command(.outline(.titles4))),
            ("Titles 1–5", MenuShortcut("5", ctrlCmd), .command(.outline(.titles5))),
            ("Titles 1–6", MenuShortcut("6", ctrlCmd), .command(.outline(.titles6))),
            nil,
            ("Collapse All Sections", nil, .command(.collapseAllSections)),
            ("Expand All Sections", nil, .command(.outline(.showEverything))),
        ]
        let got = b2Items(RenderedPaneMenus.outline)
        #expect(got.count == expected.count, "clause 2.2: expected \(expected.count) entries (with 2 dividers), got \(got.count)")
        for (i, (g, e)) in zip(got, expected).enumerated() {
            #expect(g?.0 == e?.0 && g?.1 == e?.1 && g?.2 == e?.2, "clause 2.2: entry \(i): expected \(String(describing: e)), got \(String(describing: g))")
        }
    }

    // clear-clause: outline-folding#2.2
    @Test("outline-folding#2.2: pressing ⌃⌘2 means Titles 1–2, whichever pane has focus", .disabled("BACKLOG: needs a UI scenario test; the menu is built and enabled by app/"))
    func outlineMenuAlwaysEnabled() async throws {
        // Scenario: with the insertion point in the source pane, View ▸ Outline items are enabled and ⌃⌘2 shows Titles 1–2
        // in the front document window's rendered pane.
    }

    // clear-clause: outline-folding#2.3
    @Test("outline-folding#2.3: performing .outline(.titles2) on D shows the Titles 1–2 shape and publishes outline 2")
    func performTitles2() async throws {
        let h = await B2Host.ready(text: b2D, withController: true)
        h.controller!.perform(.outline(.titles2))
        let published = await b2Wait { h.controller!.formattingState.outline == .titles2 }
        #expect(published, "clause 2.3/2.6: expected the state outline .titles2, got \(h.controller!.formattingState.outline)")
        let hidden = try await h.double("return [...document.getElementById('editor').children].filter(e => e.classList.contains('md-hidden')).length;")
        #expect(hidden == 5, "clause 2.3: D at Titles 1–2 hides text a, text a1, A1x, x and text b (5 blocks), got \(hidden)")
    }

    // clear-clause: outline-folding#2.6
    @Test("outline-folding#2.6: the state reports levels 1–6, -1 after Collapse All Sections, 0 after Show Everything")
    func stateMapping() async throws {
        let h = await B2Host.ready(text: b2D, withController: true)
        let levels: [(OutlineChoice, OutlineState)] = [(.titles1, .titles1), (.titles2, .titles2), (.titles3, .titles3), (.titles4, .titles4), (.titles5, .titles5), (.titles6, .titles6)]
        for (choice, state) in levels {
            h.controller!.perform(.outline(choice))
            let ok = await b2Wait { h.controller!.formattingState.outline == state }
            #expect(ok, "clause 2.6: expected \(state) after \(choice), got \(h.controller!.formattingState.outline)")
        }
        h.controller!.perform(.collapseAllSections)
        let collapsed = await b2Wait { h.controller!.formattingState.outline == .foldedByHand }
        #expect(collapsed, "clause 2.6: expected foldedByHand after Collapse All Sections, got \(h.controller!.formattingState.outline)")
        h.controller!.perform(.outline(.showEverything))
        let everything = await b2Wait { h.controller!.formattingState.outline == .everything }
        #expect(everything, "clause 2.6: expected everything after Expand All, got \(h.controller!.formattingState.outline)")
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: an outline command doesn't take keyboard focus or write")
    func outlineDoesNotTakeFocus() async throws {
        let h = await B2Host.ready(text: b2D, withController: true)
        // The source pane stands in as another responder holding the focus.
        let source = NSTextField(frame: CGRect(x: 0, y: 0, width: 100, height: 20))
        h.host.webView.superview?.addSubview(source)
        h.window.makeFirstResponder(source)
        h.controller!.perform(.outline(.titles1))
        h.controller!.perform(.collapseAllSections)
        await b2Sleep(400)
        #expect(h.window.firstResponder === source || (h.window.firstResponder as? NSText)?.delegate === source,
                "clause 2.8: the focus must stay in the source pane, first responder is \(String(describing: h.window.firstResponder))")
        // (The selection is checked in the next tests: moving focus to another responder already clears the page's selection here.)
        #expect(h.written.isEmpty, "clause 2.8: an outline command must not write the Markdown, got \(h.written)")
    }

    /// The rendered pane's selection through `window.getSelection()`: [present, collapsed, hidden, label of the heading it is at the end of].
    private func selState(_ h: B2Host) async throws -> String {
        try await h.string("""
            const ed = document.getElementById('editor'), s = getSelection();
            if (!s.rangeCount || !s.anchorNode || !s.focusNode || !ed.contains(s.anchorNode) || !ed.contains(s.focusNode)) return 'none';
            const block = n => { while (n && n.parentNode !== ed) n = n.parentNode; return n; };
            const a = block(s.anchorNode), f = block(s.focusNode);
            const hidden = [a, f].some(b => !b || b.classList.contains('md-hidden'));
            let at = '-';
            if (s.isCollapsed && a && /^H[1-6]$/.test(a.tagName)) {
              const pre = document.createRange(); pre.selectNodeContents(a); pre.setEnd(s.anchorNode, s.anchorOffset);
              if (pre.toString().length === a.textContent.length) at = a.textContent.replace(/[^A-Za-z0-9 ]/g, '').trim();
            }
            return (s.isCollapsed ? 'caret' : 'range') + ' ' + (hidden ? 'hidden' : 'visible') + ' endOf:' + at;
            """)
    }

    private func waitSelState(_ h: B2Host, _ expected: String) async throws -> String {
        var s = try await selState(h)
        let end = ContinuousClock.now + .milliseconds(800)
        while s != expected && ContinuousClock.now < end { await b2Sleep(20); s = try await selState(h) }
        return s
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: D, caret in 'text a1', Title 1 Only → caret at the end of A; Show Everything keeps it there")
    func exampleCaretMovesToHeadingEnd() async throws {
        let h = await B2Host.ready(text: b2D, withController: true)
        try await h.caret(after: "text a1")
        h.controller!.perform(.outline(.titles1))
        let folded = try await waitSelState(h, "caret visible endOf:A")
        #expect(folded == "caret visible endOf:A", "clause 2.8: expected an insertion point at the end of A, got \(folded)")
        h.controller!.perform(.outline(.showEverything))
        await b2Sleep(300)
        let open = try await selState(h)
        #expect(open == "caret visible endOf:A", "clause 2.8: after Show Everything the caret must stay at the end of A, got \(open)")
        #expect(h.written.isEmpty, "clause 2.8: moving the selection must not write the Markdown, got \(h.written)")
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: a non-empty selection hidden by folding becomes an insertion point at the end of the folding heading")
    func hiddenSelectionMoves() async throws {
        let h = await B2Host.ready(text: b2D, withController: true)
        try await h.select("text a1")
        h.controller!.perform(.outline(.titles1))
        let got = try await waitSelState(h, "caret visible endOf:A")
        #expect(got == "caret visible endOf:A", "clause 2.8: expected an insertion point at the end of A, never none or in hidden text; got \(got)")
        #expect(h.written.isEmpty, "clause 2.8: must not write the Markdown, got \(h.written)")
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: Titles 1–2 hides a caret under a Title 3: it goes to the nearest heading above that is still visible")
    func nearestVisibleHeading() async throws {
        let h = await B2Host.ready(text: b2D, withController: true)
        try await h.caret(after: "A1x")
        h.controller!.perform(.outline(.titles2))
        let got = try await waitSelState(h, "caret visible endOf:A1")
        #expect(got == "caret visible endOf:A1", "clause 2.8: expected an insertion point at the end of A1, got \(got)")
    }

    /// The selection's anchor as "<label of its top-level block>:<text offset in the block> <caret|range> <hidden|visible>".
    private func anchorState(_ h: B2Host) async throws -> String {
        try await h.string("""
            const ed = document.getElementById('editor'), s = getSelection();
            if (!s.rangeCount || !s.anchorNode || !ed.contains(s.anchorNode)) return 'none';
            let a = s.anchorNode; while (a && a.parentNode !== ed) a = a.parentNode;
            if (!a) return 'none';
            const pre = document.createRange(); pre.selectNodeContents(a); pre.setEnd(s.anchorNode, s.anchorOffset);
            const hidden = a.classList.contains('md-hidden');
            return a.textContent.replace(/[^A-Za-z0-9 ]/g, '').trim() + ':' + pre.toString().length + ' ' + (s.isCollapsed ? 'caret' : 'range') + ' ' + (hidden ? 'hidden' : 'visible');
            """)
    }

    private func waitAnchor(_ h: B2Host, _ expected: String) async throws -> String {
        var s = try await anchorState(h)
        let end = ContinuousClock.now + .milliseconds(800)
        while s != expected && ContinuousClock.now < end { await b2Sleep(20); s = try await anchorState(h) }
        return s
    }

    /// Selects from `startOffset` characters into the first text node containing `startNeedle` to `endOffset`
    /// characters into the first text node containing `endNeedle`.
    private func selectSpan(_ h: B2Host, _ startNeedle: String, _ startOffset: Int, _ endNeedle: String, _ endOffset: Int) async throws {
        try await h.js("""
            const ed = document.getElementById('editor'); ed.focus();
            const find = needle => { const w = document.createTreeWalker(ed, NodeFilter.SHOW_TEXT); let n;
              while ((n = w.nextNode())) { const i = n.data.indexOf(needle); if (i >= 0) return [n, i]; } throw new Error('B2: not found ' + needle); };
            const [a, i] = find(sn), [b, j] = find(en);
            getSelection().setBaseAndExtent(a, i + so, b, j + eo);
            """, ["sn": startNeedle, "so": startOffset, "en": endNeedle, "eo": endOffset])
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: first heading a Title 3, caret in 'text c', Title 1 Only → caret at the start of the document, before the 'i' of intro")
    func noVisibleHeadingAboveGoesToDocumentStart() async throws {
        let h = await B2Host.ready(text: "intro\n\n### C\n\ntext c\n\n# A\n\ntext a", withController: true)
        try await h.caret(after: "text c")
        h.controller!.perform(.outline(.titles1))
        let got = try await waitAnchor(h, "intro:0 caret visible")
        #expect(got == "intro:0 caret visible", "clause 2.8: expected an insertion point at the start of the document, got \(got)")
        #expect(h.written.isEmpty, "clause 2.8: must not write the Markdown, got \(h.written)")
        h.controller!.perform(.outline(.showEverything))
        await b2Sleep(300)
        let open = try await anchorState(h)
        #expect(open == "intro:0 caret visible", "clause 2.8: Show Everything must keep the insertion point, got \(open)")
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: D, a selection from after 'in' in intro to the middle of 'text a', Title 1 Only → an insertion point after 'in'")
    func endHiddenCollapsesToStartInIntro() async throws {
        let h = await B2Host.ready(text: b2D, withController: true)
        try await selectSpan(h, "intro", 2, "text a", 6)
        h.controller!.perform(.outline(.titles1))
        let got = try await waitAnchor(h, "intro:2 caret visible")
        #expect(got == "intro:2 caret visible", "clause 2.8: expected an insertion point after 'in' in intro, got \(got)")
        #expect(h.written.isEmpty, "clause 2.8: must not write the Markdown, got \(h.written)")
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: D, a selection from the middle of 'A1' to the middle of 'text a1', Titles 1–2 → an insertion point where it started in A1")
    func endHiddenCollapsesToStartInA1() async throws {
        let h = await B2Host.ready(text: b2D, withController: true)
        try await selectSpan(h, "A1", 1, "text a1", 4)
        h.controller!.perform(.outline(.titles2))
        let got = try await waitAnchor(h, "A1:1 caret visible")
        #expect(got == "A1:1 caret visible", "clause 2.8: expected an insertion point in A1 at offset 1, got \(got)")
        #expect(h.written.isEmpty, "clause 2.8: must not write the Markdown, got \(h.written)")
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: a selection that stays visible is not changed, even by Collapse All Sections")
    func visibleSelectionStays() async throws {
        let h = await B2Host.ready(text: b2D, withController: true)
        try await h.select("intro")
        h.controller!.perform(.collapseAllSections)
        await b2Sleep(300)
        let got = try await h.string("const s = getSelection(); return JSON.stringify([s.anchorNode.data, s.anchorOffset, s.focusNode.data, s.focusOffset]);")
        #expect(got == "[\"intro\",0,\"intro\",5]", "clause 2.8: the visible selection must not change, got \(got)")
        try await h.caret(after: "intro")
        h.controller!.perform(.outline(.titles1))
        await b2Sleep(300)
        let caret = try await h.string("const s = getSelection(); return JSON.stringify([s.anchorNode.data, s.anchorOffset, s.focusOffset]);")
        #expect(caret == "[\"intro\",5,5]", "clause 2.8: the visible caret must not change, got \(caret)")
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: outline commands work while the pane is read-only")
    func outlineReadOnly() async throws {
        let h = await B2Host.ready(text: b2D, editable: false, withController: true)
        h.controller!.perform(.outline(.titles1))
        await b2Sleep(300)
        let n = try await h.double("return [...document.getElementById('editor').children].filter(e => e.classList.contains('md-hidden')).length;")
        #expect(n == 6, "clause 2.8: the read-only page must fold at Title 1 Only (6 hidden blocks), got \(n)")
        #expect(h.written.isEmpty, "clause 2.8: never writes, got \(h.written)")
    }

    // clear-clause: outline-folding#2.9
    @Test("outline-folding#2.9: View ▸ Outline commands do nothing on an HTML page, and don't change it or its source")
    func outlineOnHTML() async throws {
        let html = "<html><body><h1>One</h1><p>text</p><h2>Two</h2><p>more</p></body></html>"
        let h = await B2Host.ready(text: html, content: .html(runsScripts: false), withController: true)
        let before = try await h.host.webView.callAsyncJavaScript("return document.documentElement.outerHTML;", arguments: [:], in: nil, contentWorld: .page) as? String
        h.controller!.perform(.outline(.titles1))
        h.controller!.perform(.collapseAllSections)
        await b2Sleep(300)
        let after = try await h.host.webView.callAsyncJavaScript("return document.documentElement.outerHTML;", arguments: [:], in: nil, contentWorld: .page) as? String
        #expect(after == before, "clause 2.9: the HTML page must not change; before \(String(describing: before)), after \(String(describing: after))")
        #expect(h.written.isEmpty, "clause 2.9: the HTML source must not change, got \(h.written)")
    }

    // clear-clause: outline-folding#2.9
    @Test("outline-folding#2.9: the Outline menu isn't shown for HTML pages", .disabled("BACKLOG: needs a UI scenario test; the toolbar is a SwiftUI view"))
    func outlineMenuHiddenForHTML() async throws {}

    // clear-clause: outline-folding#1.2
    @Test("outline-folding#1.2: fold arrows, muted folded titles", .disabled("BACKLOG: needs a UI scenario test; the arrows are drawn by the page's styles (the editor-page evidence checks the colour and the classes)"))
    func arrowsScenario() async throws {}
}
