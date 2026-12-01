// linked-scrolling#6.4, 8.2, 8.3, 8.4: the HTML page's scroll API (RenderedScrollScriptAPI) in its content world.
import Foundation
import Testing
import LinkedScrollingContract

@Suite("linked-scrolling HTML page")
struct DHTMLPageScrollTests {
    struct Measure: Decodable {
        var y: Double, scrollHeight: Double, inner: Double, current: Double
        var blocks: [[Double]]
    }

    /// A page whose `<p>` tags start on source lines 3 and 9, with a zero-size block between them.
    static let source = """
        <!DOCTYPE html>
        <html>
        <body style="margin:0;padding-top:50px">
        <p style="height:300px;margin:0">one</p>

        <div style="height:0"></div>


        <div>
        <p style="height:500px;margin:0">two</p>
        </div>
        <section style="height:400px">three</section>
        </body>
        </html>
        """

    private func probe(_ page: DWebPage, lines: Int) async -> Measure? {
        // `data-src-line` is not part of any contract: the oracle takes the lines from the test's own source.
        let text = await page.string("""
            const se = document.scrollingElement;
            const blocks = Array.from(document.body.children).map(e => [e.getBoundingClientRect().top + window.scrollY, e.getBoundingClientRect().height]);
            return JSON.stringify({ y: window.scrollY, scrollHeight: se.scrollHeight, inner: window.innerHeight, current: currentLine(), blocks })
            """)
        guard let text, let m = try? JSONDecoder().decode(Measure.self, from: Data(text.utf8)) else { Issue.record("could not measure"); return nil }
        return m
    }

    // clear-clause: linked-scrolling#8.2
    @Test("linked-scrolling#8.2: anchors at the top, at each sized block's start-tag line, and at the bottom")
    func htmlAnchors() async {
        let h = await DHTMLPage.make(); defer { h.page.close() }
        let source = Self.source
        await h.showSource(source)
        let lineCount = source.split(separator: "\n", omittingEmptySubsequences: false).count
        guard let m0 = await probe(h.page, lines: lineCount) else { return }
        // body children: <p> (line 3), <div> zero size (line 5), <div> (line 8), <section> (line 11)
        let lines = [3, 5, 8, 11]
        #expect(m0.blocks.count == 4, "test premise: 4 body children, got \(m0.blocks.count)")
        let sized = zip(lines, m0.blocks).filter { $0.1[1] > 0 }.map { (line: $0.0, offset: $0.1[0]) }
        let oracle = DAnchorOracle(elements: sized, lineCount: lineCount, bottomOffset: m0.scrollHeight - m0.inner)
        #expect(oracle.anchors.count >= 4, "test premise: anchors \(oracle.anchors)")
        let maxScroll = max(0, m0.scrollHeight - m0.inner)
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        for i in 0..<60 {
            let y = Double(g.int(0...max(1, Int(maxScroll))))
            await h.page.call("window.scrollTo(0, y); return null", ["y": y])
            guard let m = await probe(h.page, lines: lineCount) else { return }
            let expected = oracle.line(atOffset: m.y)
            #expect(abs(m.current - expected) < 0.01, "clause 8.2/8.3 (seed \(seed), case \(i)): offset \(m.y) expected line \(expected), got \(m.current); anchors \(oracle.anchors)")
        }
        // the example: <p> tags on lines 3 and 9 give anchors at 0, 3, 9, line count
        let pTop = sized[0].offset
        await h.page.call("window.scrollTo(0, y); return null", ["y": pTop])
        let atP = await h.page.number("return currentLine()")
        #expect(atP != nil && abs(atP! - 3) < 0.01, "clause 8.2: at the first <p> expected line 3, got \(String(describing: atP))")
    }

    // clear-clause: linked-scrolling#8.2
    @Test("linked-scrolling#8.2: a zero-size element is not an anchor")
    func zeroSizeNotAnchor() async {
        let h = await DHTMLPage.make(); defer { h.page.close() }
        let source = Self.source
        await h.showSource(source)
        let lineCount = source.split(separator: "\n", omittingEmptySubsequences: false).count
        guard let m0 = await probe(h.page, lines: lineCount) else { return }
        let divTop = m0.blocks[2][0]       // the <div> on line 8 follows the zero-size one on line 5
        await h.page.call("window.scrollTo(0, y); return null", ["y": divTop])
        let line = await h.page.number("return currentLine()")
        #expect(line != nil && abs(line! - 8) < 0.01, "clause 8.2: at the sized <div> (line 8) expected 8, got \(String(describing: line)); a zero-size anchor on line 5 would give a different value")
    }

    // clear-clause: linked-scrolling#8.3
    @Test("linked-scrolling#8.3: property, scrollToLine scrolls to the interpolated offset at 60 lines")
    func scrollToLine() async {
        let h = await DHTMLPage.make(); defer { h.page.close() }
        let source = Self.source
        await h.showSource(source)
        let lineCount = source.split(separator: "\n", omittingEmptySubsequences: false).count
        guard let m0 = await probe(h.page, lines: lineCount) else { return }
        let sized = zip([3, 5, 8, 11], m0.blocks).filter { $0.1[1] > 0 }.map { (line: $0.0, offset: $0.1[0]) }
        let oracle = DAnchorOracle(elements: sized, lineCount: lineCount, bottomOffset: m0.scrollHeight - m0.inner)
        let maxScroll = max(0, m0.scrollHeight - m0.inner)
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        for i in 0..<60 {
            let line = Double(g.int(0...((lineCount + 4) * 4))) / 4
            await h.page.call("window.scrollTo(0, 0); scrollToLine(l); return null", ["l": line])
            await h.page.wait(ms: 5)
            let y = await h.page.number("return window.scrollY") ?? -1
            let expected = min(oracle.offset(forLine: line), maxScroll)
            #expect(abs(y - expected) < 1.5, "clause 8.3 (seed \(seed), case \(i)): scrollToLine(\(line)) expected offset \(expected), got \(y)")
        }
    }

    // clear-clause: linked-scrolling#8.3
    @Test("linked-scrolling#8.3: currentLine is a number in range")
    func currentLineBounds() async {
        let h = await DHTMLPage.make(); defer { h.page.close() }
        await h.showSource("<html><body></body></html>")
        let empty = await h.page.number("return currentLine()")
        #expect(empty != nil && empty!.isFinite && empty! >= 0, "clause 8.3: empty page expected a finite line, got \(String(describing: empty))")
        await h.showSource(Self.source)
        await h.page.call("window.scrollTo(0, 10000000); return null")
        let end = await h.page.number("return currentLine()")
        let lineCount = Self.source.split(separator: "\n", omittingEmptySubsequences: false).count
        #expect(end != nil && end!.isFinite && end! >= 0 && end! <= Double(lineCount), "clause 8.3: past the end expected 0...\(lineCount), got \(String(describing: end))")
    }

    // clear-clause: linked-scrolling#8.4
    @Test("linked-scrolling#8.4: no scroll message for scrollToLine")
    func scrollMessages() async {
        let h = await DHTMLPage.make(); defer { h.page.close() }
        await h.showSource(Self.source)
        await h.page.wait(ms: 250)
        h.page.clearMessages()
        await h.page.call("scrollToLine(9); return null")
        await h.page.wait(ms: 400)
        #expect(h.page.messages(named: RenderedScrollScriptAPI.scrollMessage).isEmpty, "clause 8.4: scrollToLine expected no message, got \(h.page.messages)")
    }

    // clear-clause: linked-scrolling#8.4
    @Test("linked-scrolling#8.4: a user scroll posts the current line once per animation frame", .disabled("BACKLOG: needs a key, visible window"))
    func userScrollMessage() async {
        let h = await DHTMLPage.make(); defer { h.page.close() }
        await h.showSource(Self.source)
        await h.page.wait(ms: 250)
        h.page.clearMessages()
        await h.page.call("for (let i = 1; i <= 10; i++) window.scrollTo(0, i * 20); return null")
        _ = await h.page.waitForMessage(RenderedScrollScriptAPI.scrollMessage)
        await h.page.wait(ms: 300)
        let n = h.page.messages(named: RenderedScrollScriptAPI.scrollMessage).count
        #expect(n == 1, "clause 8.4: 10 scrolls inside one frame expected one message, got \(n)")
    }

    // clear-clause: linked-scrolling#6.4
    @Test("linked-scrolling#6.4: a page showing new source keeps its scroll position (HTML page)")
    func keepsPosition() async {
        let h = await DHTMLPage.make(); defer { h.page.close() }
        let tall = DHTMLPage.source((0..<200).map { "Paragraph \($0) with some words." })
        await h.showSource(tall)
        await h.page.call("window.scrollTo(0, 1200); return null")
        await h.updateSource(DHTMLPage.source((0..<200).map { "Paragraph \($0) with some more words." } + ["extra"]))
        await h.page.wait(ms: 50)
        let y = await h.page.number("return window.scrollY")
        #expect(y != nil && abs(y! - 1200) < 1, "clause 6.4: expected the page to stay at 1200, got \(String(describing: y))")
    }
}
