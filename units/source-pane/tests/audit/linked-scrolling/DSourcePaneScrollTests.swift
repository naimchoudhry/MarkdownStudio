// linked-scrolling#4.5, 5.1, 7.1-7.3: the source pane's line positions, scroll reports and hold (off-screen editor).
import AppKit
import Foundation
import Testing
import LinkedScrollingContract
import SourcePane
import SourcePaneContract

@Suite("linked-scrolling source pane")
struct DSourcePaneScrollTests {
    private func rig(_ text: String, focused: Bool = false) -> DSourceRig {
        DSourceRig(text: text, size: CGSize(width: 420, height: 260), focused: focused)
    }

    /// A text whose line 10 wraps to several rows.
    private var wrapped: String {
        (0..<120).map { i in i == 10 ? "Line 10: " + String(repeating: "wrapping words ", count: 30) : "Line \(i) text" }.joined(separator: "\n")
    }

    // clear-clause: linked-scrolling#5.1
    @Test("linked-scrolling#5.1: the pane registers with the scroll coordinator as the source pane")
    func registers() {
        let r = rig("text"); defer { r.close() }
        #expect(r.scroll.registered[.source] === r.editor, "clause 5.1: expected the editor registered as .source, got \(String(describing: r.scroll.registered[.source]))")
    }

    // clear-clause: linked-scrolling#7.1
    @Test("linked-scrolling#7.1: the line at the top plus the fraction of its wrapped height above the top (10.25)")
    func currentLineFraction() async {
        let r = rig(wrapped); defer { r.close() }
        let g = r.lineGeometry(10)
        #expect(g.height > 3 * r.lineGeometry(9).height, "test premise: line 10 wraps to several rows (height \(g.height) vs \(r.lineGeometry(9).height))")
        r.userScroll(toY: g.top + g.height * 0.25)
        let line = await r.editor.currentLine()
        #expect(abs(line - 10.25) < 0.03, "clause 7.1: expected 10.25, got \(line)")
        r.userScroll(toY: g.top)
        let exact = await r.editor.currentLine()
        #expect(abs(exact - 10) < 0.01, "clause 7.1: top edge at the start of line 10 expected 10, got \(exact)")
    }

    // clear-clause: linked-scrolling#7.1
    @Test("linked-scrolling#7.1: wrapped rows are not counted as separate lines")
    func wrappedRowsNotLines() async {
        let r = rig(wrapped); defer { r.close() }
        r.userScroll(toY: r.lineGeometry(11).top)
        let line = await r.editor.currentLine()
        #expect(abs(line - 11) < 0.01, "clause 7.1: the top edge at the start of line 11 expected 11 whatever line 10's rows, got \(line)")
        r.userScroll(toY: r.lineGeometry(40).top + r.lineGeometry(40).height * 0.5)
        let half = await r.editor.currentLine()
        #expect(abs(half - 40.5) < 0.03, "clause 7.1: expected 40.5, got \(half)")
    }

    // clear-clause: linked-scrolling#7.1
    @Test("linked-scrolling#7.1: 0 when scrolled to the top or empty")
    func currentLineZero() async {
        let r = rig(wrapped); defer { r.close() }
        r.userScroll(toY: 0)
        let top = await r.editor.currentLine()
        #expect(top == 0, "clause 7.1: scrolled to the top expected 0, got \(top)")
        let empty = rig(""); defer { empty.close() }
        let none = await empty.editor.currentLine()
        #expect(none == 0, "clause 7.1: empty text expected 0, got \(none)")
    }

    // clear-clause: linked-scrolling#7.1, linked-scrolling#7.2
    @Test("linked-scrolling#7.1: property, scrolling to a line and reading it back agrees over 100 positions")
    func roundTripProperty() async {
        let r = rig(wrapped); defer { r.close() }
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        for i in 0..<100 {
            var n = g.int(0...80)
            var fraction = Double(g.int(0...7)) / 8
            if i == 0 { n = 0; fraction = 0 }  // always cover the line-0 case (7.1 reads 0, 7.2 goes to offset 0)
            let target = Double(n) + fraction
            let geometry = r.lineGeometry(n)
            let y = geometry.top + geometry.height * CGFloat(fraction)
            r.userScroll(toY: y)
            let line = await r.editor.currentLine()
            #expect(abs(line - target) < 0.03, "clause 7.1 (seed \(seed), case \(i)): offset \(y) expected line \(target), got \(line)")
            r.editor.scroll(toLine: target)
            // 7.2 (REV-1): line 0 at fraction 0 is the very top of the pane (offset 0), not line 0's top edge below the inset.
            let expectedY = (n == 0 && fraction == 0) ? 0 : y
            #expect(abs(r.scrollY - expectedY) < 1.5, "clause 7.2 (seed \(seed), case \(i)): scroll(toLine: \(target)) expected offset \(expectedY), got \(r.scrollY)")
        }
    }

    // clear-clause: linked-scrolling#7.2
    @Test("linked-scrolling#7.2: scrolling to 10.25 puts a quarter of line 10 above the top edge")
    func scrollToFraction() {
        let r = rig(wrapped); defer { r.close() }
        r.editor.scroll(toLine: 10.25)
        let g = r.lineGeometry(10)
        #expect(abs(r.scrollY - (g.top + g.height * 0.25)) < 1.5, "clause 7.2: expected offset \(g.top + g.height * 0.25), got \(r.scrollY)")
    }

    // clear-clause: linked-scrolling#7.2
    @Test("linked-scrolling#7.2: a line past the end scrolls to the bottom, never past it or above the top")
    func scrollBounds() {
        let r = rig(dLines(100)); defer { r.close() }
        r.editor.scroll(toLine: 9999)
        #expect(abs(r.scrollY - r.maxScrollY) < 1.5, "clause 7.2: scroll to 9999 expected the bottom (\(r.maxScrollY)), got \(r.scrollY)")
        r.editor.scroll(toLine: 98)
        #expect(r.scrollY <= r.maxScrollY + 0.5, "clause 7.2: must not scroll past the end, got \(r.scrollY) > \(r.maxScrollY)")
        r.editor.scroll(toLine: -5)
        #expect(r.scrollY >= -0.5 && r.scrollY < 1.5, "clause 7.2: must not scroll above the top, got \(r.scrollY)")
        r.editor.scroll(toLine: 0)
        #expect(abs(r.scrollY) < 1.5, "clause 7.2: line 0 expected the top, got \(r.scrollY)")
    }

    // clear-clause: linked-scrolling#7.2
    @Test("linked-scrolling#7.2: scrolling to line 0 goes to the very top of the pane, the top inset showing above line 0")
    func scrollToLineZeroIsVeryTop() {
        let r = rig(dLines(100)); defer { r.close() }
        let edge = r.lineGeometry(0).top
        #expect(edge > 1.5, "test premise: line 0's top edge is below the top inset, got \(edge)")
        r.editor.scroll(toLine: 40)
        #expect(r.scrollY > edge + 1.5, "test premise: the pane scrolled away from the top, got \(r.scrollY)")
        r.editor.scroll(toLine: 0)
        #expect(abs(r.scrollY) < 0.5, "clause 7.2: scroll to 0 expected offset 0 (not line 0's top edge at \(edge)), got \(r.scrollY)")
        r.editor.scroll(toLine: 0.5)
        let g = r.lineGeometry(0)
        #expect(abs(r.scrollY - (g.top + g.height * 0.5)) < 1.5, "clause 7.2: fractions measure from the line's top edge, expected offset \(g.top + g.height * 0.5), got \(r.scrollY)")
    }

    // clear-clause: linked-scrolling#7.3
    @Test("linked-scrolling#7.3: the pane's own scroll is not reported")
    func ownScrollNotReported() async {
        let r = rig(dLines(300)); defer { r.close() }
        r.scroll.isLinked = true
        r.editor.scroll(toLine: 40)
        try? await Task.sleep(for: .milliseconds(150))
        #expect(r.scroll.reports.isEmpty, "clause 7.3: scroll(toLine: 40) expected no report, got \(r.scroll.reports)")
        #expect(r.scrollY > 0, "test premise: the pane scrolled")
    }

    // clear-clause: linked-scrolling#7.3
    @Test("linked-scrolling#7.3: a user's vertical scroll is reported while linked")
    func userScrollReported() async {
        let r = rig(dLines(300)); defer { r.close() }
        r.scroll.isLinked = true
        r.userScroll(toY: 500)
        let ok = await dWait { !r.scroll.reports.isEmpty }
        #expect(ok, "clause 7.3: expected a report after the user scrolled")
        let line = await r.editor.currentLine()
        #expect(r.scroll.reports.last?.pane == .source && abs((r.scroll.reports.last?.line ?? -1) - line) < 0.05,
                "clause 7.3: expected a report of the current line \(line) for .source, got \(r.scroll.reports)")
    }

    // clear-clause: linked-scrolling#7.3
    @Test("linked-scrolling#7.3: nothing is reported while unlinked")
    func unlinkedNotReported() async {
        let r = rig(dLines(300)); defer { r.close() }
        r.scroll.isLinked = false
        r.userScroll(toY: 500)
        try? await Task.sleep(for: .milliseconds(150))
        #expect(r.scroll.reports.isEmpty, "clause 7.3: while unlinked expected no report, got \(r.scroll.reports)")
    }

    // clear-clause: linked-scrolling#7.3
    @Test("linked-scrolling#7.3: resizes and horizontal scrolling are not reported")
    func resizeAndHorizontalNotReported() async {
        let r = rig(dLines(300)); defer { r.close() }
        r.scroll.isLinked = true
        r.userScroll(toY: 300)
        _ = await dWait { !r.scroll.reports.isEmpty }
        r.scroll.clear()
        r.userScroll(toY: r.scrollY, x: 25)
        r.window.setContentSize(CGSize(width: 500, height: 320))
        r.layout()
        r.window.setContentSize(CGSize(width: 420, height: 240))
        r.layout()
        try? await Task.sleep(for: .milliseconds(200))
        #expect(r.scroll.reports.isEmpty, "clause 7.3: horizontal scrolling and resizes expected no report, got \(r.scroll.reports)")
    }

    // clear-clause: linked-scrolling#4.5
    @Test("linked-scrolling#4.5: text changing from outside while the pane has no focus holds the rendered pane for 500 ms")
    func holdOnOutsideEdit() {
        let r = rig("one\ntwo\nthree"); defer { r.close() }
        #expect(r.window.firstResponder !== r.editor.textView, "test premise: the source pane has no keyboard focus")
        r.editor.update(text: "one\ntwo\nthree\nfour", settings: r.settings)
        #expect(r.scroll.holds.count >= 1 && r.scroll.holds.allSatisfy { $0.pane == .rendered && $0.duration == .milliseconds(500) },
                "clause 4.5: expected hold(leader: .rendered, for: 500 ms), got \(r.scroll.holds)")
        #expect(SourcePaneLayout.renderedLeadAfterOutsideEdit == .milliseconds(500), "clause 4.5: SourcePaneLayout.renderedLeadAfterOutsideEdit expected 500 ms")
    }

    // clear-clause: linked-scrolling#4.5
    @Test("linked-scrolling#4.5: no hold when the user types in the source pane")
    func noHoldWhenTyping() async {
        let r = rig("one\ntwo\nthree", focused: true); defer { r.close() }
        #expect(r.window.firstResponder === r.editor.textView, "test premise: the source pane has keyboard focus")
        r.editor.textView.insertText("x", replacementRange: NSRange(location: 0, length: 0))
        try? await Task.sleep(for: .milliseconds(100))
        #expect(r.scroll.holds.isEmpty, "clause 4.5: typing in the source pane expected no hold, got \(r.scroll.holds)")
        #expect(r.log.texts.last == "xone\ntwo\nthree", "test premise: the typed text was reported, got \(r.log.texts)")
    }

    // clear-clause: linked-scrolling#4.5
    @Test("linked-scrolling#4.5: an update that leaves the text as it is holds nothing")
    func noHoldWithoutChange() {
        let r = rig("one\ntwo"); defer { r.close() }
        r.editor.update(text: "one\ntwo", settings: r.settings)
        #expect(r.scroll.holds.isEmpty, "clause 4.5: unchanged text expected no hold, got \(r.scroll.holds)")
    }
}
