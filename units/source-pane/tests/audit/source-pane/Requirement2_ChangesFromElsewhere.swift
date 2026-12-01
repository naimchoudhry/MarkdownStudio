import AppKit
import Testing
import FindReplaceContract
import JSONFoldingContract
import JSONFolding
import SourcePane
import SourcePaneContract
import SyntaxColouringContract

// MARK: - 2.1 Minimal replacement

private func check(_ old: String, _ new: String, _ range: NSRange?, _ replacement: NSRange?, _ line: Int = #line) {
    let r = SourcePaneUnit.minimalReplacement(from: old, to: new)
    if let range, let replacement {
        #expect(r == SourceTextReplacement(range: range, replacementRange: replacement),
                "clause 2.1: expected \(range) by \(replacement) for \(old.debugDescription) → \(new.debugDescription), got \(String(describing: r)) (line \(line))")
    } else {
        #expect(r == nil, "clause 2.1: expected nil for \(old.debugDescription) → \(new.debugDescription), got \(String(describing: r)) (line \(line))")
    }
}

// clear-clause: source-pane#2.1
@Test("source-pane#2.1: Hello world → Hello, world replaces {5, 0} by {5, 1}")
func replacementInsertComma() {
    check("Hello world", "Hello, world", NSRange(location: 5, length: 0), NSRange(location: 5, length: 1))
}

// clear-clause: source-pane#2.1
@Test("source-pane#2.1: aaa → aa replaces {2, 1} by {2, 0} (prefix first)")
func replacementPrefixFirst() {
    check("aaa", "aa", NSRange(location: 2, length: 1), NSRange(location: 2, length: 0))
}

// clear-clause: source-pane#2.1
@Test("source-pane#2.1: equal texts give nil")
func replacementEqualIsNil() {
    check("abc", "abc", nil, nil)
    check("", "", nil, nil)
}

// clear-clause: source-pane#2.1
@Test("source-pane#2.1: empty → x is {0, 0} by {0, 1}, and x → empty is {0, 1} by {0, 0}")
func replacementFromAndToEmpty() {
    check("", "x", NSRange(location: 0, length: 0), NSRange(location: 0, length: 1))
    check("x", "", NSRange(location: 0, length: 1), NSRange(location: 0, length: 0))
}

// clear-clause: source-pane#2.1
@Test("source-pane#2.1: a😀b → a😁b is {2, 1} by {2, 1}, and the pane's text afterwards is exactly a😁b")
func replacementInsideSurrogatePair() {
    check("a😀b", "a😁b", NSRange(location: 2, length: 1), NSRange(location: 2, length: 1))
    let h = PaneHarness(text: "a😀b")
    h.applyOutside("a😁b")
    #expect(h.editor.text == "a😁b", "clause 2.1: expected the pane text a😁b, got \(h.editor.text.debugDescription)")
    #expect(Array(h.editor.text.utf16) == Array("a😁b".utf16), "clause 2.1: expected the exact UTF-16 units of a😁b")
}

// clear-clause: source-pane#2.1
@Test("source-pane#2.1: property: for 500 random pairs the replacement matches the prefix/suffix oracle and rebuilds the new text")
func replacementMatchesOracle() {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    for _ in 0..<500 {
        let old = randomText(&rng, maxLength: 12, alphabet: ["a", "b", "😀", "😁", "\n", "é"])
        var new = old
        switch Int.random(in: 0..<4, using: &rng) {
        case 0: new = randomText(&rng, maxLength: 12, alphabet: ["a", "b", "😀", "😁", "\n", "é"])
        case 1: new = old + randomText(&rng, maxLength: 3, alphabet: ["a", "😁"])
        case 2: new = randomText(&rng, maxLength: 3, alphabet: ["a", "😁"]) + old
        default:
            var u = Array(old.utf16)
            if !u.isEmpty { u[Int.random(in: 0..<u.count, using: &rng)] = UInt16(Int.random(in: 0x61...0x63, using: &rng)) }
            new = String(decoding: u, as: UTF16.self)
        }
        let got = SourcePaneUnit.minimalReplacement(from: old, to: new)
        let want = oracleReplacement(from: old, to: new)
        if let want {
            #expect(got == SourceTextReplacement(range: want.range, replacementRange: want.replacement),
                    "clause 2.1: expected \(want) for \(old.debugDescription) → \(new.debugDescription), got \(String(describing: got)) (CLEAR_SEED=\(seed))")
            if let got {
                let rebuilt = applyReplacement((got.range, got.replacementRange), old: old, new: new)
                #expect(rebuilt == Array(new.utf16), "clause 2.1: expected the replacement to turn \(old.debugDescription) into \(new.debugDescription) (CLEAR_SEED=\(seed))")
            }
        } else {
            #expect(got == nil, "clause 2.1: expected nil for equal texts, got \(String(describing: got)) (CLEAR_SEED=\(seed))")
        }
    }
}

// clear-clause: source-pane#2.1
@Test("source-pane#2.1: the pane applies an outside change as one replacement of the differing range only")
func paneAppliesOnlyTheDifferingRange() {
    let h = PaneHarness(text: "Hello world")
    var edits: [(NSRange, Int)] = []
    let token = NotificationCenter.default.addObserver(forName: NSTextStorage.didProcessEditingNotification, object: h.textView.textStorage, queue: nil) { n in
        let ts = n.object as! NSTextStorage
        if ts.editedMask.contains(.editedCharacters) { edits.append((ts.editedRange, ts.changeInLength)) }
    }
    defer { NotificationCenter.default.removeObserver(token) }
    h.applyOutside("Hello, world")
    #expect(edits.count == 1, "clause 2.1: expected exactly one edit, got \(edits.count)")
    #expect(edits.first?.0 == NSRange(location: 5, length: 1) && edits.first?.1 == 1,
            "clause 2.1: expected one edit of the range {5, 1} changing the length by 1, got \(String(describing: edits.first))")
    #expect(h.editor.text == "Hello, world", "clause 2.1: expected Hello, world, got \(h.editor.text)")
}

// clear-clause: source-pane#2.1
@Test("source-pane#2.1: an outside text equal to the pane's text changes nothing: no edit, no undo step, no report")
func equalTextChangesNothing() {
    let h = PaneHarness(text: "same text")
    h.focus()
    var edits = 0
    let token = NotificationCenter.default.addObserver(forName: NSTextStorage.didProcessEditingNotification, object: h.textView.textStorage, queue: nil) { _ in edits += 1 }
    defer { NotificationCenter.default.removeObserver(token) }
    h.textView.setSelectedRange(NSRange(location: 3, length: 2))
    h.applyOutside("same text")
    h.closeUndoGroup()
    #expect(edits == 0, "clause 2.1: expected no edit, got \(edits)")
    #expect(h.textView.undoManager?.canUndo != true, "clause 2.1: expected no undo step")
    #expect(h.reportedTexts.isEmpty, "clause 2.1: expected no report, got \(h.reportedTexts)")
    #expect(h.textView.selectedRange() == NSRange(location: 3, length: 2), "clause 2.1: expected the selection kept, got \(h.textView.selectedRange())")
}

// MARK: - 2.2 Selection, scroll, undo, no echo

// clear-clause: source-pane#2.2
@Test("source-pane#2.2: selection {13, 4} survives replacing `ello` by `i` as {10, 4}, still `more`")
func selectionAfterChangeBeforeIt() {
    let h = PaneHarness(text: "Hello world, more")
    h.textView.setSelectedRange(NSRange(location: 13, length: 4))
    h.applyOutside("Hi world, more")
    #expect(h.editor.text == "Hi world, more", "clause 2.2: expected Hi world, more, got \(h.editor.text)")
    let sel = h.textView.selectedRange()
    #expect(sel == NSRange(location: 10, length: 4), "clause 2.2: expected the selection {10, 4}, got \(sel)")
    #expect((h.editor.text as NSString).substring(with: sel) == "more", "clause 2.2: expected the selection to still be `more`")
}

// clear-clause: source-pane#2.2
@Test("source-pane#2.2: selection {1, 3} with a change replacing {2, 3} by XY becomes the insertion point 4")
func selectionOverlappingChange() {
    let h = PaneHarness(text: "abcdefg")
    h.textView.setSelectedRange(NSRange(location: 1, length: 3))
    h.applyOutside("abXYfg")
    #expect(h.editor.text == "abXYfg", "clause 2.2: expected abXYfg, got \(h.editor.text)")
    #expect(h.textView.selectedRange() == NSRange(location: 4, length: 0), "clause 2.2: expected the insertion point 4, got \(h.textView.selectedRange())")
}

// clear-clause: source-pane#2.2
@Test("source-pane#2.2: a change entirely after the insertion point doesn't move it, and the pane doesn't scroll")
func changeAfterSelectionKeepsIt() {
    let h = PaneHarness(text: numberedLines(300))
    h.textView.setSelectedRange(NSRange(location: 4, length: 0))
    let before = h.scrollY
    h.applyOutside(h.editor.text + "\nappended at the end")
    #expect(h.textView.selectedRange() == NSRange(location: 4, length: 0), "clause 2.2: expected the insertion point to stay at 4, got \(h.textView.selectedRange())")
    #expect(h.scrollY == before, "clause 2.2: expected no scrolling, got \(before) → \(h.scrollY)")
}

// clear-clause: source-pane#2.2
@Test("source-pane#2.2: a change at the end of a long document leaves the first screen showing, and a scrolled position too")
func scrollIsKept() async {
    let h = PaneHarness(text: numberedLines(400))
    let firstLine = await h.editor.currentLine()
    h.applyOutside(h.editor.text + "\ntail")
    #expect(h.scrollY == 0, "clause 2.2: expected the pane to still show its first screen, got offset \(h.scrollY)")
    let afterLine = await h.editor.currentLine()
    #expect(afterLine == firstLine, "clause 2.2: expected the same top line \(firstLine), got \(afterLine)")
    h.scrollUser(toY: 600)
    let y = h.scrollY
    h.applyOutside(h.editor.text + "\ntail 2")
    #expect(h.scrollY == y, "clause 2.2: expected the scroll offset to stay \(y), got \(h.scrollY)")
}

// clear-clause: source-pane#2.2
@Test("source-pane#2.2: the change is undoable in the pane")
func outsideChangeUndoable() {
    let h = PaneHarness(text: "alpha beta")
    h.focus()
    h.applyOutside("alpha **beta**")
    h.undo()
    #expect(h.editor.text == "alpha beta", "clause 2.2: expected Undo to restore alpha beta, got \(h.editor.text)")
}

// clear-clause: source-pane#2.2
@Test("source-pane#2.2: the change isn't reported back to the document as a new edit")
func outsideChangeNotReportedBack() async {
    let h = PaneHarness(text: "alpha beta")
    h.applyOutside("alpha gamma")
    h.applyOutside("alpha gamma delta")
    h.editor.update(text: "short", settings: h.settings)
    await letThingsHappen()
    #expect(h.reportedTexts.isEmpty, "clause 2.2: expected no report for changes from elsewhere, got \(h.reportedTexts)")
}

// clear-clause: source-pane#2.2
@Test("source-pane#2.2: property: after 100 random outside changes the pane shows exactly the new text, with nothing reported")
func randomOutsideChanges() async {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    let h = PaneHarness(text: "seed text")
    var text = "seed text"
    for _ in 0..<100 {
        // Positions on whole-character boundaries, so no pair is split and the caret can sit where it was put.
        var bounds = [0]
        var offset = 0
        for ch in text { offset += String(ch).utf16.count; bounds.append(offset) }
        let a = bounds.randomElement(using: &rng)!
        let b = bounds.randomElement(using: &rng)!
        let loc = min(a, b), len = max(a, b) - min(a, b)
        let ins = randomText(&rng, maxLength: 4, alphabet: ["a", "b", "\n", "é", "😀"])
        var u = Array(text.utf16)
        u.replaceSubrange(loc..<(loc + len), with: Array(ins.utf16))
        text = String(decoding: u, as: UTF16.self)
        let caret = NSRange(location: bounds.randomElement(using: &rng)!, length: 0)
        h.textView.setSelectedRange(caret)
        let placed = h.textView.selectedRange()
        h.applyOutside(text)
        #expect(Array(h.editor.text.utf16) == Array(text.utf16), "clause 2.1: expected the pane to show \(text.debugDescription), got \(h.editor.text.debugDescription) (CLEAR_SEED=\(seed))")
        if loc > placed.location {
            #expect(h.textView.selectedRange() == placed, "clause 2.2: expected the insertion point to stay at \(placed.location) for a change after it at \(loc), got \(h.textView.selectedRange()) (CLEAR_SEED=\(seed))")
        }
    }
    await letThingsHappen()
    #expect(h.reportedTexts.isEmpty, "clause 2.2: expected no report, got \(h.reportedTexts.count)")
}

// MARK: - 2.3 Handled like the pane's own edits

// clear-clause: source-pane#2.3
@Test("source-pane#2.3: colouring is updated after an outside change")
func outsideChangeRecolours() async {
    let h = PaneHarness(text: "let a", settings: SourcePaneSettings(syntaxLanguage: "swift", background: .plain))
    await h.settleColouring()
    let keyword = h.syntaxKindColour(.keyword)
    #expect(h.editor.syntaxColour(atCharacter: 0) == keyword, "clause 2.3: expected `let` coloured at 0 before the change")
    h.applyOutside("a let")
    await h.settleColouring()
    #expect(h.editor.syntaxColour(atCharacter: 0) == nil, "clause 2.3: expected no colour at 0 after the change, got \(String(describing: h.editor.syntaxColour(atCharacter: 0)))")
    #expect(h.editor.syntaxColour(atCharacter: 2) == keyword, "clause 2.3: expected `let` coloured at 2 after the change")
}

// clear-clause: source-pane#2.3
@Test("source-pane#2.3: an active search runs again: 2 matches for cat, the rendered pane adds a third, the pane reports 3")
func outsideChangeRerunsSearch() async {
    let h = PaneHarness(text: "cat dog cat")
    let first = await h.editor.find(FindSearch(query: "cat", isRegex: false, matchCase: true, mode: .contains))
    #expect(first.count == 2, "clause 2.3: expected 2 matches, got \(first.count)")
    h.find.updates.removeAll()
    h.applyOutside("cat dog cat bird cat")
    let ok = await waitUntil { h.find.updates.last?.count == 3 }
    #expect(ok, "clause 2.3: expected the find bar to be told 3 matches, got \(h.find.updates.map(\.count))")
}

// clear-clause: source-pane#2.3
@Test("source-pane#2.3: JSON folds follow an outside change: the folding is told the minimal range, and then to refresh")
func outsideChangeTellsFolding() {
    let json = "{\n  \"a\": [\n    1\n  ]\n}"
    let folding = FakeFolding()
    let h = PaneHarness(text: json, settings: SourcePaneSettings(syntaxLanguage: "json", background: .plain), folding: folding)
    #expect(folding.isAttached, "clause 2.3: expected folding attached for json")
    let changed = json.replacingOccurrences(of: "1", with: "12")
    h.applyOutside(changed)
    #expect(folding.willChange.last?.range == NSRange(location: (json as NSString).range(of: "1").location + 1, length: 0) && folding.willChange.last?.replacementLength == 1,
            "clause 2.3: expected textWillChange({16, 0}, 1), got \(String(describing: folding.willChange.last))")
    #expect(folding.didChangeCount >= 1, "clause 2.3: expected textDidChange after the change")
}

// clear-clause: source-pane#2.3
@Test("source-pane#2.3: with the real folding, a fold after an outside insertion before it moves with the text")
func outsideChangeMovesRealFolds() {
    let json = "{\n  \"a\": [\n    1\n  ]\n}"
    let model = JSONFoldingUnit.makeFoldModel(text: json)
    let folding = JSONFoldingUnit.makeFolding(model: model)
    let h = PaneHarness(text: json, settings: SourcePaneSettings(syntaxLanguage: "json", background: .plain), folding: folding)
    folding.foldAll()
    let fold = model.folds.first
    #expect(fold != nil, "clause 2.3: expected the inner array folded")
    h.applyOutside("// c\n" + json)
    #expect(model.text == "// c\n" + json, "clause 2.3: expected the model to know the new text, got \(model.text.debugDescription)")
    if let fold {
        #expect(model.folds == [JSONFold(open: fold.open + 5, close: fold.close + 5)], "clause 2.3: expected the fold moved by 5, got \(model.folds)")
    }
}
