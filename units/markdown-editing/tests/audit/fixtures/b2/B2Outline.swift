import Foundation
import Testing
import MarkdownEditingContract

/// The example document D of the outline-folding spec.
let b2D = "intro\n\n# A\n\ntext a\n\n## A1\n\ntext a1\n\n### A1x\n\nx\n\n# B\n\ntext b\n"

let b2DOpen = "intro | A | text a | A1 | text a1 | A1x | x | B | text b"
let b2DAllFolded = "intro | A[folded] | (text a) | (A1) | (text a1) | (A1x) | (x) | B[folded] | (text b)"

extension B2EditorPage {
    func outline(_ v: MarkdownOutlineValue) async throws { try await command(.outline, v.rawValue) }
    func foldClick(_ heading: String) async throws -> Bool { try await bool("return __b2.foldClick(h);", ["h": heading]) }
    func waitShape(_ expected: String, timeout ms: Int = 600) async throws -> String {
        var s = try await shape()
        let end = ContinuousClock.now + .milliseconds(ms)
        while s != expected && ContinuousClock.now < end { await b2Sleep(20); s = try await shape() }
        return s
    }
    func outlineState(_ expected: Int) async -> Int? {
        _ = await b2Wait(timeout: .milliseconds(600)) { sink.decodedStates.last?.outline == expected }
        return sink.decodedStates.last?.outline
    }
}

@MainActor
func b2OpenD(editable: Bool = true) async throws -> B2EditorPage {
    let page = try await B2EditorPage.make(editable: editable)
    try await page.setMarkdown(b2D)
    return page
}

/// Where the selection is, read through `window.getSelection()`.
struct B2SelState: Decodable, Equatable, CustomStringConvertible {
    var present: Bool          // there is a selection with a range inside the editor
    var collapsed: Bool
    var hidden: Bool           // an end of the selection lies in a hidden block
    var atEndOf: String?       // collapsed at the very end of this heading's text (label), else nil
    var block: String?         // label of the top-level block the selection's anchor is in
    var offset: Int?           // the anchor's text offset within that block
    var description: String { present ? "selection(collapsed: \(collapsed), hidden: \(hidden), atEndOf: \(atEndOf ?? "nil"), at: \(block ?? "nil"):\(offset.map(String.init) ?? "nil"))" : "no selection" }
}

extension B2EditorPage {
    func selState() async throws -> B2SelState {
        let json = try await string("""
            const ed = document.getElementById('editor'), s = getSelection();
            if (!s.rangeCount || !s.anchorNode || !s.focusNode || !ed.contains(s.anchorNode) || !ed.contains(s.focusNode))
              return JSON.stringify({ present: false, collapsed: false, hidden: false, atEndOf: null, block: null, offset: null });
            const block = n => { while (n && n.parentNode !== ed) n = n.parentNode; return n; };
            const a = block(s.anchorNode), f = block(s.focusNode);
            const hidden = [a, f].some(b => !b || b.classList.contains('md-hidden') || !!(b.closest && b.closest('.md-hidden')));
            let atEndOf = null;
            if (s.isCollapsed && a && /^H[1-6]$/.test(a.tagName)) {
              const pre = document.createRange(); pre.selectNodeContents(a); pre.setEnd(s.anchorNode, s.anchorOffset);
              if (pre.toString().length === a.textContent.length) atEndOf = __b2.label(a);
            }
            let blockLabel = null, offset = null;
            if (a && a.parentNode === ed) {
              blockLabel = __b2.label(a);
              const p = document.createRange(); p.selectNodeContents(a); p.setEnd(s.anchorNode, s.anchorOffset);
              offset = p.toString().length;
            }
            return JSON.stringify({ present: true, collapsed: s.isCollapsed, hidden, atEndOf, block: blockLabel, offset });
            """)
        return try JSONDecoder().decode(B2SelState.self, from: Data(json.utf8))
    }

    /// Polls the selection until `done` holds or the time is up (never waits for a frame); returns the last reading.
    func waitSelection(timeout ms: Int = 600, until done: (B2SelState) -> Bool) async throws -> B2SelState {
        var s = try await selState()
        let end = ContinuousClock.now + .milliseconds(ms)
        while !done(s) && ContinuousClock.now < end { await b2Sleep(20); s = try await selState() }
        return s
    }
}
