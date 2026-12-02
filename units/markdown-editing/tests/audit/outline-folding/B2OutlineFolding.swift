import Foundation
import Testing
import MarkdownEditingContract
import MarkdownEditing

// outline-folding, the editor page's part (Requirements 1 to 4).

@Suite("outline-folding: sections and folding by hand")
@MainActor
struct B2FoldingByHandTests {
    // clear-clause: outline-folding#1.1
    @Test("outline-folding#1.1: in D every heading is foldable and intro is in no section (nothing hidden)")
    func sectionsInD() async throws {
        let page = try await b2OpenD()
        let foldable = try await page.string("return [...document.getElementById('editor').children].filter(e => e.classList.contains('md-foldable')).map(e => __b2.label(e)).join(',');")
        #expect(foldable == "A,A1,A1x,B", "clause 1.1: expected A,A1,A1x,B foldable, got \(foldable)")
        let shape = try await page.shape()
        #expect(shape == b2DOpen, "clause 1.1: a fresh D shows everything; expected \(b2DOpen), got \(shape)")
    }

    // clear-clause: outline-folding#1.1
    @Test("outline-folding#1.1: A's section runs to B: folding A hides text a, A1, text a1, A1x, x but not intro or B")
    func sectionRange() async throws {
        let page = try await b2OpenD()
        _ = try await page.foldClick("A")
        let got = try await page.waitShape("intro | A[folded] | (text a) | (A1) | (text a1) | (A1x) | (x) | B | text b")
        #expect(got == "intro | A[folded] | (text a) | (A1) | (text a1) | (A1x) | (x) | B | text b", "clause 1.1: got \(got)")
    }

    // clear-clause: outline-folding#1.1
    @Test("outline-folding#1.1: headings inside lists or quotes don't fold; only A is foldable")
    func nestedHeadingsNotFoldable() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("# A\n\n- x\n  # not top\n\n> # quoted\n")
        let foldable = try await page.string("""
            return JSON.stringify({ top: [...document.getElementById('editor').querySelectorAll('.md-foldable')].map(e => __b2.label(e)),
              nested: [...document.querySelectorAll('#editor li h1, #editor blockquote h1, #editor li .md-foldable, #editor blockquote .md-foldable')].length });
            """)
        let o = try JSONSerialization.jsonObject(with: Data(foldable.utf8)) as! [String: Any]
        #expect(o["top"] as? [String] == ["A"], "clause 1.1: expected only A foldable, got \(foldable)")
    }

    // clear-clause: outline-folding#1.1
    @Test("outline-folding#1.1: blocks before the first heading are never hidden, however everything is folded")
    func introNeverHidden() async throws {
        let page = try await b2OpenD()
        try await page.outline(.titles1)
        try await page.command(.outline, "collapse")
        let hiddenIntro = try await page.bool("return document.getElementById('editor').firstElementChild.classList.contains('md-hidden');")
        #expect(!hiddenIntro, "clause 1.1: the block before the first heading must stay visible")
    }

    // clear-clause: outline-folding#1.1
    @Test("outline-folding#1.1: a section ends at the next heading of the same or a higher level (generated documents)")
    func sectionsProperty() async throws {
        let seed = b2Seed()
        var rng = B2SplitMix64(seed: seed)
        let page = try await B2EditorPage.make()
        for round in 0..<100 {
            var levels: [Int] = []
            var md = "intro\n\n"
            for i in 0..<Int.random(in: 1...6, using: &rng) {
                let level = Int.random(in: 1...4, using: &rng)
                levels.append(level)
                md += String(repeating: "#", count: level) + " T\(i)\n\ntext \(i)\n\n"
            }
            try await page.setMarkdown("")  // forget earlier fold states (3.1 would carry them over)
            try await page.setMarkdown(md)
            // Fold the first heading and compute the expected hidden blocks with a slow reference.
            _ = try await page.foldClick("T0")
            var expectedHidden: [String] = []
            var i = 1
            while i < levels.count && levels[i] > levels[0] { i += 1 }
            for k in 0..<i { expectedHidden.append("text \(k)"); if k > 0 { expectedHidden.append("T\(k)") } }
            let hidden = try await page.string("return JSON.stringify([...document.getElementById('editor').children].filter(e => e.classList.contains('md-hidden')).map(e => __b2.label(e)));")
            let got = Set(try JSONSerialization.jsonObject(with: Data(hidden.utf8)) as! [String])
            #expect(got == Set(expectedHidden), "clause 1.1: levels \(levels): expected hidden \(expectedHidden.sorted()), got \(got.sorted()) (seed \(seed), round \(round))")
        }
    }

    // clear-clause: outline-folding#1.2
    @Test("outline-folding#1.2: after folding A the heading text is shown in a muted colour, unlike an open heading")
    func foldedHeadingMuted() async throws {
        let page = try await b2OpenD()
        let open = try await page.string("return getComputedStyle(__b2.heading('B')).color;")
        _ = try await page.foldClick("A")
        _ = try await page.waitShape("intro | A[folded] | (text a) | (A1) | (text a1) | (A1x) | (x) | B | text b")
        let folded = try await page.string("return getComputedStyle(__b2.heading('A')).color;")
        #expect(folded != open, "clause 1.2: a folded heading must be muted; folded colour \(folded), open colour \(open)")
    }

    // clear-clause: outline-folding#1.2
    @Test("outline-folding#1.2: the fold arrow's look and visibility", .disabled("BACKLOG: needs a UI scenario test; the contract names no element or attribute for the arrow, only the heading classes"))
    func foldArrowLook() async throws {
        // Scenario: hover an open heading, the arrow points down; fold it, the arrow points right and stays visible
        // when the pointer leaves; headings that can't fold (inside a list or quote) show no arrow.
    }

    // clear-clause: outline-folding#1.3
    @Test("outline-folding#1.3: clicking A1's arrow folds A1")
    func clickFoldsA1() async throws {
        let page = try await b2OpenD()
        _ = try await page.foldClick("A1")
        let expected = "intro | A | text a | A1[folded] | (text a1) | (A1x) | (x) | B | text b"
        let got = try await page.waitShape(expected)
        #expect(got == expected, "clause 1.3: expected \(expected), got \(got)")
    }

    // clear-clause: outline-folding#1.3
    @Test("outline-folding#1.3: at Title 1 Only, clicking A's arrow opens A fully, with every sub-section")
    func clickOpensFully() async throws {
        let page = try await b2OpenD()
        try await page.outline(.titles1)
        _ = try await page.foldClick("A")
        let expected = "intro | A | text a | A1 | text a1 | A1x | x | B[folded] | (text b)"
        let got = try await page.waitShape(expected)
        #expect(got == expected, "clause 1.3: expected \(expected), got \(got)")
    }

    // clear-clause: outline-folding#1.3
    @Test("outline-folding#1.3: a click on the arrow doesn't move the insertion point, change the selection or the Markdown")
    func clickKeepsSelection() async throws {
        let page = try await b2OpenD()
        try await page.select(.caret("in|tro"))
        let before = try await page.snapshot()
        let md = try await page.fromDOM()
        let mark = page.sink.markdown.count
        let mousedownAllowed = try await page.foldClick("A")
        await b2Sleep(300)
        let after = try await page.snapshot()
        #expect(!mousedownAllowed, "clause 1.3: the press must be handled (default prevented) so the insertion point can't move")
        #expect(after == before, "clause 1.3: the selection moved from \(before) to \(after)")
        #expect(page.sink.markdown.count == mark, "clause 1.3: folding must not write the Markdown, got \(page.sink.markdown.suffix(from: mark))")
        let md2 = try await page.fromDOM()
        #expect(md == md2, "clause 1.3: the Markdown changed from \(md.debugDescription) to \(md2.debugDescription)")
    }

    // clear-clause: outline-folding#1.4
    @Test("outline-folding#1.4: folding A1 by hand reports outline -1")
    func foldByHandReportsMinusOne() async throws {
        let page = try await b2OpenD()
        _ = try await page.foldClick("A1")
        let o = await page.outlineState(-1)
        #expect(o == -1, "clause 1.4: expected \"outline\":-1, got \(String(describing: o)) in \(page.sink.states)")
    }

    // clear-clause: outline-folding#1.4
    @Test("outline-folding#1.4: after Titles 1–2, folding by hand stops reporting the level")
    func foldByHandAfterLevel() async throws {
        let page = try await b2OpenD()
        try await page.outline(.titles2)
        _ = await page.outlineState(2)
        _ = try await page.foldClick("B")
        let o = await page.outlineState(-1)
        #expect(o == -1, "clause 1.4: expected -1 after folding by hand, got \(String(describing: o))")
    }
}

@Suite("outline-folding: outline levels")
@MainActor
struct B2OutlineLevelTests {
    // clear-clause: outline-folding#2.3
    @Test("outline-folding#2.3: D at Titles 1–2")
    func titles2() async throws {
        let page = try await b2OpenD()
        try await page.outline(.titles2)
        let expected = "intro | A[titles] | (text a) | A1[folded] | (text a1) | (A1x) | (x) | B[titles] | (text b)"
        let got = try await page.waitShape(expected)
        #expect(got == expected, "clause 2.3: expected \(expected), got \(got)")
    }

    // clear-clause: outline-folding#2.3
    @Test("outline-folding#2.3: D at Title 1 Only")
    func title1Only() async throws {
        let page = try await b2OpenD()
        try await page.outline(.titles1)
        let got = try await page.waitShape(b2DAllFolded)
        #expect(got == b2DAllFolded, "clause 2.3: expected \(b2DAllFolded), got \(got)")
    }

    // clear-clause: outline-folding#2.3
    @Test("outline-folding#2.3: D at Titles 1–3 and 1–6 shows every heading (the deepest folded or titles-only), no body text")
    func deeperLevels() async throws {
        let page = try await b2OpenD()
        try await page.outline(.titles3)
        let t3 = "intro | A[titles] | (text a) | A1[titles] | (text a1) | A1x[folded] | (x) | B[titles] | (text b)"
        let got3 = try await page.waitShape(t3)
        #expect(got3 == t3, "clause 2.3: Titles 1–3 expected \(t3), got \(got3)")
        try await page.outline(.titles6)
        let t6 = "intro | A[titles] | (text a) | A1[titles] | (text a1) | A1x[titles] | (x) | B[titles] | (text b)"
        let got6 = try await page.waitShape(t6)
        #expect(got6 == t6, "clause 2.3: Titles 1–6 expected \(t6), got \(got6)")
    }

    // clear-clause: outline-folding#2.3
    @Test("outline-folding#2.3: no body text and no heading deeper than the level is shown (generated documents and levels)")
    func levelsProperty() async throws {
        let seed = b2Seed()
        var rng = B2SplitMix64(seed: seed)
        let page = try await B2EditorPage.make()
        for round in 0..<100 {
            var md = "intro\n\n"
            var headings: [(String, Int)] = []
            for i in 0..<Int.random(in: 1...7, using: &rng) {
                let level = Int.random(in: 1...6, using: &rng)
                headings.append(("T\(i)", level))
                md += String(repeating: "#", count: level) + " T\(i)\n\nbody \(i)\n\n"
            }
            try await page.setMarkdown(md)
            let n = Int.random(in: 1...6, using: &rng)
            try await page.command(.outline, String(n))
            await b2Sleep(10)
            let visible = try await page.string("return JSON.stringify([...document.getElementById('editor').children].filter(e => !e.classList.contains('md-hidden')).map(e => __b2.label(e)));")
            let got = try JSONSerialization.jsonObject(with: Data(visible.utf8)) as! [String]
            // Reference: a heading is visible when no earlier heading of a smaller level has been seen at level >= n... computed
            // from the clause: only top-level headings of level n or less, whose enclosing sections aren't folded, plus 'intro'.
            var expected = ["intro"]
            for (name, level) in headings where level <= n {
                // hidden when an enclosing heading is folded: a heading at level n is folded, so it hides deeper ones only.
                expected.append(name)
            }
            #expect(got == expected, "clause 2.3: Titles 1–\(n) on \(headings): expected visible \(expected), got \(got) (seed \(seed), round \(round))")
        }
    }

    // clear-clause: outline-folding#2.4
    @Test("outline-folding#2.4: Show Everything after Titles 1–2 opens everything")
    func showEverything() async throws {
        let page = try await b2OpenD()
        try await page.outline(.titles2)
        try await page.outline(.showEverything)
        let got = try await page.waitShape(b2DOpen)
        #expect(got == b2DOpen, "clause 2.4: expected \(b2DOpen), got \(got)")
    }

    // clear-clause: outline-folding#2.4
    @Test("outline-folding#2.4: Show Everything opens sections that were folded by hand too")
    func showEverythingAfterHand() async throws {
        let page = try await b2OpenD()
        _ = try await page.foldClick("A1")
        _ = try await page.foldClick("B")
        try await page.outline(.showEverything)
        let got = try await page.waitShape(b2DOpen)
        #expect(got == b2DOpen, "clause 2.4: expected \(b2DOpen), got \(got)")
    }

    // clear-clause: outline-folding#2.5
    @Test("outline-folding#2.5: Collapse All Sections on D")
    func collapseAll() async throws {
        let page = try await b2OpenD()
        try await page.command(.outline, "collapse")
        let got = try await page.waitShape(b2DAllFolded)
        #expect(got == b2DAllFolded, "clause 2.5: expected \(b2DAllFolded), got \(got)")
    }

    // clear-clause: outline-folding#2.6
    @Test("outline-folding#2.6: Titles 1–3 reports 3; Collapse All Sections reports -1; Expand All reports 0")
    func reportedOutline() async throws {
        let page = try await b2OpenD()
        try await page.outline(.titles3)
        var o = await page.outlineState(3)
        #expect(o == 3, "clause 2.6: Titles 1–3 expected \"outline\":3, got \(String(describing: o))")
        try await page.command(.outline, "collapse")
        o = await page.outlineState(-1)
        #expect(o == -1, "clause 2.6: Collapse All Sections expected -1, got \(String(describing: o))")
        try await page.outline(.showEverything)
        o = await page.outlineState(0)
        #expect(o == 0, "clause 2.6: Expand All expected 0, got \(String(describing: o))")
    }

    // clear-clause: outline-folding#2.6
    @Test("outline-folding#2.6: every level 1 to 6 is reported as itself")
    func everyLevelReported() async throws {
        let page = try await b2OpenD()
        for level in 1...6 {
            try await page.command(.outline, String(level))
            let o = await page.outlineState(level)
            #expect(o == level, "clause 2.6: level \(level) expected, got \(String(describing: o))")
        }
    }

    // clear-clause: outline-folding#2.7
    @Test("outline-folding#2.7: reading under B far down, Title 1 Only leaves B at the top of the view")
    func keepsPlaceInView() async throws {
        let page = try await B2EditorPage.make(size: CGSize(width: 1000, height: 200))
        var md = ""
        for h in 1...10 {
            md += "# H\(h)\n\n"
            for i in 0..<6 { md += "filler \(h) \(i)\n\n" }
        }
        try await page.setMarkdown(md)
        // Scroll so that H5's text is at the top of the view.
        try await page.js("window.scrollTo(0, __b2.heading('H5').getBoundingClientRect().top + scrollY + 80);")
        await b2Sleep(100)
        let before = try await page.double("return scrollY;")
        #expect(before > 0, "test set-up: the page must be scrolled, scrollY is \(before)")
        try await page.outline(.titles1)
        await b2Sleep(150)
        let top = try await page.double("return __b2.heading('H5').getBoundingClientRect().top;")
        let y = try await page.double("return scrollY;")
        #expect(top >= -1 && top < 80, "clause 2.7: expected H5 at the top of the view, its top is at \(top) (scrollY \(y))")
        #expect(y > 0, "clause 2.7: must not jump to the top of the document (scrollY \(y))")
    }

    // clear-clause: outline-folding#2.7
    @Test("outline-folding#2.7: a heading that would move above the view is scrolled to the top")
    func scrollsHeadingIntoView() async throws {
        let page = try await B2EditorPage.make()
        var md = "# A\n\n"
        for i in 0..<80 { md += "filler a \(i)\n\n" }
        md += "# B\n\nend\n"
        try await page.setMarkdown(md)
        try await page.js("window.scrollTo(0, 1200);")
        await b2Sleep(100)
        try await page.outline(.titles1)
        await b2Sleep(150)
        let visible = try await page.bool("""
            const r = __b2.heading('A').getBoundingClientRect(); return r.bottom > 0 && r.top < innerHeight;
            """)
        #expect(visible, "clause 2.7: A's heading must be in view once its section folded under the view")
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: an outline command never changes the selection, the Markdown or writes, and works read-only")
    func outlineIsViewOnly() async throws {
        for editable in [true, false] {
            let page = try await b2OpenD(editable: editable)
            if editable { try await page.select(.caret("in|tro")) }  // outside every section: folding can't hide it
            let selBefore = try await page.snapshot()
            let md = try await page.fromDOM()
            try await page.outline(.titles1)
            let got = try await page.waitShape(b2DAllFolded)
            #expect(got == b2DAllFolded, "clause 2.8 (editable \(editable)): the command must work; expected \(b2DAllFolded), got \(got)")
            await b2Sleep(300)
            #expect(page.sink.markdown.isEmpty, "clause 2.8 (editable \(editable)): must not write Markdown, got \(page.sink.markdown)")
            let md2 = try await page.fromDOM()
            #expect(md2 == md, "clause 2.8: the Markdown must not change; \(md.debugDescription) became \(md2.debugDescription)")
            let selAfter = try await page.snapshot()
            #expect(selAfter == selBefore, "clause 2.8 (editable \(editable)): the selection must not change; \(selBefore) became \(selAfter)")
        }
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: a selection that stays visible is not changed by an outline command")
    func outlineKeepsVisibleSelection() async throws {
        // (selection, outline command): each stays visible, so the selection must be exactly as before.
        let cases: [(B2Sel, MarkdownOutlineValue)] = [
            (.caret("in|tro"), .titles1), (.select("intro"), .titles2), (.caret("B|"), .titles1), (.select("B"), .titles1),
            (.caret("A|"), .titles2), (.caret("A1|"), .titles2), (.caret("A|"), .titles1), (.caret("in|tro"), .collapseAll),
        ]
        for (sel, value) in cases {
            let page = try await b2OpenD()
            try await page.select(sel)
            let before = try await page.snapshot()
            try await page.outline(value)
            await b2Sleep(150)
            let after = try await page.snapshot()
            #expect(after == before, "clause 2.8: \(sel) with outline \(value.rawValue) stays visible; the selection must not change; \(before) became \(after)")
        }
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: D, caret in 'text a1', Title 1 Only → caret at the end of A; Show Everything keeps it there")
    func exampleCaretMovesToHeadingEnd() async throws {
        let page = try await b2OpenD()
        try await page.select(.caret("text a|1"))
        let md = try await page.fromDOM()
        try await page.outline(.titles1)
        let folded = try await page.waitSelection { $0.atEndOf == "A" }
        #expect(folded.atEndOf == "A" && folded.collapsed && !folded.hidden, "clause 2.8: expected an insertion point at the end of A, got \(folded)")
        _ = try await page.waitShape(b2DAllFolded)
        try await page.outline(.showEverything)
        _ = try await page.waitShape(b2DOpen)
        await b2Sleep(150)
        let open = try await page.selState()
        #expect(open.atEndOf == "A" && open.collapsed && !open.hidden, "clause 2.8: after Show Everything the caret must stay at the end of A, got \(open)")
        let md2 = try await page.fromDOM()
        #expect(md2 == md, "clause 2.8: the Markdown must not change; \(md.debugDescription) became \(md2.debugDescription)")
        #expect(page.sink.markdown.isEmpty, "clause 2.8: moving the selection must not write Markdown, got \(page.sink.markdown)")
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: a caret hidden by folding moves to the end of the nearest visible heading above it")
    func caretMovesToNearestVisibleHeading() async throws {
        // (caret, outline, the heading whose end the caret must reach)
        let cases: [(B2Sel, MarkdownOutlineValue, String)] = [
            (.caret("text a|"), .titles1, "A"), (.caret("A|1"), .titles1, "A"), (.caret("x|", nth: 3), .titles1, "A"),
            (.caret("text b|"), .titles1, "B"), (.caret("text a|"), .titles2, "A"),
            // Titles 1–2 hide A1x (a Title 3) and its text: the nearest heading above that is still visible is A1.
            (.caret("A1x|"), .titles2, "A1"), (.caret("x|", nth: 3), .titles2, "A1"), (.caret("text a1|"), .titles2, "A1"),
            (.caret("text a|"), .collapseAll, "A"), (.caret("text b|"), .collapseAll, "B"),
        ]
        for (sel, value, heading) in cases {
            let page = try await b2OpenD()
            try await page.select(sel)
            try await page.outline(value)
            let got = try await page.waitSelection { $0.atEndOf == heading }
            #expect(got.atEndOf == heading && got.collapsed && !got.hidden,
                    "clause 2.8: \(sel) with outline \(value.rawValue): expected an insertion point at the end of \(heading), got \(got)")
            #expect(page.sink.markdown.isEmpty, "clause 2.8: must not write Markdown, got \(page.sink.markdown)")
        }
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: a non-empty selection hidden by folding becomes an insertion point at the end of the folding heading")
    func selectionMovesToHeadingEnd() async throws {
        let cases: [(B2Sel, MarkdownOutlineValue, String)] = [
            (.select("text a1"), .titles1, "A"),
            (.span("|text a1", "A1x|"), .titles1, "A"),    // spans several hidden blocks of A's section
            (.span("|text a1", "A1x|"), .titles2, "A1"),   // all of it hidden, under A1
            (.select("text b"), .titles1, "B"),
        ]
        for (sel, value, heading) in cases {
            let page = try await b2OpenD()
            try await page.select(sel)
            try await page.outline(value)
            let got = try await page.waitSelection { $0.atEndOf == heading }
            #expect(got.present, "clause 2.8: the selection must not be dropped; \(sel) with outline \(value.rawValue) left none")
            #expect(got.atEndOf == heading && got.collapsed && !got.hidden,
                    "clause 2.8: \(sel) with outline \(value.rawValue): expected an insertion point at the end of \(heading), got \(got)")
        }
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: first heading a Title 3, caret in 'text c', Title 1 Only → caret at the start of the document, before the 'i' of intro")
    func caretWithNoVisibleHeadingGoesToDocumentStart() async throws {
        let page = try await B2EditorPage.make()
        let md = "intro\n\n### C\n\ntext c\n\n# A\n\ntext a"
        try await page.setMarkdown(md)
        try await page.select(.caret("text c|"))
        let before = try await page.fromDOM()
        try await page.outline(.titles1)
        let got = try await page.waitSelection { $0.block == "intro" && $0.offset == 0 }
        #expect(got.present && got.collapsed && !got.hidden && got.block == "intro" && got.offset == 0,
                "clause 2.8: expected an insertion point at the start of the document (intro, offset 0), got \(got)")
        let hiddenC = try await page.bool("const h = __b2.heading('C'); return !h || h.classList.contains('md-hidden') || !!h.closest('.md-hidden');")
        #expect(hiddenC, "clause 2.8: C is hidden at Title 1 Only (it is a Title 3), so no visible heading is above the caret")
        let after = try await page.fromDOM()
        #expect(after == before, "clause 2.8: the Markdown must not change; \(before.debugDescription) became \(after.debugDescription)")
        #expect(page.sink.markdown.isEmpty, "clause 2.8: must not write Markdown, got \(page.sink.markdown)")
        // The caret stays there when everything is shown again.
        try await page.outline(.showEverything)
        await b2Sleep(100)
        let open = try await page.selState()
        #expect(open == got, "clause 2.8: Show Everything must keep the insertion point; \(got) became \(open)")
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: a hidden selection with no visible heading above it (not a caret) also goes to the start of the document")
    func hiddenSelectionWithNoVisibleHeadingGoesToDocumentStart() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("intro\n\n### C\n\ntext c\n\n# A\n\ntext a")
        try await page.select(.select("text c"))
        try await page.outline(.titles1)
        let got = try await page.waitSelection { $0.block == "intro" && $0.offset == 0 }
        #expect(got.present && got.collapsed && !got.hidden && got.block == "intro" && got.offset == 0,
                "clause 2.8: expected an insertion point at the start of the document, got \(got)")
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: D, a selection from after 'in' in intro to the middle of 'text a', Title 1 Only → an insertion point after 'in'")
    func selectionEndHiddenCollapsesToStartInIntro() async throws {
        let page = try await b2OpenD()
        try await page.select(.span("in|tro", "text a|"))
        let md = try await page.fromDOM()
        try await page.outline(.titles1)
        let got = try await page.waitSelection { $0.collapsed }
        #expect(got.present && got.collapsed && !got.hidden && got.block == "intro" && got.offset == 2,
                "clause 2.8: expected an insertion point at intro offset 2, got \(got)")
        let md2 = try await page.fromDOM()
        #expect(md2 == md, "clause 2.8: the Markdown must not change; \(md.debugDescription) became \(md2.debugDescription)")
        #expect(page.sink.markdown.isEmpty, "clause 2.8: must not write Markdown, got \(page.sink.markdown)")
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: D, a selection from the middle of 'A1' to the middle of 'text a1', Titles 1–2 → an insertion point where it started in A1")
    func selectionEndHiddenCollapsesToStartInA1() async throws {
        let page = try await b2OpenD()
        try await page.select(.span("A|1", "text a|1"))
        try await page.outline(.titles2)
        let got = try await page.waitSelection { $0.collapsed }
        #expect(got.present && got.collapsed && !got.hidden && got.block == "A1" && got.offset == 1,
                "clause 2.8: expected an insertion point in A1 at offset 1, got \(got)")
        #expect(page.sink.markdown.isEmpty, "clause 2.8: must not write Markdown, got \(page.sink.markdown)")
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: a selection whose start and end both stay visible is not collapsed")
    func fullyVisibleRangeStays() async throws {
        let page = try await b2OpenD()
        try await page.select(.span("in|tro", "A|"))   // intro to the end of A: both visible at Title 1 Only
        let before = try await page.snapshot()
        try await page.outline(.titles1)
        await b2Sleep(150)
        let after = try await page.snapshot()
        #expect(after == before, "clause 2.8: both ends stay visible, so the selection must not change; \(before) became \(after)")
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: generated documents (first heading maybe deeper than the level, text before it), selections and levels")
    func hiddenSelectionProperty() async throws {
        let seed = b2Seed()
        var rng = B2SplitMix64(seed: seed)
        let page = try await B2EditorPage.make()
        var documentStartCases = 0, collapseCases = 0, headingCases = 0
        for round in 0..<150 {
            // Top-level blocks: a body paragraph before the first heading, then headings and paragraphs. The first
            // heading may be of any level, so it may be deeper than the chosen level (then nothing visible is above it).
            var md = "intro\n\n"
            var blocks: [(level: Int, label: String)] = [(0, "intro")]   // level 0: a body block
            for i in 0..<Int.random(in: 2...8, using: &rng) {
                if Bool.random(using: &rng) {
                    let level = Int.random(in: 1...4, using: &rng)
                    md += String(repeating: "#", count: level) + " T\(i)\n\n"
                    blocks.append((level, "T\(i)"))
                } else {
                    md += "para \(i)\n\n"
                    blocks.append((0, "para \(i)"))
                }
            }
            let level = Int.random(in: 1...4, using: &rng)
            // Half the rounds use a deliberately deep first heading, so the "no visible heading above" case is common.
            if round % 2 == 0, let first = blocks.firstIndex(where: { $0.level > 0 }), blocks[first].level <= level, level < 4 {
                let deeper = Int.random(in: (level + 1)...4, using: &rng)
                let label = blocks[first].label
                md = md.replacingOccurrences(of: String(repeating: "#", count: blocks[first].level) + " " + label + "\n", with: String(repeating: "#", count: deeper) + " " + label + "\n")
                blocks[first].level = deeper
            }
            // A caret (start and end the same block) or a range from the end of one block to the end of a later one.
            let startPick = Int.random(in: 0..<blocks.count, using: &rng)
            let endPick = Bool.random(using: &rng) ? startPick : Int.random(in: startPick..<blocks.count, using: &rng)
            let start = blocks[startPick], end = blocks[endPick]
            // Reference from clauses 1.1 and 2.3: a block is visible if it comes before the first heading, or is a heading
            // of level ≤ N; the target of a hidden start is the nearest visible heading above it, else the document start.
            let firstHeading = blocks.firstIndex { $0.level > 0 } ?? blocks.count
            func isVisible(_ i: Int) -> Bool { i < firstHeading || (blocks[i].level > 0 && blocks[i].level <= level) }
            let startVisible = isVisible(startPick), endVisible = isVisible(endPick)
            try await page.setMarkdown("")
            try await page.setMarkdown(md)
            let sel: B2Sel = startPick == endPick ? .caret(start.label + "|") : .span(start.label + "|", end.label + "|")
            try await page.select(sel)
            let before = try await page.snapshot()
            try await page.outline(MarkdownOutlineValue(rawValue: String(level))!)
            let context = "levels \(blocks.map { "\($0.level):\($0.label)" }), selection from end of \(start.label) to end of \(end.label), Titles 1–\(level) (seed \(seed), round \(round))"
            if !startVisible {
                if let h = blocks[..<startPick].last(where: { $0.level > 0 && $0.level <= level })?.label {
                    headingCases += 1
                    let got = try await page.waitSelection(timeout: 600) { $0.atEndOf == h }
                    #expect(got.atEndOf == h && got.collapsed && !got.hidden, "clause 2.8: expected an insertion point at the end of \(h), got \(got); \(context)")
                    try await page.outline(.showEverything)
                    await b2Sleep(40)
                    let open = try await page.selState()
                    #expect(open == got, "clause 2.8: Show Everything must keep the insertion point; \(got) became \(open); \(context)")
                } else {
                    documentStartCases += 1
                    let got = try await page.waitSelection(timeout: 600) { $0.block == "intro" && $0.offset == 0 && $0.collapsed }
                    #expect(got.present && got.collapsed && !got.hidden && got.block == "intro" && got.offset == 0,
                            "clause 2.8: no visible heading above: expected an insertion point at the start of the document, got \(got); \(context)")
                    try await page.outline(.showEverything)
                    await b2Sleep(40)
                    let open = try await page.selState()
                    #expect(open == got, "clause 2.8: Show Everything must keep the insertion point; \(got) became \(open); \(context)")
                }
            } else if !endVisible {
                collapseCases += 1
                let got = try await page.waitSelection(timeout: 600) { $0.collapsed }
                #expect(got.present && got.collapsed && !got.hidden && got.block == start.label && got.offset == start.label.count,
                        "clause 2.8: the start stays visible; expected an insertion point at the end of \(start.label) (its start offset \(start.label.count)), got \(got); \(context)")
            } else if startPick == endPick || !(startPick + 1 ..< endPick).contains(where: { !isVisible($0) }) {
                // Both ends visible and nothing hidden between them: the selection must not change.
                await b2Sleep(40)
                let after = try await page.snapshot()
                #expect(after == before, "clause 2.8: still visible, the selection must not change; \(before) became \(after); \(context)")
            }
        }
        #expect(documentStartCases > 0 && collapseCases > 0 && headingCases > 0,
                "clause 2.8: the generator must exercise every branch; document start \(documentStartCases), collapse \(collapseCases), heading \(headingCases) (seed \(seed))")
    }

    // clear-clause: outline-folding#2.8
    @Test("outline-folding#2.8: an outline command doesn't take keyboard focus")
    func outlineKeepsFocusElsewhere() async throws {
        let page = try await b2OpenD()
        try await page.js("""
            const i = document.createElement('input'); i.id = 'b2-other'; document.body.appendChild(i); i.focus();
            """)
        try await page.outline(.titles1)
        await b2Sleep(100)
        let active = try await page.string("return document.activeElement && document.activeElement.id;")
        #expect(active == "b2-other", "clause 2.8: the focus must stay where it was, active element is \(active.debugDescription)")
    }

    // clear-clause: outline-folding#2.1
    @Test("outline-folding#2.1: the toolbar's Outline menu and its check mark", .disabled("BACKLOG: needs a UI scenario test; the contract gives no toolbar model, only FormattingState.outline"))
    func outlineMenuToolbar() async throws {
        // Scenario: choose Titles 1–3 in the Outline menu at the right edge of the toolbar; the menu shows
        // "Titles 1–3" checked and only that one; the menu is absent for HTML pages; help text as in the clause.
    }

    // clear-clause: outline-folding#2.6
    @Test("outline-folding#2.6: the Outline button is tinted while the outline isn't 0", .disabled("BACKLOG: needs a UI scenario test; the tint is a view detail"))
    func outlineButtonTint() async throws {
        // Scenario: Titles 1–3 → the Outline button has the accent tint; Show Everything → it hasn't.
    }
}

@Suite("outline-folding: folding over edits, revealing, hidden content")
@MainActor
struct B2FoldingOverEditsTests {
    // clear-clause: outline-folding#3.1
    @Test("outline-folding#3.1: D after Collapse All, with a paragraph added at the end: A and B stay folded")
    func addParagraph() async throws {
        let page = try await b2OpenD()
        try await page.command(.outline, "collapse")
        _ = try await page.waitShape(b2DAllFolded)
        try await page.setMarkdown(b2D + "\nadded\n")
        let expected = "intro | A[folded] | (text a) | (A1) | (text a1) | (A1x) | (x) | B[folded] | (text b) | (added)"
        let got = try await page.waitShape(expected)
        #expect(got == expected, "clause 3.1: expected \(expected), got \(got)")
    }

    // clear-clause: outline-folding#3.1
    @Test("outline-folding#3.1: renaming '# A' to '# A renamed' opens it; A1 stays folded")
    func renameOpens() async throws {
        let page = try await b2OpenD()
        try await page.command(.outline, "collapse")
        _ = try await page.waitShape(b2DAllFolded)
        try await page.setMarkdown(b2D.replacingOccurrences(of: "# A\n", with: "# A renamed\n"))
        let expected = "intro | A renamed | text a | A1[folded] | (text a1) | (A1x) | (x) | B[folded] | (text b)"
        let got = try await page.waitShape(expected)
        #expect(got == expected, "clause 3.1: expected \(expected), got \(got)")
    }

    // clear-clause: outline-folding#3.1
    @Test("outline-folding#3.1: headings with the same level and text are matched by how many come before")
    func duplicateHeadings() async throws {
        let page = try await B2EditorPage.make()
        let md = "# Same\n\none\n\n# Same\n\ntwo\n\n# Same\n\nthree\n"
        try await page.setMarkdown(md)
        _ = try await page.foldClick("Same")  // the first "Same"
        let before = try await page.shape()
        #expect(before == "Same[folded] | (one) | Same | two | Same | three", "test set-up: expected only the first Same folded, got \(before)")
        try await page.setMarkdown(md + "\nmore\n")
        let expected = "Same[folded] | (one) | Same | two | Same | three | more"
        let after = try await page.waitShape(expected)
        #expect(after == expected, "clause 3.1: the first 'Same' must stay folded and the others open; expected \(expected), got \(after)")
    }

    // clear-clause: outline-folding#3.1
    @Test("outline-folding#3.1: fold states survive being shown again (generated fold patterns)")
    func foldStatesSurvive() async throws {
        let seed = b2Seed()
        var rng = B2SplitMix64(seed: seed)
        let page = try await B2EditorPage.make()
        let md = "# H1\n\na\n\n## H2\n\nb\n\n# H3\n\nc\n\n## H4\n\nd\n\n# H5\n\ne\n"
        for round in 0..<100 {
            try await page.setMarkdown(md)
            try await page.outline(.showEverything)
            for h in ["H1", "H2", "H3", "H4", "H5"] where Bool.random(using: &rng) { _ = try await page.foldClick(h) }
            let before = try await page.shape()
            try await page.setMarkdown(md)
            let after = try await page.shape()
            #expect(after == before, "clause 3.1: showing the same text again must keep the folds; before \(before), after \(after) (seed \(seed), round \(round))")
        }
    }

    // clear-clause: outline-folding#3.2
    @Test("outline-folding#3.2: D with A1 folded, typing in 'text a' keeps A1 folded")
    func typingKeepsFolds() async throws {
        let page = try await b2OpenD()
        _ = try await page.foldClick("A1")
        try await page.select(.caret("text a|"))
        try await page.type("Z")
        let expected = "intro | A | text aZ | A1[folded] | (text a1) | (A1x) | (x) | B | text b"
        let got = try await page.waitShape(expected)
        #expect(got == expected, "clause 3.2: expected \(expected), got \(got)")
    }

    // clear-clause: outline-folding#3.2
    @Test("outline-folding#3.2: D with A1 folded, turning 'intro' into a Title 2 makes a new, open section")
    func newHeadingStartsOpen() async throws {
        let page = try await b2OpenD()
        _ = try await page.foldClick("A1")
        try await page.select(.caret("in|tro"))
        try await page.command(.block, "h2")
        let expected = "intro | A | text a | A1[folded] | (text a1) | (A1x) | (x) | B | text b"
        let got = try await page.waitShape(expected)
        #expect(got == expected, "clause 3.2: expected \(expected), got \(got)")
        let foldable = try await page.bool("return document.getElementById('editor').firstElementChild.classList.contains('md-foldable');")
        #expect(foldable, "clause 3.2: the new heading must be a foldable section")
    }

    // clear-clause: outline-folding#3.2
    @Test("outline-folding#3.2: typing in intro keeps the other folds")
    func removeHeadingKeepsOthers() async throws {
        let page = try await b2OpenD()
        _ = try await page.foldClick("B")
        _ = try await page.foldClick("A1")
        try await page.select(.caret("in|tro"))
        try await page.type("Z")
        let expected = "inZtro | A | text a | A1[folded] | (text a1) | (A1x) | (x) | B[folded] | (text b)"
        let got = try await page.waitShape(expected)
        #expect(got == expected, "clause 3.2: expected \(expected), got \(got)")
    }

    // clear-clause: outline-folding#3.3
    @Test("outline-folding#3.3: fold state is never written into the Markdown")
    func foldNotInMarkdown() async throws {
        let page = try await b2OpenD()
        let plain = try await page.fromDOM()
        try await page.command(.outline, "collapse")
        let folded = try await page.fromDOM()
        #expect(folded == plain, "clause 3.3: folding changed the Markdown from \(plain.debugDescription) to \(folded.debugDescription)")
        #expect(!folded.contains("collapsed") && !folded.contains("md-"), "clause 3.3: no fold state may be in the text, got \(folded.debugDescription)")
    }

    // clear-clause: outline-folding#3.3
    @Test("outline-folding#3.3: closing and reopening D (a new page) shows everything")
    func reopenShowsEverything() async throws {
        let first = try await b2OpenD()
        try await first.command(.outline, "collapse")
        _ = try await first.waitShape(b2DAllFolded)
        let second = try await b2OpenD()
        let got = try await second.shape()
        #expect(got == b2DOpen, "clause 3.3: a reopened window shows everything; expected \(b2DOpen), got \(got)")
        let o = second.sink.decodedStates.last?.outline ?? 0
        #expect(o == 0, "clause 3.3: expected outline 0 in a new window, got \(o)")
    }

    // clear-clause: outline-folding#4.1
    @Test("outline-folding#4.1: D at Title 1 Only, find revealing 'x' opens what hides it and reports -1")
    func findReveals() async throws {
        let page = try await b2OpenD()
        try await page.outline(.titles1)
        _ = try await page.waitShape(b2DAllFolded)
        let result = try await page.string("return findSearch({query:'x', isRegex:false, matchCase:true, mode:'wholeWord'});")
        #expect(result.contains("\"count\":1") || result.contains("\"count\": 1"), "test set-up: expected one whole-word match for x, got \(result)")
        let expected = "intro | A | text a | A1 | text a1 | A1x | x | B[folded] | (text b)"
        let got = try await page.waitShape(expected)
        #expect(got == expected, "clause 4.1: expected \(expected), got \(got)")
        let o = await page.outlineState(-1)
        #expect(o == -1, "clause 4.1: expected outline -1 after revealing, got \(String(describing: o))")
    }

    // clear-clause: outline-folding#4.1
    @Test("outline-folding#4.1: revealing a block opens only the headings that hide it")
    func findRevealsOnlyHiders() async throws {
        let page = try await b2OpenD()
        try await page.command(.outline, "collapse")
        _ = try await page.waitShape(b2DAllFolded)
        _ = try await page.string("return findSearch({query:'text b', isRegex:false, matchCase:true, mode:'contains'});")
        let expected = "intro | A[folded] | (text a) | (A1) | (text a1) | (A1x) | (x) | B | text b"
        let got = try await page.waitShape(expected)
        #expect(got == expected, "clause 4.1: expected \(expected), got \(got)")
    }

    // clear-clause: outline-folding#4.2
    @Test("outline-folding#4.2: deleting a selection from 'text a' to 'B' with A1 folded removes the hidden blocks too, and undo restores them")
    func deleteAcrossFolded() async throws {
        let page = try await b2OpenD()
        _ = try await page.foldClick("A1")
        let original = try await page.fromDOM()
        try await page.select(.span("|text a", "|B"))
        try await page.key("Delete")
        let after = try await page.fromDOM()
        for gone in ["A1", "text a1", "A1x"] {
            #expect(!after.contains(gone), "clause 4.2: '\(gone)' hidden in the folded section must be deleted too, got \(after.debugDescription)")
        }
        #expect(!after.split(separator: "\n").contains("x"), "clause 4.2: the hidden paragraph 'x' must be deleted, got \(after.debugDescription)")
        #expect(after.contains("B") && after.contains("text b") && after.contains("intro"), "clause 4.2: text outside the selection stays, got \(after.debugDescription)")
        let undone = try await page.bool("return document.execCommand('undo');")
        let restored = try await page.fromDOM()
        #expect(undone && restored == original, "clause 4.2: undo must bring the blocks back; expected \(original.debugDescription), got \(restored.debugDescription)")
    }

    // clear-clause: outline-folding#4.2
    @Test("outline-folding#4.2: folded blocks stay in the document (the Markdown holds them)")
    func foldedBlocksStay() async throws {
        let page = try await b2OpenD()
        let plain = try await page.fromDOM()
        try await page.command(.outline, "collapse")
        let count = try await page.double("return document.getElementById('editor').children.length;")
        #expect(count == 9, "clause 4.2: all 9 top-level blocks of D must stay in the document, got \(count)")
        let after = try await page.fromDOM()
        #expect(after == plain, "clause 4.2: hidden blocks must stay in the Markdown")
    }
}
