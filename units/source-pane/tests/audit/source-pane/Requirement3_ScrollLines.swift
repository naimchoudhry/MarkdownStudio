import AppKit
import Testing
import SourcePane
import SourcePaneContract
import LinkedScrollingContract
import FindReplaceContract

// MARK: - 3.1 lineStarts

// clear-clause: source-pane#3.1
@Test("source-pane#3.1: a\\nbc\\n → [0, 2, 5]; empty → [0]")
func lineStartsExamples() {
    #expect(SourcePaneUnit.lineStarts(in: "a\nbc\n") == [0, 2, 5], "clause 3.1: expected [0, 2, 5], got \(SourcePaneUnit.lineStarts(in: "a\nbc\n"))")
    #expect(SourcePaneUnit.lineStarts(in: "") == [0], "clause 3.1: expected [0] for empty, got \(SourcePaneUnit.lineStarts(in: ""))")
}

// clear-clause: source-pane#3.1
@Test("source-pane#3.1: CR LF counts once, CR alone doesn't start a line")
func lineStartsCarriageReturn() {
    #expect(SourcePaneUnit.lineStarts(in: "a\r\nb") == [0, 3], "clause 3.1: expected [0, 3] for a CR LF b, got \(SourcePaneUnit.lineStarts(in: "a\r\nb"))")
    #expect(SourcePaneUnit.lineStarts(in: "a\rb") == [0], "clause 3.1: expected [0] for a CR b, got \(SourcePaneUnit.lineStarts(in: "a\rb"))")
}

// clear-clause: source-pane#3.1
@Test("source-pane#3.1: U+2028, U+0085 and U+000D alone are not line breaks")
func lineStartsOtherSeparators() {
    for sep in ["\u{2028}", "\u{2029}", "\u{85}", "\r", "\u{0B}", "\u{0C}"] {
        let text = "a\(sep)b\(sep)c"
        #expect(SourcePaneUnit.lineStarts(in: text) == [0], "clause 3.1: expected [0] for text separated by U+\(String(sep.unicodeScalars.first!.value, radix: 16)), got \(SourcePaneUnit.lineStarts(in: text))")
    }
}

// clear-clause: source-pane#3.1
@Test("source-pane#3.1: a text ending in a line feed has an empty last line; offsets are UTF-16 units")
func lineStartsEmptyLastLineAndUTF16() {
    #expect(SourcePaneUnit.lineStarts(in: "\n") == [0, 1], "clause 3.1: expected [0, 1], got \(SourcePaneUnit.lineStarts(in: "\n"))")
    #expect(SourcePaneUnit.lineStarts(in: "😀\nx\n\n") == [0, 3, 5, 6], "clause 3.1: expected [0, 3, 5, 6], got \(SourcePaneUnit.lineStarts(in: "😀\nx\n\n"))")
}

// clear-clause: source-pane#3.1
@Test("source-pane#3.1: property: lineStarts agrees with the oracle on 300 random texts")
func lineStartsMatchOracle() {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    for _ in 0..<300 {
        let text = randomText(&rng, maxLength: 30)
        #expect(SourcePaneUnit.lineStarts(in: text) == oracleLineStarts(text), "clause 3.1: expected \(oracleLineStarts(text)) for \(text.debugDescription), got \(SourcePaneUnit.lineStarts(in: text)) (CLEAR_SEED=\(seed))")
    }
}

// MARK: - 3.2 line(atCharacter:)

// clear-clause: source-pane#3.2
@Test("source-pane#3.2: starts [0, 2, 5]: offsets 0, 1, 2, 5, 99 → lines 0, 0, 1, 2, 2")
func lineAtCharacterExamples() {
    let starts = [0, 2, 5]
    for (offset, line) in [(0, 0), (1, 0), (2, 1), (5, 2), (99, 2)] {
        let got = SourcePaneUnit.line(atCharacter: offset, lineStarts: starts)
        #expect(got == line, "clause 3.2: expected line \(line) for offset \(offset), got \(got)")
    }
}

// clear-clause: source-pane#3.2
@Test("source-pane#3.2: never a negative line or a line past the last one")
func lineAtCharacterBounds() {
    let starts = [0, 2, 5]
    for offset in [-1000, -1, Int.min, 6, 1_000_000, Int.max] {
        let got = SourcePaneUnit.line(atCharacter: offset, lineStarts: starts)
        #expect(got >= 0 && got <= 2, "clause 3.2: expected a line within 0...2 for offset \(offset), got \(got)")
    }
    #expect(SourcePaneUnit.line(atCharacter: 3, lineStarts: [0]) == 0, "clause 3.2: expected line 0 for a single line")
}

// clear-clause: source-pane#3.2
@Test("source-pane#3.2: property: agrees with the oracle for 300 random texts and offsets")
func lineAtCharacterMatchesOracle() {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    for _ in 0..<300 {
        let text = randomText(&rng, maxLength: 30)
        let starts = SourcePaneUnit.lineStarts(in: text)
        let index = Int.random(in: -3...(text.utf16.count + 5), using: &rng)
        let got = SourcePaneUnit.line(atCharacter: index, lineStarts: starts)
        #expect(got == oracleLine(atCharacter: index, lineStarts: starts), "clause 3.2: expected \(oracleLine(atCharacter: index, lineStarts: starts)) for offset \(index) in \(starts), got \(got) (CLEAR_SEED=\(seed))")
    }
}

// MARK: - Layout helpers for 3.3 to 3.5

/// The y of the top of source line `line` in text-view coordinates, from the layout manager (an oracle for 3.3).
@MainActor
private func lineExtent(_ h: PaneHarness, line: Int) -> (top: CGFloat, bottom: CGFloat) {
    let lm = h.textView.layoutManager!
    let text = h.editor.text as NSString
    let starts = oracleLineStarts(h.editor.text)
    let start = starts[line]
    let end = line + 1 < starts.count ? starts[line + 1] - 1 : text.length
    lm.ensureLayout(forCharacterRange: NSRange(location: start, length: max(end - start, 0) + (line + 1 < starts.count ? 1 : 0)))
    let firstGlyph = lm.glyphIndexForCharacter(at: min(start, max(text.length - 1, 0)))
    let lastChar = max(min(end, text.length) - 1, start)
    let lastGlyph = lm.glyphIndexForCharacter(at: min(lastChar, max(text.length - 1, 0)))
    let a = lm.lineFragmentRect(forGlyphAt: firstGlyph, effectiveRange: nil)
    let b = lm.lineFragmentRect(forGlyphAt: lastGlyph, effectiveRange: nil)
    let oy = h.textView.textContainerOrigin.y
    return (oy + a.minY, oy + b.maxY)
}

@MainActor
private func oracleCurrentLine(_ h: PaneHarness) -> Double {
    let text = h.editor.text
    let starts = oracleLineStarts(text)
    if text.isEmpty { return 0 }
    let edge = h.textView.visibleRect.minY
    for line in 0..<starts.count {
        let e = lineExtent(h, line: line)
        if line == 0 && edge <= e.top { return 0 }
        if edge >= e.top && edge < e.bottom { return Double(line) + Double((edge - e.top) / (e.bottom - e.top)) }
    }
    return Double(starts.count - 1)
}

// MARK: - 3.3 currentLine

// clear-clause: source-pane#3.3
@Test("source-pane#3.3: 100 one-row lines, top edge halfway through line 12 → 12.5")
func currentLineHalfwayThrough12() async {
    let h = PaneHarness(text: numberedLines(100), size: NSSize(width: 600, height: 300))
    let e = lineExtent(h, line: 12)
    h.scrollUser(toY: (e.top + e.bottom) / 2)
    let got = await h.editor.currentLine()
    #expect(abs(got - 12.5) < 0.02, "clause 3.3: expected 12.5, got \(got)")
}

// clear-clause: source-pane#3.3
@Test("source-pane#3.3: a line wrapped into 4 rows, top edge at the start of its third row → 4.5, not a row count")
func currentLineWrapped() async {
    var long = "w0"
    var h = PaneHarness(text: "", size: NSSize(width: 220, height: 300))
    var n = 1
    // Grow line 4 until it takes exactly four rows.
    while n < 400 {
        long += " w\(n)"
        n += 1
        h = PaneHarness(text: "a\nb\nc\nd\n\(long)\nf\ng\nh", size: NSSize(width: 220, height: 300))
        let e = lineExtent(h, line: 4)
        let rowHeight = h.textView.layoutManager!.lineFragmentRect(forGlyphAt: 0, effectiveRange: nil).height
        let rows = Int(((e.bottom - e.top) / rowHeight).rounded())
        if rows == 4 { break }
        if rows > 4 { break }
    }
    let e = lineExtent(h, line: 4)
    let rowHeight = h.textView.layoutManager!.lineFragmentRect(forGlyphAt: 0, effectiveRange: nil).height
    let rows = Int(((e.bottom - e.top) / rowHeight).rounded())
    #expect(rows == 4, "test set-up: expected a line of 4 rows, got \(rows)")
    h.scrollUser(toY: e.top + 2 * rowHeight)
    let got = await h.editor.currentLine()
    #expect(abs(got - 4.5) < 0.02, "clause 3.3: expected 4.5 with 4 rows and the edge at the third, got \(got)")
}

// clear-clause: source-pane#3.3
@Test("source-pane#3.3: scrolled to the top, within the 16 pt inset, or empty text → 0")
func currentLineAtTop() async {
    let h = PaneHarness(text: numberedLines(100))
    h.scrollUser(toY: 0)
    let atTop = await h.editor.currentLine()
    #expect(atTop == 0, "clause 3.3: expected 0 at the top, got \(atTop)")
    h.scrollUser(toY: 8)
    let inInset = await h.editor.currentLine()
    #expect(inInset == 0, "clause 3.3: expected 0 with the edge inside the top inset, got \(inInset)")
    let empty = PaneHarness(text: "")
    let emptyLine = await empty.editor.currentLine()
    #expect(emptyLine == 0, "clause 3.3: expected 0 for empty text, got \(emptyLine)")
}

// clear-clause: source-pane#3.3
@Test("source-pane#3.3: property: at 100 random scroll positions, with long wrapped lines, currentLine agrees with the layout oracle and its fraction is within 0 to 1")
func currentLineMatchesOracle() async {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    var rows: [String] = []
    for i in 0..<120 {
        let words = Int.random(in: 0...30, using: &rng)
        rows.append((0..<words).map { _ in "word\(Int.random(in: 0...99, using: &rng))" }.joined(separator: " ") + (i % 7 == 0 ? "" : ""))
    }
    let h = PaneHarness(text: rows.joined(separator: "\n"), size: NSSize(width: 300, height: 250))
    var previous: Double = -1
    var ys: [CGFloat] = []
    for _ in 0..<100 { ys.append(CGFloat.random(in: 0...h.maxScrollY, using: &rng)) }
    ys.sort()
    for y in ys {
        h.scrollUser(toY: y)
        let got = await h.editor.currentLine()
        let want = oracleCurrentLine(h)
        #expect(abs(got - want) < 0.03, "clause 3.3: expected \(want) at offset \(y), got \(got) (CLEAR_SEED=\(seed))")
        #expect(got >= previous - 0.0001, "clause 3.3: expected the line to grow with the offset, \(previous) then \(got) (CLEAR_SEED=\(seed))")
        #expect(got >= 0 && got <= Double(rows.count), "clause 3.3: expected a value between 0 and \(rows.count), got \(got) (CLEAR_SEED=\(seed))")
        previous = got
    }
}

// MARK: - 3.4 scroll(toLine:)

// clear-clause: source-pane#3.4
@Test("source-pane#3.4: scroll(toLine: 12.5) → currentLine() is 12.5")
func scrollToFractionalLine() async {
    let h = PaneHarness(text: numberedLines(200))
    h.editor.scroll(toLine: 12.5)
    let got = await h.editor.currentLine()
    #expect(abs(got - 12.5) < 0.02, "clause 3.4: expected 12.5, got \(got)")
}

// clear-clause: source-pane#3.4
@Test("source-pane#3.4: a line past the last scrolls to the end, a negative line to the top, NaN is ignored")
func scrollToExtremes() async {
    let h = PaneHarness(text: numberedLines(200))
    h.editor.scroll(toLine: 1e9)
    #expect(abs(h.scrollY - h.maxScrollY) < 0.5, "clause 3.4: expected the end (\(h.maxScrollY)), got \(h.scrollY)")
    h.editor.scroll(toLine: -3)
    #expect(h.scrollY == 0, "clause 3.4: expected the top, got \(h.scrollY)")
    h.editor.scroll(toLine: 30)
    let y = h.scrollY
    h.editor.scroll(toLine: .nan)
    #expect(h.scrollY == y, "clause 3.4: expected NaN to change nothing, got \(y) → \(h.scrollY)")
    h.editor.scroll(toLine: .infinity)
    #expect(h.scrollY == y || abs(h.scrollY - h.maxScrollY) < 0.5, "clause 3.4: expected +∞ to be ignored or to scroll to the end, got \(h.scrollY)")
    h.editor.scroll(toLine: -.infinity)
    #expect(h.scrollY == y || h.scrollY == 0, "clause 3.4: expected −∞ to be ignored or to scroll to the top, got \(h.scrollY)")
}

// clear-clause: source-pane#3.4
@Test("source-pane#3.4: scroll(toLine: 0) after scrolling elsewhere → offset 0, the top inset showing")
func scrollToLineZeroShowsTopInset() async {
    let h = PaneHarness(text: numberedLines(200))
    h.editor.scroll(toLine: 50)
    #expect(h.scrollY > 100, "clause 3.4: expected to be scrolled away from the top first, got \(h.scrollY)")
    h.editor.scroll(toLine: 0)
    #expect(h.scrollY == 0, "clause 3.4: expected offset 0 for scroll(toLine: 0), got \(h.scrollY)")
    h.editor.scroll(toLine: 12.5)
    h.editor.scroll(toLine: 0.0)
    #expect(h.scrollY == 0, "clause 3.4: expected offset 0 for scroll(toLine: 0) after line 12.5, got \(h.scrollY)")
    let first = h.textView.layoutManager!.lineFragmentRect(forGlyphAt: 0, effectiveRange: nil)
    let gap = h.textView.textContainerOrigin.y + first.minY - h.textView.visibleRect.minY
    #expect(abs(gap - 16) < 0.5, "clause 3.4: expected the 16 pt top inset showing, got \(gap)")
    #expect(abs(await h.editor.currentLine()) < 0.001, "clause 3.4: expected currentLine() 0 at the top, got \(await h.editor.currentLine())")
}

// clear-clause: source-pane#3.4
@Test("source-pane#3.4: a 3-line text in a tall pane stays at the top for scroll(toLine: 2)")
func scrollNothingToScroll() {
    let h = PaneHarness(text: "one\ntwo\nthree", size: NSSize(width: 480, height: 600))
    h.editor.scroll(toLine: 2)
    #expect(h.scrollY == 0, "clause 3.4: expected to stay at the top, got \(h.scrollY)")
}

// clear-clause: source-pane#3.4
@Test("source-pane#3.4: property: for 100 random lines within the scrollable range, scroll then currentLine round-trips; never scrolls past either end")
func scrollRoundTrip() async {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    let h = PaneHarness(text: numberedLines(300))
    h.editor.scroll(toLine: 1e9)
    let maxLine = await h.editor.currentLine()
    for _ in 0..<100 {
        let line = Double.random(in: 0...maxLine, using: &rng)
        h.editor.scroll(toLine: line)
        let got = await h.editor.currentLine()
        #expect(abs(got - line) < 0.03, "clause 3.4: expected \(line) after scroll(toLine:), got \(got) (CLEAR_SEED=\(seed))")
        #expect(h.scrollY >= -0.001 && h.scrollY <= h.maxScrollY + 0.5, "clause 3.4: expected the offset within 0...\(h.maxScrollY), got \(h.scrollY) (CLEAR_SEED=\(seed))")
    }
    for line in [maxLine + 5, 299.9, 5000] {
        h.editor.scroll(toLine: line)
        #expect(h.scrollY <= h.maxScrollY + 0.5, "clause 3.4: expected not to scroll past the end for line \(line), got \(h.scrollY)")
    }
}

// clear-clause: source-pane#3.4
@Test("source-pane#3.4: scrolling doesn't move the selection and isn't reported to the scroll coordinator")
func programmaticScrollIsQuiet() async {
    let h = PaneHarness(text: numberedLines(200), linked: true)
    h.textView.setSelectedRange(NSRange(location: 10, length: 3))
    h.editor.scroll(toLine: 50)
    h.editor.scroll(toLine: 1e9)
    h.editor.scroll(toLine: 0)
    await letThingsHappen()
    #expect(h.textView.selectedRange() == NSRange(location: 10, length: 3), "clause 3.4: expected the selection kept, got \(h.textView.selectedRange())")
    #expect(h.scroll.scrolls.isEmpty, "clause 3.4: expected no report to the coordinator, got \(h.scroll.scrolls)")
}

// MARK: - 3.5 Reporting user scrolling

// clear-clause: source-pane#3.5
@Test("source-pane#3.5: linked, the user scrolls from the top to line 40 → pane(.source, didScrollTo:) of about 40")
func userScrollIsReported() async {
    let h = PaneHarness(text: numberedLines(200), linked: true)
    let e = lineExtent(h, line: 40)
    h.scrollUser(toY: e.top)
    let ok = await waitUntil { !h.scroll.scrolls.isEmpty }
    #expect(ok, "clause 3.5: expected a report")
    let last = h.scroll.scrolls.last
    #expect(last?.pane == .source, "clause 3.5: expected the .source pane, got \(String(describing: last?.pane))")
    #expect(abs((last?.line ?? -1) - 40) < 0.5, "clause 3.5: expected about 40, got \(String(describing: last?.line))")
    #expect(h.scroll.scrolls.allSatisfy { $0.pane == .source }, "clause 3.5: expected every report under .source")
}

// clear-clause: source-pane#3.5
@Test("source-pane#3.5: not reported while scrolling isn't linked")
func unlinkedScrollNotReported() async {
    let h = PaneHarness(text: numberedLines(200), linked: false)
    h.scrollUser(toY: 400)
    await letThingsHappen()
    #expect(h.scroll.scrolls.isEmpty, "clause 3.5: expected no report while unlinked, got \(h.scroll.scrolls)")
}

// clear-clause: source-pane#3.5
@Test("source-pane#3.5: a change of size that doesn't move the top of the visible text isn't reported")
func resizeNotReported() async {
    let h = PaneHarness(text: numberedLines(200), size: NSSize(width: 400, height: 300), linked: true)
    await letThingsHappen()
    h.scroll.scrolls.removeAll()
    h.window.setContentSize(NSSize(width: 700, height: 300))
    h.layout()
    h.window.setContentSize(NSSize(width: 500, height: 420))
    h.layout()
    await letThingsHappen()
    #expect(h.scroll.scrolls.isEmpty, "clause 3.5: expected no report for widening the window, got \(h.scroll.scrolls)")
    h.scrollUser(toY: 300)
    await letThingsHappen()
    h.scroll.scrolls.removeAll()
    h.window.setContentSize(NSSize(width: 800, height: 420))
    h.layout()
    await letThingsHappen()
    #expect(h.scroll.scrolls.isEmpty, "clause 3.5: expected no report for widening a scrolled window with short lines, got \(h.scroll.scrolls)")
}

// clear-clause: source-pane#3.5
@Test("source-pane#3.5: horizontal-only scrolling isn't a vertical scroll and isn't reported")
func horizontalScrollNotReported() async {
    let h = PaneHarness(text: numberedLines(200), linked: true)
    h.clipView.scroll(to: NSPoint(x: 0, y: 0))
    await letThingsHappen()
    #expect(h.scroll.scrolls.isEmpty, "clause 3.5: expected no report when the top of the text didn't move, got \(h.scroll.scrolls)")
}

// MARK: - 3.6 Registration and focus

// clear-clause: source-pane#3.6
@Test("source-pane#3.6: creating the pane registers it as .source with the scroll coordinator and as the .source find engine, never as .rendered")
func registersAtCreation() {
    let h = PaneHarness(text: "x")
    #expect(h.scroll.registrations.count == 1 && h.scroll.registrations.first?.role == .source,
            "clause 3.6: expected one registration as .source, got \(h.scroll.registrations.map(\.role))")
    #expect(h.scroll.registrations.first?.pane === h.editor, "clause 3.6: expected the editor to be the registered pane")
    #expect(h.find.registrations.count == 1 && h.find.registrations.first?.pane == .source,
            "clause 3.6: expected one find registration as .source, got \(h.find.registrations.map(\.pane))")
    #expect(h.find.registrations.first?.engine === h.editor, "clause 3.6: expected the editor to be the registered engine")
    #expect(!h.scroll.registrations.contains { $0.role == .rendered }, "clause 3.6: expected no .rendered registration")
    #expect(!h.find.registrations.contains { $0.pane == .rendered }, "clause 3.6: expected no .rendered find registration")
}

// clear-clause: source-pane#3.6
@Test("source-pane#3.6: the user clicking into the source pane tells the find bar paneDidBecomeActive(.source)")
func focusTellsFindBar() {
    let h = PaneHarness(text: "x")
    #expect(h.find.activePanes.isEmpty, "clause 3.6: expected no activation before focus, got \(h.find.activePanes)")
    h.focus()
    #expect(h.find.activePanes == [.source], "clause 3.6: expected [.source] after focus, got \(h.find.activePanes)")
}

// clear-clause: source-pane#3.6
@Test("source-pane#3.6: the pane doesn't keep a strong reference to the find bar or the scroll coordinator")
func coordinatorsAreHeldWeakly() {
    weak var weakFind: FakeFindCoordinator?
    weak var weakScroll: FakeScrollCoordinator?
    var editor: (any SourceEditorControlling)?
    do {
        let find = FakeFindCoordinator()
        let scroll = FakeScrollCoordinator()
        weakFind = find
        weakScroll = scroll
        let deps = SourcePaneDependencies(findCoordinator: find, scrollCoordinator: scroll, textMatcher: FakeMatcher(), tokenizer: FakeTokenizer())
        editor = SourcePaneUnit.makeSourceEditor(text: "x", settings: SourcePaneSettings(background: .plain), dependencies: deps, onTextChange: { _ in })
    }
    #expect(weakFind == nil, "clause 3.6: expected the find bar to be released while the pane lives")
    #expect(weakScroll == nil, "clause 3.6: expected the scroll coordinator to be released while the pane lives")
    #expect(editor != nil)
}

// clear-clause: source-pane#3.6
@Test("source-pane#3.6: after tearDown the pane lets go of the coordinators and stops reporting scrolling")
func tearDownStopsReporting() async {
    let h = PaneHarness(text: numberedLines(200), linked: true)
    h.editor.tearDown()
    h.scrollUser(toY: 500)
    await letThingsHappen()
    #expect(h.scroll.scrolls.isEmpty, "clause 3.6: expected no report after tearDown, got \(h.scroll.scrolls)")
    h.type("x", replacing: NSRange(location: 0, length: 0))
    await letThingsHappen()
    #expect(h.scroll.holds.isEmpty, "clause 3.6: expected no hold after tearDown, got \(h.scroll.holds)")
}

// MARK: - 3.7 Rendered pane leads after an outside edit

// clear-clause: source-pane#3.7
@Test("source-pane#3.7: a text change while the pane has no focus makes the rendered pane the leader for 500 ms")
func outsideEditHoldsRenderedLead() {
    #expect(SourcePaneLayout.renderedLeadAfterOutsideEdit == .milliseconds(500), "clause 3.7: expected 500 ms, got \(SourcePaneLayout.renderedLeadAfterOutsideEdit)")
    let h = PaneHarness(text: "hello")
    h.blur()
    h.applyOutside("hello there")
    #expect(h.scroll.holds.count == 1 && h.scroll.holds.first?.pane == .rendered && h.scroll.holds.first?.duration == .milliseconds(500),
            "clause 3.7: expected one hold(leader: .rendered, for: 500 ms), got \(h.scroll.holds)")
}

// clear-clause: source-pane#3.7
@Test("source-pane#3.7: Undo done elsewhere (a text change without focus, here an edit in the text storage) holds the lead too")
func unfocusedStorageEditHoldsRenderedLead() {
    let h = PaneHarness(text: "hello")
    h.blur()
    h.type(" world", replacing: NSRange(location: 5, length: 0))
    #expect(h.scroll.holds.contains { $0.pane == .rendered && $0.duration == .milliseconds(500) },
            "clause 3.7: expected a hold for the rendered pane when text changed without focus, got \(h.scroll.holds)")
}

// clear-clause: source-pane#3.7
@Test("source-pane#3.7: the rendered pane doesn't lead while the user types in the source pane itself")
func typingInSourceDoesNotHold() {
    let h = PaneHarness(text: "hello")
    h.focus()
    h.type(" there", replacing: NSRange(location: 5, length: 0))
    h.type("!", replacing: NSRange(location: 11, length: 0))
    h.undo()
    #expect(h.scroll.holds.isEmpty, "clause 3.7: expected no hold while typing in the source pane, got \(h.scroll.holds)")
}

// clear-clause: source-pane#3.7
@Test("source-pane#3.7: an unchanged text makes no hold")
func unchangedTextDoesNotHold() {
    let h = PaneHarness(text: "hello")
    h.blur()
    h.applyOutside("hello")
    #expect(h.scroll.holds.isEmpty, "clause 3.7: expected no hold when the text didn't change, got \(h.scroll.holds)")
}
