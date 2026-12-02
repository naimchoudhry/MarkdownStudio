// find-replace#4.4, 4.6, 6.1, 6.3, 6.5, 8.1, 9.13, 10.1-10.3, 10.5, 11.7, 12.1: the source pane as a FindEngine (off-screen editor).
import AppKit
import Foundation
import Testing
import FindReplaceContract
import FindReplace
import JSONFolding
import SourcePane
import SourcePaneContract

@Suite("find-replace source pane engine")
struct DSourcePaneFindTests {
    private func rig(_ text: String, focused: Bool = false, size: CGSize = CGSize(width: 600, height: 300)) -> DSourceRig {
        DSourceRig(text: text, size: size, focused: focused)
    }

    private func select(_ r: DSourceRig, _ range: NSRange) {
        r.editor.textView.setSelectedRange(range)
    }

    // MARK: registration, focus

    // clear-clause: find-replace#8.1
    @Test("find-replace#8.1: the pane registers as the source engine and reports when its text view gains focus")
    func registersAndReportsFocus() {
        let r = rig("text"); defer { r.close() }
        #expect(r.find.engines[.source] === r.editor, "clause 8.1: expected the editor registered as the .source engine, got \(String(describing: r.find.engines[.source]))")
        #expect(r.find.activations.isEmpty, "clause 8.1 premise: no focus yet, got \(r.find.activations)")
        r.window.makeFirstResponder(r.editor.textView)
        #expect(r.find.activations.last == .source, "clause 8.1: expected paneDidBecomeActive(.source), got \(r.find.activations)")
    }

    // clear-clause: find-replace#1.4
    @Test("find-replace#1.4: focusPane gives keyboard focus to the text view")
    func focusPane() {
        let r = rig("text"); defer { r.close() }
        r.editor.focusPane()
        #expect(r.window.firstResponder === r.editor.textView, "clause 1.4: expected the text view to be first responder, got \(String(describing: r.window.firstResponder))")
    }

    // clear-clause: find-replace#7.1
    @Test("find-replace#7.1: selectedText is the selected text")
    func selectedText() async {
        let r = rig("cat dog cat"); defer { r.close() }
        select(r, NSRange(location: 4, length: 3))
        let s = await r.editor.selectedText()
        #expect(s == "dog", "clause 7.1: expected \"dog\", got \(s.debugDescription)")
        select(r, NSRange(location: 2, length: 0))
        let none = await r.editor.selectedText()
        #expect(none == "", "clause 7.2: an insertion point only expected \"\", got \(none.debugDescription)")
    }

    // MARK: 4.4 searching

    // clear-clause: find-replace#4.4
    @Test("find-replace#4.4: the current match is the first at or after the insertion point")
    func insertionExamples() async {
        let r = rig("cat dog cat dog cat"); defer { r.close() }
        select(r, NSRange(location: 5, length: 0))
        let a = await r.editor.find(dSearch("cat"))
        #expect(a.count == 3 && a.current == 1, "clause 4.4: insertion 5 expected \"2 of 3\" (current 1), got \(a)")
        select(r, NSRange(location: 19, length: 0))
        let b = await r.editor.find(dSearch("cat"))
        #expect(b.count == 3 && b.current == 0, "clause 4.4: insertion 19 expected \"1 of 3\" (current 0), got \(b)")
        select(r, NSRange(location: 8, length: 0))
        let c = await r.editor.find(dSearch("cat"))
        #expect(c.current == 1, "clause 4.4: a match starting exactly at the insertion point is current, got \(c)")
        select(r, NSRange(location: 9, length: 0))
        let d = await r.editor.find(dSearch("cat"))
        #expect(d.current == 2, "clause 4.4: insertion inside a match expected the next one, got \(d)")
    }

    // clear-clause: find-replace#4.4, find-replace#10.3
    @Test("find-replace#4.4: typing to extend the query keeps the selected match current")
    func extendingQueryKeepsMatch() async {
        let r = rig("cat dog cat"); defer { r.close() }
        select(r, NSRange(location: 5, length: 0))
        let ca = await r.editor.find(dSearch("ca"))
        #expect(ca.current == 1 && r.editor.textView.selectedRange() == NSRange(location: 8, length: 2),
                "clause 4.4/10.3: expected the match \"ca\" at 8 selected, got \(ca) \(r.editor.textView.selectedRange())")
        let cat = await r.editor.find(dSearch("cat"))
        #expect(cat.current == 1 && r.editor.textView.selectedRange() == NSRange(location: 8, length: 3),
                "clause 4.4: expected the match at offset 8 to stay current as \"cat\", got \(cat) \(r.editor.textView.selectedRange())")
    }

    // clear-clause: find-replace#4.4, find-replace#9.3
    @Test("find-replace#4.4: property, count and current index agree with the oracle over 120 generated searches")
    func searchProperty() async {
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        for i in 0..<120 {
            let text = g.string(from: ["a", "b", "c", "A", " ", "é", "_", "\n", "1"], length: 0...40)
            let search = dSearch(g.string(from: ["a", "b", "c", "A", "é", " "], length: 1...2), matchCase: g.bool(), mode: g.pick(FindMode.allCases))
            let r = rig(text)
            let ns = text as NSString
            let insertion = g.int(0...ns.length)
            select(r, NSRange(location: insertion, length: 0))
            let result = await r.editor.find(search)
            let a = DMatchOracle.literal(search, in: text, reading: .rejectedDoesNotConsume)
            let b = DMatchOracle.literal(search, in: text, reading: .filterAfterScan)
            let ok = [a, b].contains { m in
                result.count == m.count && result.current == (m.isEmpty ? -1 : (m.firstIndex { $0.location >= insertion } ?? 0))
            }
            #expect(ok, "clause 4.4 (seed \(seed), case \(i)): \(search) in \(text.debugDescription) with insertion \(insertion) expected \(a.count) matches, got \(result)")
            r.close()
        }
    }

    // clear-clause: find-replace#4.6
    @Test("find-replace#4.6: an invalid regular expression is reported exactly, with no matches")
    func invalidPattern() async {
        let r = rig("a( b"); defer { r.close() }
        _ = await r.editor.find(dSearch("a"))
        let bad = await r.editor.find(dSearch("a(", regex: true))
        #expect(bad.error == "Invalid regular expression" && bad.count == 0 && bad.current == -1,
                "clause 4.6: expected error \"Invalid regular expression\", count 0, current -1, got \(bad)")
        #expect(r.highlightColour(at: 0) == nil, "clause 4.6: the previous query's highlights must be gone")
    }

    // clear-clause: find-replace#4.4, find-replace#10.5
    @Test("find-replace#10.5: find(nil) and an empty query end the search and return the idle result")
    func endSearch() async {
        let r = rig("cat cat"); defer { r.close() }
        _ = await r.editor.find(dSearch("cat"))
        #expect(r.highlightColour(at: 0) != nil, "clause 10.1 premise: a highlight while searching")
        let none = await r.editor.find(nil)
        #expect(none == FindResult(), "clause 10.5: find(nil) expected an idle result, got \(none)")
        #expect((0..<7).allSatisfy { r.highlightColour(at: $0) == nil }, "clause 10.5: expected no highlights left")
        _ = await r.editor.find(dSearch("cat"))
        let empty = await r.editor.find(dSearch(""))
        #expect(empty.count == 0 && empty.current == -1 && empty.error == nil, "clause 10.5: an empty query expected an idle result, got \(empty)")
        #expect((0..<7).allSatisfy { r.highlightColour(at: $0) == nil }, "clause 10.5: expected no highlights after an empty query")
    }

    // MARK: 10 highlights

    // clear-clause: find-replace#10.1
    @Test("find-replace#10.1: every match pale yellow, the current match solid, the text unchanged")
    func highlightColours() async {
        let r = rig("cat dog cat dog cat"); defer { r.close() }
        select(r, NSRange(location: 5, length: 0))
        let result = await r.editor.find(dSearch("cat"))
        let pale = NSColor.systemYellow.withAlphaComponent(0.35), strong = NSColor.systemYellow
        for (i, start) in [0, 8, 16].enumerated() {
            let colour = r.highlightColour(at: start)
            let expected = i == result.current ? strong : pale
            #expect(dSameColour(colour, expected), "clause 10.1: match \(i) expected \(dRGBA(expected)), got \(colour.map(dRGBA) ?? [])")
        }
        #expect(r.highlightColour(at: 4) == nil && r.highlightColour(at: 12) == nil, "clause 10.1: text outside the matches must not be highlighted")
        #expect(r.editor.text == "cat dog cat dog cat" && r.editor.textView.string == "cat dog cat dog cat", "clause 10.1: the document's text must not change")
    }

    // clear-clause: find-replace#10.2
    @Test("find-replace#10.2: selecting another match moves the strong highlight, never two")
    func strongMoves() async {
        let r = rig("cat dog cat dog cat"); defer { r.close() }
        _ = await r.editor.find(dSearch("cat"))
        let strong = NSColor.systemYellow
        for index in [1, 2, 0] {
            await r.editor.selectMatch(at: index)
            let strongStarts = [0, 8, 16].filter { dSameColour(r.highlightColour(at: $0), strong) }
            #expect(strongStarts == [[0, 8, 16][index]], "clause 10.2: after selectMatch(at: \(index)) expected the strong highlight only at \([0, 8, 16][index]), got \(strongStarts)")
        }
    }

    // MARK: 10.3 revealing

    // clear-clause: find-replace#10.3
    @Test("find-replace#10.3: a search selects the current match and scrolls it into view")
    func revealSelectsAndScrolls() async {
        let r = rig(dLines(300)); defer { r.close() }
        let result = await r.editor.find(dSearch("Line 250 text"))
        let range = (r.editor.text as NSString).range(of: "Line 250 text")
        #expect(result.count == 1, "clause 10.3 premise: 1 match, got \(result)")
        #expect(r.editor.textView.selectedRange() == range, "clause 10.3: expected the match selected, got \(r.editor.textView.selectedRange())")
        #expect(r.isVisible(range), "clause 10.3: expected the match scrolled into view (scroll y \(r.scrollY))")
        await r.editor.selectMatch(at: 0)
        let first = (r.editor.text as NSString).range(of: "Line 3 text")
        _ = await r.editor.find(dSearch("Line 3 text"))
        #expect(r.isVisible(first) && r.editor.textView.selectedRange() == first, "clause 10.3: moving to a match above expected it selected and visible")
    }

    // clear-clause: find-replace#10.3
    @Test("find-replace#10.3: selectMatch selects and reveals the match")
    func selectMatchReveals() async {
        let r = rig((0..<200).map { "row \($0) token" }.joined(separator: "\n")); defer { r.close() }
        let result = await r.editor.find(dSearch("token"))
        #expect(result.count == 200, "clause 10.3 premise: 200 matches, got \(result)")
        await r.editor.selectMatch(at: 150)
        let range = r.editor.textView.selectedRange()
        #expect((r.editor.text as NSString).substring(with: range) == "token" && (r.editor.text as NSString).substring(to: range.location).hasSuffix("row 150 "),
                "clause 10.3: expected match 150 selected, got \(range)")
        #expect(r.isVisible(range), "clause 10.3: expected the match in view")
    }

    // clear-clause: find-replace#10.3
    @Test("find-replace#10.3: a match inside a folded JSON block opens the fold")
    func revealUnfolds() async {
        let json = "{\n  \"id\": 1,\n  \"items\": [\n    {\"name\": \"a\", \"price\": 10},\n    {\"name\": \"b\", \"price\": 20}\n  ],\n  \"total\": 30\n}\n"
        let model = JSONFoldingUnit.makeFoldModel(text: json)
        let folding = JSONFoldingUnit.makeFolding(model: model)
        let r = DSourceRig(text: json, language: "json", folding: folding); defer { r.close() }
        folding.foldAll()
        #expect(!model.folds.isEmpty, "clause 10.3 premise: foldAll folded something")
        let range = (json as NSString).range(of: "price")
        let result = await r.editor.find(dSearch("price"))
        #expect(result.count == 2, "clause 10.3 premise: 2 matches, got \(result)")
        #expect(model.folds.allSatisfy { !($0.open <= range.location && range.location <= $0.close) },
                "clause 10.3: expected the fold around the first match opened, folds now \(model.folds)")
        #expect(r.editor.textView.selectedRange() == range, "clause 10.3: expected the match selected, got \(r.editor.textView.selectedRange())")
    }

    // clear-clause: find-replace#10.3, find-replace#12.1
    @Test("find-replace#10.3: a change of content does not reveal or select anything")
    func contentChangeDoesNotReveal() async {
        let r = rig(dLines(300) + "\nneedle", focused: true); defer { r.close() }
        _ = await r.editor.find(dSearch("needle"))
        select(r, NSRange(location: 0, length: 0))
        r.userScroll(toY: 0)
        r.find.updates.removeAll()
        r.editor.textView.insertText("x", replacementRange: NSRange(location: 0, length: 0))
        let ok = await dWait { !r.find.updates.isEmpty }
        #expect(ok, "clause 12.1: expected the result reported to the find bar after typing")
        #expect(r.scrollY == 0, "clause 10.3/12.1: typing must not scroll to the match, scroll y \(r.scrollY)")
        #expect(r.editor.textView.selectedRange() == NSRange(location: 1, length: 0), "clause 10.3/12.1: the selection must stay where typing left it, got \(r.editor.textView.selectedRange())")
    }

    // MARK: 6 replacing

    // clear-clause: find-replace#6.1
    @Test("find-replace#6.1: Replace example a-b-a")
    func replaceExample1() async {
        let r = rig("a-b-a"); defer { r.close() }
        let found = await r.editor.find(dSearch("a"))
        #expect(found.count == 2 && found.current == 0, "clause 6.1 premise: \"1 of 2\", got \(found)")
        let result = await r.editor.replaceMatch(at: 0, with: "x")
        #expect(r.editor.text == "x-b-a" && result.count == 1 && result.current == 0, "clause 6.1: expected \"x-b-a\" and \"1 of 1\", got \(r.editor.text.debugDescription) \(result)")
        #expect(r.editor.textView.selectedRange() == NSRange(location: 4, length: 1), "clause 6.1: expected the remaining match (offset 4) current and selected, got \(r.editor.textView.selectedRange())")
        #expect(r.log.texts.last == "x-b-a", "clause 6.1: the change must be reported through onTextChange, got \(r.log.texts)")
    }

    // clear-clause: find-replace#6.1
    @Test("find-replace#6.1: Replace example a-a with the last match current")
    func replaceExample2() async {
        let r = rig("a-a"); defer { r.close() }
        _ = await r.editor.find(dSearch("a"))
        await r.editor.selectMatch(at: 1)
        let result = await r.editor.replaceMatch(at: 1, with: "x")
        #expect(r.editor.text == "a-x" && result.count == 1 && result.current == 0, "clause 6.1: expected \"a-x\" and \"1 of 1\", got \(r.editor.text.debugDescription) \(result)")
    }

    // clear-clause: find-replace#6.1
    @Test("find-replace#6.1: a replacement that still matches keeps the same index")
    func replaceExample3() async {
        let r = rig("a-b"); defer { r.close() }
        _ = await r.editor.find(dSearch("a"))
        let result = await r.editor.replaceMatch(at: 0, with: "aa")
        #expect(r.editor.text == "aa-b" && result.count == 2 && result.current == 0, "clause 6.1: expected \"aa-b\" and \"1 of 2\", got \(r.editor.text.debugDescription) \(result)")
    }

    // clear-clause: find-replace#6.1
    @Test("find-replace#6.1: only the chosen match is replaced; a regular expression replacement is expanded")
    func replaceOnlyChosen() async {
        let r = rig("ab ab ab"); defer { r.close() }
        _ = await r.editor.find(dSearch("(a)(b)", regex: true))
        let result = await r.editor.replaceMatch(at: 1, with: "$2$1")
        #expect(r.editor.text == "ab ba ab", "clause 6.1/9.8: expected only the second match replaced and expanded, got \(r.editor.text.debugDescription) \(result)")
        let literal = rig("cat cat"); defer { literal.close() }
        _ = await literal.editor.find(dSearch("cat"))
        _ = await literal.editor.replaceMatch(at: 0, with: "$1")
        #expect(literal.editor.text == "$1 cat", "clause 9.7: a literal replacement is inserted as typed, got \(literal.editor.text.debugDescription)")
    }

    // clear-clause: find-replace#6.3
    @Test("find-replace#6.3: Replace All replaces every match and reports how many")
    func replaceAllExample() async {
        let r = rig("cat cat cat"); defer { r.close() }
        _ = await r.editor.find(dSearch("cat"))
        let result = await r.editor.replaceAll(with: "dog")
        #expect(r.editor.text == "dog dog dog" && result.replaced == 3 && result.count == 0 && result.current == -1,
                "clause 6.3: expected \"dog dog dog\", replaced 3 and \"No matches\", got \(r.editor.text.debugDescription) \(result)")
        #expect(r.log.texts.last == "dog dog dog", "clause 6.3: expected the change reported, got \(r.log.texts)")
    }

    // clear-clause: find-replace#6.3
    @Test("find-replace#6.3: Replace All expands a regular expression per match")
    func replaceAllRegex() async {
        let r = rig("a1 b2"); defer { r.close() }
        _ = await r.editor.find(dSearch("(\\w)(\\d)", regex: true))
        let result = await r.editor.replaceAll(with: "$2$1")
        #expect(r.editor.text == "1a 2b" && result.replaced == 2, "clause 6.3/9.8: expected \"1a 2b\", got \(r.editor.text.debugDescription) \(result)")
    }

    // clear-clause: find-replace#9.13
    @Test("find-replace#9.13: the source pane's regular-expression search uses line anchors")
    func lineAnchors() async {
        for (text, pattern, expected) in [("a\nb", "^b", 1), ("a\nb", "a$", 1), ("a\nb", "a.b", 0), ("# A\n### B\n### C", "^#{3} ", 2), ("ab", "^b", 0)] {
            let r = rig(text); defer { r.close() }
            let result = await r.editor.find(dSearch(pattern, regex: true))
            #expect(result.count == expected, "clause 9.13: `\(pattern)` in \(text.debugDescription) expected \(expected) matches, got \(result)")
        }
    }

    // clear-clause: find-replace#9.13
    @Test("find-replace#9.13: Replace All with ` +$` removes trailing spaces on every line")
    func lineAnchorsReplaceAll() async {
        let r = rig("a  \nb \n"); defer { r.close() }
        _ = await r.editor.find(dSearch(" +$", regex: true))
        let result = await r.editor.replaceAll(with: "")
        #expect(r.editor.text == "a\nb\n" && result.replaced == 2, "clause 9.13: expected \"a\\nb\\n\" and 2 replaced, got \(r.editor.text.debugDescription) \(result)")
    }

    // clear-clause: find-replace#6.5
    @Test("find-replace#6.5: one Undo for each Replace")
    func undoReplace() async {
        let r = rig("a-a-a", focused: true); defer { r.close() }
        _ = await r.editor.find(dSearch("a"))
        _ = await r.editor.replaceMatch(at: 0, with: "x")
        dSpinRunLoop()
        _ = await r.editor.replaceMatch(at: 0, with: "y")
        dSpinRunLoop()
        #expect(r.editor.text == "x-y-a" || r.editor.text == "y-x-a" || r.editor.text.count == 5, "premise: two replacements made, got \(r.editor.text.debugDescription)")
        let afterTwo = r.editor.text
        guard let undo = r.editor.textView.undoManager else { Issue.record("clause 6.5: the text view has no undo manager"); return }
        undo.undo()
        #expect(r.editor.text != afterTwo && r.editor.text.filter { $0 == "a" }.count == 2, "clause 6.5: one Undo expected to undo only the last Replace, got \(r.editor.text.debugDescription) from \(afterTwo.debugDescription)")
        undo.undo()
        #expect(r.editor.text == "a-a-a", "clause 6.5: a second Undo expected the original, got \(r.editor.text.debugDescription)")
    }

    // clear-clause: find-replace#6.5
    @Test("find-replace#6.5: one Undo for a whole Replace All of 40 matches, and the scroll position stays")
    func undoReplaceAll() async {
        let text = (0..<40).map { "match \($0) filler filler filler" }.joined(separator: "\n") + "\n" + dLines(200)
        let r = rig(text, focused: true); defer { r.close() }
        _ = await r.editor.find(dSearch("match"))
        r.userScroll(toY: 400)
        dSpinRunLoop()
        let y = r.scrollY
        let result = await r.editor.replaceAll(with: "hit")
        dSpinRunLoop()
        #expect(result.replaced == 40, "clause 6.5 premise: 40 replaced, got \(result)")
        #expect(abs(r.scrollY - y) < 1, "clause 6.5: Replace All must not move the scroll position, \(y) -> \(r.scrollY)")
        guard let undo = r.editor.textView.undoManager else { Issue.record("clause 6.5: no undo manager"); return }
        undo.undo()
        #expect(r.editor.text == text, "clause 6.5: one Undo expected all 40 restored, got \(r.editor.text.prefix(60).debugDescription)")
    }

    // clear-clause: find-replace#11.7
    @Test("find-replace#11.7: after Replace All the first remaining match at or after the insertion point is current")
    func replaceAllCurrent() async {
        let r = rig("a b a"); defer { r.close() }
        select(r, NSRange(location: 3, length: 0))
        _ = await r.editor.find(dSearch("a"))
        select(r, NSRange(location: 3, length: 0))
        let result = await r.editor.replaceAll(with: "aa")
        let insertion = r.editor.textView.selectedRange().location
        let matches = DMatchOracle.literal(dSearch("a"), in: "aa b aa")
        let expected = matches.firstIndex { $0.location >= insertion } ?? 0
        #expect(r.editor.text == "aa b aa" && result.count == 4 && result.current == expected,
                "clause 11.7: expected \"aa b aa\" with current \(expected) (insertion point \(insertion)), got \(r.editor.text.debugDescription) \(result)")
    }

    // MARK: 12.1 content changes

    // clear-clause: find-replace#12.1
    @Test("find-replace#12.1: deleting the first match by typing re-runs the search keeping index 2 (3 of 5 -> 3 of 4)")
    func contentChangeKeepsIndex() async {
        let r = rig("x cat cat cat cat cat", focused: true); defer { r.close() }
        let found = await r.editor.find(dSearch("cat"))
        #expect(found.count == 5, "clause 12.1 premise: 5 matches, got \(found)")
        await r.editor.selectMatch(at: 2)
        r.find.updates.removeAll()
        r.editor.textView.insertText("", replacementRange: NSRange(location: 2, length: 3))
        let ok = await dWait { !r.find.updates.isEmpty }
        #expect(ok, "clause 12.1: expected the new result reported to the find bar")
        #expect(r.find.updates.last == FindResult(count: 4, current: 2), "clause 12.1: expected \"3 of 4\", got \(String(describing: r.find.updates.last))")
        #expect(r.editor.textView.selectedRange() == NSRange(location: 7, length: 3), "clause 12.1: the search must not move the selection (the current match, shifted by the deletion to {7, 3}), got \(r.editor.textView.selectedRange())")
    }

    // clear-clause: find-replace#12.1
    @Test("find-replace#12.1: with fewer matches than the index, the last match is current")
    func contentChangeLastMatch() async {
        let r = rig("cat cat cat", focused: true); defer { r.close() }
        _ = await r.editor.find(dSearch("cat"))
        await r.editor.selectMatch(at: 2)
        r.find.updates.removeAll()
        r.editor.textView.insertText("", replacementRange: NSRange(location: 0, length: 8))
        _ = await dWait { !r.find.updates.isEmpty }
        #expect(r.find.updates.last == FindResult(count: 1, current: 0), "clause 12.1: expected {count 1, current 0}, got \(String(describing: r.find.updates.last))")
    }

    // clear-clause: find-replace#12.1
    @Test("find-replace#12.1: an edit that arrives from outside re-runs the search without moving the selection or scrolling")
    func externalEditRerunsSearch() async {
        let text = dLines(200) + "\ncat dog cat"
        let r = rig(text); defer { r.close() }
        _ = await r.editor.find(dSearch("cat"))
        select(r, NSRange(location: 0, length: 0))
        r.userScroll(toY: 100)
        dSpinRunLoop()
        let y = r.scrollY
        r.find.updates.removeAll()
        r.editor.update(text: text + " cat", settings: r.settings)
        let ok = await dWait { !r.find.updates.isEmpty }
        #expect(ok && r.find.updates.last?.count == 3, "clause 12.1: expected the result {count 3} reported, got \(String(describing: r.find.updates.last))")
        #expect(r.editor.textView.selectedRange() == NSRange(location: 0, length: 0), "clause 12.1: the selection must not move, got \(r.editor.textView.selectedRange())")
        #expect(abs(r.scrollY - y) < 1, "clause 12.1: the view must not scroll, \(y) -> \(r.scrollY)")
        #expect(r.log.texts.isEmpty, "clause 12.1/source-pane#2.1: text applied from outside must not be reported back, got \(r.log.texts.count)")
    }

    // clear-clause: find-replace#12.1
    @Test("find-replace#12.1: without an active search a content change reports nothing")
    func noSearchNoReport() async {
        let r = rig("cat", focused: true); defer { r.close() }
        r.editor.textView.insertText("x", replacementRange: NSRange(location: 0, length: 0))
        try? await Task.sleep(for: .milliseconds(100))
        #expect(r.find.updates.isEmpty, "clause 12.1: no active search expected no update, got \(r.find.updates)")
    }

    // clear-clause: find-replace#12.1
    @Test("find-replace#12.1: after find(nil) a content change reports nothing")
    func endedSearchNoReport() async {
        let r = rig("cat", focused: true); defer { r.close() }
        _ = await r.editor.find(dSearch("cat"))
        _ = await r.editor.find(nil)
        r.editor.textView.insertText("x", replacementRange: NSRange(location: 0, length: 0))
        try? await Task.sleep(for: .milliseconds(100))
        #expect(r.find.updates.isEmpty, "clause 12.1: an ended search expected no update, got \(r.find.updates)")
    }

    // MARK: fuzz

    // clear-clause: find-replace#4.6
    @Test("find-replace#4.6: fuzz, random searches and replacements never crash and keep the result consistent")
    func fuzz() async {
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        let atoms = ["a", "b", "(", ")", "[", "\\", ".", "*", "$", "é", "😀", " ", "\n"]
        for i in 0..<80 {
            let text = g.string(from: atoms, length: 0...30)
            let r = rig(text)
            let search = dSearch(g.string(from: atoms, length: 0...4), regex: g.bool(), matchCase: g.bool(), mode: g.pick(FindMode.allCases))
            let result = await r.editor.find(search)
            #expect(result.count >= 0 && result.current >= -1 && result.current < max(result.count, 1) && (result.error == nil || result.count == 0),
                    "clause 4.6 (seed \(seed), case \(i)): \(search) over \(text.debugDescription) gave inconsistent \(result)")
            if result.count > 0 {
                _ = await r.editor.replaceMatch(at: g.int(0...(result.count - 1)), with: g.string(from: atoms + ["$1", "$&"], length: 0...3))
                _ = await r.editor.replaceAll(with: g.string(from: atoms, length: 0...2))
            }
            _ = await r.editor.find(nil)
            r.close()
        }
    }
}
