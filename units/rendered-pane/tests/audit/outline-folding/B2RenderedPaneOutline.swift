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
    @Test("outline-folding#2.8: an outline command doesn't take keyboard focus, change the selection or write")
    func outlineDoesNotTakeFocus() async throws {
        let h = await B2Host.ready(text: b2D, withController: true)
        try await h.caret(after: "text a")
        let selBefore = try await h.string("const s = getSelection(); return JSON.stringify([s.anchorNode.data, s.anchorOffset, s.focusOffset]);")
        // The source pane stands in as another responder holding the focus.
        let source = NSTextField(frame: CGRect(x: 0, y: 0, width: 100, height: 20))
        h.host.webView.superview?.addSubview(source)
        h.window.makeFirstResponder(source)
        h.controller!.perform(.outline(.titles1))
        h.controller!.perform(.collapseAllSections)
        await b2Sleep(400)
        #expect(h.window.firstResponder === source || (h.window.firstResponder as? NSText)?.delegate === source,
                "clause 2.8: the focus must stay in the source pane, first responder is \(String(describing: h.window.firstResponder))")
        let selAfter = try await h.string("const s = getSelection(); return JSON.stringify([s.anchorNode.data, s.anchorOffset, s.focusOffset]);")
        #expect(selAfter == selBefore, "clause 2.8: the selection changed from \(selBefore) to \(selAfter)")
        #expect(h.written.isEmpty, "clause 2.8: an outline command must not write the Markdown, got \(h.written)")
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
