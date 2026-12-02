// linked-scrolling#6.4, 8.1, 8.3, 8.4, 8.5: the Markdown page's scroll API (RenderedScrollScriptAPI), loaded in a WKWebView.
import Foundation
import Testing
import LinkedScrollingContract
import MarkdownEditingContract

@Suite("linked-scrolling Markdown page")
struct DMarkdownPageScrollTests {
    struct Measure: Decodable {
        var y: Double, scrollHeight: Double, inner: Double, lines: Int, current: Double
        var items: [[Double]]
        var folded: Int
    }

    /// One JavaScript evaluation that reads everything the oracle needs together with `currentLine()`.
    private static let probe = """
        const ed = document.getElementById('editor');
        const els = Array.from(ed.querySelectorAll('[data-line]'));
        const se = document.scrollingElement;
        return JSON.stringify({ y: window.scrollY, scrollHeight: se.scrollHeight, inner: window.innerHeight,
            lines: parseInt(ed.getAttribute('data-lines')), current: currentLine(),
            items: els.map(e => [parseInt(e.getAttribute('data-line')), e.getBoundingClientRect().top + window.scrollY]),
            folded: els.filter(e => e.getBoundingClientRect().height === 0).length })
        """

    static func measure(_ page: DWebPage) async -> Measure? {
        guard let text = await page.string(probe), let m = try? JSONDecoder().decode(Measure.self, from: Data(text.utf8)) else {
            Issue.record("could not measure the page"); return nil
        }
        return m
    }

    static func oracle(_ m: Measure) -> DAnchorOracle {
        DAnchorOracle(elements: m.items.map { (Int($0[0]), $0[1]) }, lineCount: m.lines, bottomOffset: m.scrollHeight - 0.4 * m.inner)
    }

    static func longDocument(paragraphs: Int = 80) -> String {
        (0..<paragraphs).map { i in i % 10 == 0 ? "## Section \(i)\n\nBody of section \(i) with some words." : "Paragraph \(i) with some words to fill the line.\n\n- item a\n- item b" }.joined(separator: "\n\n")
    }

    // clear-clause: linked-scrolling#8.1
    @Test("linked-scrolling#8.1: the line count is exposed on the editor element as data-lines")
    func lineCountAttribute() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        let md = "first\n\nsecond\nsecond b\nsecond c\n\nthird\nthird b\nthird c\nthird d"
        await h.showMarkdown(md)
        let lines = await h.page.string("return document.getElementById('\(MarkdownEditorPage.editorElementID)').getAttribute('\(MarkdownEditorPage.lineCountAttribute)')")
        #expect(lines == "10", "clause 8.1: a 10-line document expected data-lines 10, got \(String(describing: lines))")
    }

    // clear-clause: linked-scrolling#8.1, linked-scrolling#8.3
    @Test("linked-scrolling#8.1: anchors (0,0), (2, block 2), (6, block 3), (10, bottom) for the example document")
    func exampleAnchors() async {
        let h = await DMarkdownPage.make(size: CGSize(width: 800, height: 50)); defer { h.page.close() }
        await h.showMarkdown("first\n\nsecond\nsecond b\nsecond c\n\nthird\nthird b\nthird c\nthird d")
        guard let m = await Self.measure(h.page) else { return }
        let lines = m.items.map { Int($0[0]) }
        #expect(lines.contains(0) && lines.contains(2) && lines.contains(6), "clause 8.1 premise: blocks at source lines 0, 2, 6, got \(lines)")
        let top2 = m.items.first { Int($0[0]) == 2 }![1], top3 = m.items.first { Int($0[0]) == 6 }![1]
        let maxScroll = m.scrollHeight - m.inner
        // A 50 pt view: the page ends 60% of the view above its content (padding-bottom 40vh), so block 3 is reachable only in a small view.
        // The page scrolls in whole pixels: allow 1.5 px of the steeper segment.
        let tolerance = 1.5 * max(2 / top2, 4 / (top3 - top2))
        for (y, expected) in [(top2 / 2, 1.0), (top2, 2.0), ((top2 + top3) / 2, 4.0), (top3, 6.0)] where y <= maxScroll {
            await h.page.call("window.scrollTo(0, y); return null", ["y": y])
            let got = await h.page.number("return currentLine()")
            #expect(got != nil && abs(got! - expected) < tolerance, "clause 8.1/8.3: at offset \(y) expected line \(expected) (±\(tolerance)), got \(String(describing: got))")
            if let m = await Self.measure(h.page) {
                let exact = Self.oracle(m).line(atOffset: m.y)
                #expect(abs(m.current - exact) < 0.01, "clause 8.3: at the actual offset \(m.y) expected line \(exact), got \(m.current)")
            }
        }
        #expect(top3 <= maxScroll, "test premise: block 3 reachable at the small window height (top \(top3), max scroll \(maxScroll))")
    }

    // clear-clause: linked-scrolling#8.3
    @Test("linked-scrolling#8.3: property, currentLine interpolates between the anchors at 100 scroll offsets")
    func currentLineProperty() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown(Self.longDocument())
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        guard let base = await Self.measure(h.page) else { return }
        let maxScroll = max(0, base.scrollHeight - base.inner)
        for i in 0..<100 {
            let y = Double(g.int(0...Int(maxScroll)))
            await h.page.call("window.scrollTo(0, y); return null", ["y": y])
            guard let m = await Self.measure(h.page) else { return }
            let expected = Self.oracle(m).line(atOffset: m.y)
            #expect(abs(m.current - expected) < 0.01, "clause 8.3 (seed \(seed), case \(i)): offset \(m.y) expected line \(expected), got \(m.current)")
            #expect(m.current >= 0 && m.current <= Double(m.lines), "clause 8.3: line \(m.current) outside 0...\(m.lines)")
        }
    }

    // clear-clause: linked-scrolling#8.3
    @Test("linked-scrolling#8.3: property, scrollToLine scrolls to the interpolated offset at 100 lines")
    func scrollToLineProperty() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown(Self.longDocument())
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        guard let m0 = await Self.measure(h.page) else { return }
        let oracle = Self.oracle(m0)
        let maxScroll = max(0, m0.scrollHeight - m0.inner)
        for i in 0..<100 {
            let line = Double(g.int(0...(m0.lines * 4 + 8))) / 4
            await h.page.call("window.scrollTo(0, 0); scrollToLine(l); return null", ["l": line])
            await h.page.wait(ms: 5)
            let y = await h.page.number("return window.scrollY") ?? -1
            let expected = min(oracle.offset(forLine: line), maxScroll)
            #expect(abs(y - expected) < 1.5, "clause 8.3 (seed \(seed), case \(i)): scrollToLine(\(line)) expected offset \(expected), got \(y)")
        }
    }

    // clear-clause: linked-scrolling#8.3
    @Test("linked-scrolling#8.3: currentLine is a number in range for an empty document and past the end")
    func currentLineBounds() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown("")
        let empty = await h.page.number("return currentLine()")
        #expect(empty != nil && empty!.isFinite && empty! >= 0 && empty! <= 1, "clause 8.3: empty document expected a finite line in 0...1, got \(String(describing: empty))")
        await h.showMarkdown(Self.longDocument())
        await h.page.call("window.scrollTo(0, 10000000); return null")
        guard let m = await Self.measure(h.page) else { return }
        #expect(m.current.isFinite && m.current >= 0 && m.current <= Double(m.lines), "clause 8.3: scrolled past the end expected 0...\(m.lines), got \(m.current)")
        let line = await h.page.number("return currentLine()")
        #expect(line != nil && !line!.isNaN, "clause 8.3: currentLine must be a number")
    }

    // clear-clause: linked-scrolling#8.1
    @Test("linked-scrolling#8.1: an element hidden by a folded section is measured like any other")
    func foldedSections() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown(Self.longDocument())
        await h.page.call("editorCommand('outline', '1'); return null")
        guard let before = await Self.measure(h.page) else { return }
        #expect(before.folded > 0, "clause 8.1 premise: some elements hidden by the fold")
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        let maxScroll = max(0, before.scrollHeight - before.inner)
        for i in 0..<30 {
            await h.page.call("window.scrollTo(0, y); return null", ["y": Double(g.int(0...max(1, Int(maxScroll))))])
            guard let m = await Self.measure(h.page) else { return }
            let expected = Self.oracle(m).line(atOffset: m.y)
            #expect(abs(m.current - expected) < 0.01, "clause 8.1 (seed \(seed), case \(i)): folded page at offset \(m.y) expected \(expected), got \(m.current)")
        }
    }

    // MARK: 8.4

    // clear-clause: linked-scrolling#8.4
    @Test("linked-scrolling#8.4: scrollToLine posts no scroll message for its own scroll")
    func noMessageForOwnScroll() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown(Self.longDocument())
        await h.page.wait(ms: 250)
        h.page.clearMessages()
        await h.page.call("scrollToLine(40); return null")
        await h.page.wait(ms: 400)
        #expect(h.page.messages(named: RenderedScrollScriptAPI.scrollMessage).isEmpty,
                "clause 8.4: expected no scroll message for scrollToLine(40), got \(h.page.messages(named: RenderedScrollScriptAPI.scrollMessage))")
        let y = await h.page.number("return window.scrollY")
        #expect((y ?? 0) > 0, "test premise: scrollToLine(40) scrolled the page, got \(String(describing: y))")
    }

    // clear-clause: linked-scrolling#8.4
    @Test("linked-scrolling#8.4: a user scroll posts the current line, once per animation frame", .disabled("BACKLOG: needs a key, visible window"))
    func messageForUserScroll() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown(Self.longDocument())
        await h.page.wait(ms: 250)
        h.page.clearMessages()
        await h.page.call("for (let i = 1; i <= 20; i++) window.scrollTo(0, i * 30); return null")
        let first = await h.page.waitForMessage(RenderedScrollScriptAPI.scrollMessage)
        #expect(first != nil, "clause 8.4: expected a scroll message after the user scrolled")
        await h.page.wait(ms: 300)
        let all = h.page.messages(named: RenderedScrollScriptAPI.scrollMessage)
        #expect(all.count == 1, "clause 8.4: 20 scrolls inside one frame expected one message, got \(all.count)")
        let line = await h.page.number("return currentLine()")
        if let n = (all.last as? NSNumber)?.doubleValue, let line {
            #expect(abs(n - line) < 0.01, "clause 8.4: the message expected the current line \(line), got \(n)")
        } else {
            Issue.record("clause 8.4: the scroll message body must be a Number, got \(String(describing: all.last))")
        }
        h.page.clearMessages()
        await h.page.call("window.scrollTo(0, 300); return null")
        _ = await h.page.waitForMessage(RenderedScrollScriptAPI.scrollMessage)
        await h.page.call("window.scrollTo(0, 600); return null")
        let second = await h.page.waitForMessage(RenderedScrollScriptAPI.scrollMessage, skipping: 1)
        #expect(second != nil, "clause 8.4: scrolls in separate frames expected a message each")
    }

    // clear-clause: linked-scrolling#8.4
    @Test("linked-scrolling#8.4: a scroll right after the page scrolled itself is not posted; a later one is")
    func windowAfterOwnScroll() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown(Self.longDocument())
        await h.page.wait(ms: 250)
        h.page.clearMessages()
        await h.page.call("scrollToLine(30); return null")
        await h.page.call("window.scrollBy(0, 40); return null")
        await h.page.wait(ms: 100)
        #expect(h.page.messages(named: RenderedScrollScriptAPI.scrollMessage).isEmpty, "clause 8.4: a scroll within 150 ms of scrollToLine expected no message, got \(h.page.messages)")
    }

    // clear-clause: linked-scrolling#8.4
    @Test("linked-scrolling#8.4: a user scroll after the 150 ms window is posted", .disabled("BACKLOG: needs a key, visible window"))
    func messageAfterWindow() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown(Self.longDocument())
        await h.page.wait(ms: 250)
        await h.page.call("scrollToLine(30); return null")
        await h.page.wait(ms: 350)
        h.page.clearMessages()
        await h.page.call("window.scrollBy(0, 40); return null")
        let later = await h.page.waitForMessage(RenderedScrollScriptAPI.scrollMessage)
        #expect(later != nil, "clause 8.4: a user scroll after the window expected a message")
    }

    // clear-clause: linked-scrolling#8.4, linked-scrolling#6.4
    @Test("linked-scrolling#8.4: keeping the position on re-render posts no scroll message")
    func noMessageOnRerender() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        let md = Self.longDocument()
        await h.showMarkdown(md)
        await h.page.call("window.scrollTo(0, 1200); return null")
        await h.page.wait(ms: 300)
        h.page.clearMessages()
        await h.showMarkdown(md + "\n\nOne more paragraph at the end.")
        await h.page.wait(ms: 400)
        #expect(h.page.messages(named: RenderedScrollScriptAPI.scrollMessage).isEmpty,
                "clause 8.4: re-rendering and keeping the position expected no scroll message, got \(h.page.messages)")
    }

    // MARK: 6.4 and 8.5

    // clear-clause: linked-scrolling#6.4
    @Test("linked-scrolling#6.4: a page showing new source keeps its scroll position (Markdown page)")
    func keepsScrollPosition() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        let md = Self.longDocument(paragraphs: 120)
        await h.showMarkdown(md)
        await h.page.call("window.scrollTo(0, 1200); return null")
        let before = await h.page.number("return window.scrollY")
        await h.showMarkdown(md + "\n\nAppended paragraph.")
        await h.page.wait(ms: 50)
        let after = await h.page.number("return window.scrollY")
        #expect(before == 1200 && after != nil && abs(after! - 1200) < 1, "clause 6.4: expected the page to stay at 1200, got \(String(describing: after))")
        let shorter = String(md.prefix(md.count / 2))
        await h.showMarkdown(shorter)
        await h.page.wait(ms: 50)
        let clamped = await h.page.number("return window.scrollY") ?? -1
        let max = await h.page.number("return document.scrollingElement.scrollHeight - window.innerHeight") ?? -1
        #expect(clamped >= 0 && clamped <= max + 1, "clause 6.4: expected the position kept as far as the new content allows (max \(max)), got \(clamped)")
    }

    // clear-clause: linked-scrolling#8.5
    @Test("linked-scrolling#8.5: a paragraph typed before a heading moves the heading's source line by 2")
    func linesRederived() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown("para one\n\n# Heading\n\nlast\n")
        let before = await h.page.number("return parseInt(document.querySelector('h1').getAttribute('data-line'))")
        #expect(before == 2, "clause 8.5 premise: the heading starts on line 2, got \(String(describing: before))")
        h.page.window.makeKeyAndOrderFront(nil)
        h.page.window.makeFirstResponder(h.page.webView)
        await h.page.call("""
            const t = document.querySelector('p').firstChild; const r = document.createRange();
            r.setStart(t, t.length); r.collapse(true); const s = getSelection(); s.removeAllRanges(); s.addRange(r);
            document.getElementById('editor').focus();
            document.execCommand('insertParagraph'); document.execCommand('insertText', false, 'new'); return null
            """)
        _ = await h.page.waitForMessage(MarkdownEditorMessage.markdown.rawValue)
        let ok = await dWaitAsync {
            await h.page.number("return parseInt(document.querySelector('h1').getAttribute('data-line'))") == 4
        }
        let after = await h.page.number("return parseInt(document.querySelector('h1').getAttribute('data-line'))")
        #expect(ok, "clause 8.5: expected the heading on line 4 after a new paragraph, got \(String(describing: after))")
    }
}
