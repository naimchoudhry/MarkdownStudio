import AppKit
import SwiftUI
import Testing
import JSONFolding
import JSONFoldingContract

private let inner = JSONBlock(open: 9, close: 26, depth: 1)
private let outer = JSONBlock(open: 0, close: 45, depth: 0)
private let noSelection = NSRange(location: 0, length: 0)

@MainActor
private func display(_ model: any JSONFoldModelling) -> String {
    var out: [UInt16] = []
    let u = Array(model.text.utf16)
    for i in 0..<u.count where !model.isHidden(i) {
        out.append(model.fold(atEllipsis: i) != nil ? 0x2026 : u[i])
    }
    return String(decoding: out, as: UTF16.self)
}

// MARK: - 2.1 Click in the margin

// clear-clause: json-folding#2.1
@Test("json-folding#2.1: T1, the chevron beside line 1 folds (9, 26), and again unfolds it")
func toggleLineOneBlock() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    let marker = model.markers(in: lineRange(1, in: T1)).first
    #expect(marker?.block == inner, "test set-up: expected the chevron beside line 1 to be for (9, 26), got \(String(describing: marker))")
    _ = model.toggle(marker!.block, selection: noSelection)
    #expect(model.folds == [JSONFold(open: 9, close: 26)], "clause 2.1: expected (9, 26) folded, got \(model.folds)")
    _ = model.toggle(marker!.block, selection: noSelection)
    #expect(model.folds.isEmpty, "clause 2.1: expected it unfolded again, got \(model.folds)")
}

// clear-clause: json-folding#2.1
@Test("json-folding#2.1: lines without a chevron have no block to toggle")
func linesWithoutChevron() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    for line in [2, 3, 4, 5, 6] {
        let markers = model.markers(in: lineRange(line, in: T1))
        #expect(markers.isEmpty, "clause 2.1: expected no chevron on line \(line), got \(markers)")
    }
}

// clear-clause: json-folding#2.1
@Test("json-folding#2.1: clicking in the margin beside a line folds or unfolds its block, and does nothing beside other lines", .disabled("BACKLOG: needs a UI scenario test (a mouse click in the margin; the model's toggle is covered above)"))
func marginClick() {}

// MARK: - 2.2 What a fold hides

// clear-clause: json-folding#2.2
@Test("json-folding#2.2: T1 with (9, 26) folded reads `{`, `  \"a\": […],`, `  \"b\": {\"c\": 1}`, `}`; 10 shows as …, 11 to 25 hidden, 9 and 26 visible")
func foldedArrayDisplay() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    _ = model.toggle(inner, selection: noSelection)
    #expect(display(model) == "{\n  \"a\": […],\n  \"b\": {\"c\": 1}\n}", "clause 2.2: expected the folded text, got \(display(model).debugDescription)")
    #expect(!model.isHidden(9) && !model.isHidden(10) && !model.isHidden(26), "clause 2.2: expected 9, 10 and 26 visible")
    for i in 11...25 { #expect(model.isHidden(i), "clause 2.2: expected \(i) hidden") }
    #expect(model.fold(atEllipsis: 10) == JSONFold(open: 9, close: 26), "clause 2.2: expected the … at 10 to belong to (9, 26), got \(String(describing: model.fold(atEllipsis: 10)))")
    #expect(!model.isHidden(8) && !model.isHidden(27) && !model.isHidden(0), "clause 2.2: expected the characters around the fold visible")
}

// clear-clause: json-folding#2.2
@Test("json-folding#2.2: T1 with (0, 45) folded reads `{…}`")
func foldedWholeDisplay() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    _ = model.toggle(outer, selection: noSelection)
    #expect(display(model) == "{…}", "clause 2.2: expected {…}, got \(display(model).debugDescription)")
    #expect(!model.isHidden(0) && !model.isHidden(1) && !model.isHidden(45), "clause 2.2: expected both brackets and the … visible")
}

// clear-clause: json-folding#2.2
@Test("json-folding#2.2: the following lines move up: T1 with (9, 26) folded has 4 lines in the layout, not 7")
func foldedLayoutMovesLinesUp() {
    let h = FoldingHarness()
    #expect(h.displayedLineCount == 7, "test set-up: expected 7 lines, got \(h.displayedLineCount)")
    h.folding.foldAll()
    h.layoutNow()
    #expect(h.displayedLineCount == 4, "clause 2.2: expected 4 lines with (9, 26) folded, got \(h.displayedLineCount)")
    h.folding.unfoldAll()
    h.layoutNow()
    #expect(h.displayedLineCount == 7, "clause 2.2: expected 7 lines after Unfold All, got \(h.displayedLineCount)")
}

// clear-clause: json-folding#2.2
@Test("json-folding#2.2: property: for random folds the model hides exactly what the oracle hides, and the … sits after the opening bracket")
func randomFoldDisplay() {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    let text = "{\n  \"a\": [\n    {\n      \"x\": [\n        1,\n        2\n      ]\n    },\n    [\n      3\n    ]\n  ],\n  \"b\": {\n    \"c\": [\n      4\n    ]\n  }\n}"
    for _ in 0..<150 {
        let model = JSONFoldingUnit.makeFoldModel(text: text)
        for b in model.blocks where Bool.random(using: &rng) { _ = model.toggle(b, selection: noSelection) }
        #expect(display(model) == oracleDisplay(text, folds: model.folds), "clause 2.2: expected \(oracleDisplay(text, folds: model.folds).debugDescription) for folds \(model.folds), got \(display(model).debugDescription) (CLEAR_SEED=\(seed))")
        for f in model.folds { #expect(!model.isHidden(f.open) && !model.isHidden(f.close), "clause 2.2: expected the brackets of \(f) visible (CLEAR_SEED=\(seed))") }
    }
}

// MARK: - 2.3 Nested folds

// clear-clause: json-folding#2.3
@Test("json-folding#2.3: T1, fold (9, 26) then (0, 45) → `{…}`; unfold (0, 45) → line 1 reads `  \"a\": […],` again")
func nestedFolds() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    _ = model.toggle(inner, selection: noSelection)
    _ = model.toggle(outer, selection: noSelection)
    #expect(display(model) == "{…}", "clause 2.3: expected {…}, got \(display(model).debugDescription)")
    #expect(model.folds == [JSONFold(open: 0, close: 45), JSONFold(open: 9, close: 26)], "clause 2.3: expected both folds remembered, got \(model.folds)")
    #expect(model.visibleFolds == [JSONFold(open: 0, close: 45)], "clause 2.3: expected only the outer fold to decide, got \(model.visibleFolds)")
    _ = model.toggle(outer, selection: noSelection)
    #expect(display(model) == "{\n  \"a\": […],\n  \"b\": {\"c\": 1}\n}", "clause 2.3: expected the inner fold still folded, got \(display(model).debugDescription)")
    #expect(model.visibleFolds == [JSONFold(open: 9, close: 26)], "clause 2.3: expected the inner fold visible again, got \(model.visibleFolds)")
}

// clear-clause: json-folding#2.3
@Test("json-folding#2.3: the order of folding doesn't matter: outer then inner gives the same display")
func nestedFoldsOtherOrder() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    _ = model.toggle(outer, selection: noSelection)
    _ = model.toggle(inner, selection: noSelection)
    #expect(display(model) == "{…}", "clause 2.3: expected {…}, got \(display(model).debugDescription)")
    #expect(model.folds.count == 2, "clause 2.3: expected both folds, got \(model.folds)")
}

// MARK: - 2.4 Click on the ellipsis

// clear-clause: json-folding#2.4
@Test("json-folding#2.4: T1 with (9, 26) folded, a click on the … unfolds it; a click beside it doesn't")
func clickOnEllipsis() {
    let h = FoldingHarness()
    h.folding.foldAll()
    h.layoutNow()
    #expect(!h.folding.handleClick(atCharacter: 9) && !h.folding.handleClick(atCharacter: 26) && !h.folding.handleClick(atCharacter: 3) && !h.folding.handleClick(atCharacter: 27),
            "clause 2.4: expected clicks beside the … to be ignored")
    #expect(h.model.folds == [JSONFold(open: 9, close: 26)], "clause 2.4: expected it still folded, got \(h.model.folds)")
    #expect(h.folding.handleClick(atCharacter: 10), "clause 2.4: expected a click on the … to be handled")
    #expect(h.model.folds.isEmpty, "clause 2.4: expected the array unfolded, got \(h.model.folds)")
    #expect(!h.folding.handleClick(atCharacter: 10), "clause 2.4: expected a click at 10 with nothing folded to be ignored")
}

// clear-clause: json-folding#2.4
@Test("json-folding#2.4: with nested folds a click on the outer … unfolds only the outer block")
func clickOnOuterEllipsis() {
    let h = FoldingHarness()
    _ = h.model.toggle(inner, selection: noSelection)
    _ = h.model.toggle(outer, selection: noSelection)
    #expect(h.folding.handleClick(atCharacter: 1), "clause 2.4: expected a click on the outer … to be handled")
    #expect(h.model.folds == [JSONFold(open: 9, close: 26)], "clause 2.4: expected only the outer fold undone, got \(h.model.folds)")
}

// clear-clause: json-folding#2.4
@Test("json-folding#2.4: a double-click on the … selects as usual and doesn't unfold", .disabled("BACKLOG: needs a UI scenario test (mouse click counts)"))
func doubleClickEllipsis() {}

// MARK: - 2.5 Fold All and Unfold All

// clear-clause: json-folding#2.5
@Test("json-folding#2.5: T1, Fold All → (9, 26) folded, (0, 45) open; Unfold All → nothing folded")
func foldAllT1() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    _ = model.foldAll(selection: noSelection)
    #expect(model.folds == [JSONFold(open: 9, close: 26)], "clause 2.5: expected only (9, 26) folded, got \(model.folds)")
    model.unfoldAll()
    #expect(model.folds.isEmpty, "clause 2.5: expected nothing folded, got \(model.folds)")
}

// clear-clause: json-folding#2.5
@Test("json-folding#2.5: Fold All on `[ { \"a\": [ 1 ] } ]` folds the object and the inner array; the text reads `[`, `  {…}`, `]`")
func foldAllNested() {
    let text = "[\n  {\n    \"a\": [\n      1\n    ]\n  }\n]"
    let model = JSONFoldingUnit.makeFoldModel(text: text)
    _ = model.foldAll(selection: noSelection)
    #expect(model.folds.count == 2, "clause 2.5: expected the object and the inner array folded, got \(model.folds)")
    #expect(!model.folds.contains { $0.open == 0 }, "clause 2.5: expected the top-level block open, got \(model.folds)")
    #expect(display(model) == "[\n  {…}\n]", "clause 2.5: expected [ / {…} / ], got \(display(model).debugDescription)")
}

// clear-clause: json-folding#2.5
@Test("json-folding#2.5: Fold All folds every block of depth 1 or more and never the top level; Unfold All unfolds every fold")
func foldAllProperty() {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    let text = "{\n  \"a\": [\n    {\n      \"x\": [\n        1\n      ]\n    }\n  ],\n  \"b\": {\n    \"c\": [\n      4\n    ]\n  }\n}\n[\n  1\n]"
    for _ in 0..<120 {
        let model = JSONFoldingUnit.makeFoldModel(text: text)
        for b in model.blocks where b.depth >= 1 && Bool.random(using: &rng) { _ = model.toggle(b, selection: noSelection) }
        _ = model.foldAll(selection: noSelection)
        let want = model.blocks.filter { $0.depth >= 1 }.map { JSONFold(open: $0.open, close: $0.close) }
        #expect(model.folds == want, "clause 2.5: expected exactly the blocks of depth 1 or more folded, \(want), got \(model.folds) (CLEAR_SEED=\(seed))")
        model.unfoldAll()
        #expect(model.folds.isEmpty, "clause 2.5: expected Unfold All to unfold every fold, got \(model.folds) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: json-folding#2.5
@Test("json-folding#2.5: Fold All never folds a top-level block, even one folded before")
func foldAllLeavesTopLevelOpen() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    _ = model.foldAll(selection: noSelection)
    #expect(!model.folds.contains(JSONFold(open: 0, close: 45)), "clause 2.5: expected the top level open, got \(model.folds)")
    let two = "{\n\"a\": [\n1\n]\n}\n[\n2\n]"
    let m2 = JSONFoldingUnit.makeFoldModel(text: two)
    _ = m2.foldAll(selection: noSelection)
    let depths = m2.folds.map { f in m2.blocks.first(where: { $0.open == f.open })?.depth }
    #expect(depths == [1], "clause 2.5: expected only the depth-1 array folded, got \(m2.folds) with depths \(depths)")
}

// clear-clause: json-folding#2.5
@Test("json-folding#2.5: the header buttons: titles, icons and help texts")
func headerButtonConstants() {
    #expect(JSONFoldingHeaderButtons.foldAllTitle == "Fold All", "clause 2.5: expected the title Fold All, got \(JSONFoldingHeaderButtons.foldAllTitle)")
    #expect(JSONFoldingHeaderButtons.foldAllSymbolName == "arrow.down.right.and.arrow.up.left", "clause 2.5: expected arrow.down.right.and.arrow.up.left, got \(JSONFoldingHeaderButtons.foldAllSymbolName)")
    #expect(JSONFoldingHeaderButtons.foldAllHelp == "Collapse every object and array inside the top level", "clause 2.5: got \(JSONFoldingHeaderButtons.foldAllHelp)")
    #expect(JSONFoldingHeaderButtons.unfoldAllTitle == "Unfold All", "clause 2.5: expected the title Unfold All, got \(JSONFoldingHeaderButtons.unfoldAllTitle)")
    #expect(JSONFoldingHeaderButtons.unfoldAllSymbolName == "arrow.up.left.and.arrow.down.right", "clause 2.5: got \(JSONFoldingHeaderButtons.unfoldAllSymbolName)")
    #expect(JSONFoldingHeaderButtons.unfoldAllHelp == "Expand every collapsed object and array", "clause 2.5: got \(JSONFoldingHeaderButtons.unfoldAllHelp)")
}

// clear-clause: json-folding#2.5
@Test("json-folding#2.5: the controller's foldAll and unfoldAll do the same on the text view; the header view can be made")
func controllerFoldAll() {
    let h = FoldingHarness()
    h.folding.foldAll()
    #expect(h.model.folds == [JSONFold(open: 9, close: 26)], "clause 2.5: expected (9, 26) folded, got \(h.model.folds)")
    h.folding.unfoldAll()
    #expect(h.model.folds.isEmpty, "clause 2.5: expected nothing folded, got \(h.model.folds)")
    _ = JSONFoldingUnit.makeHeaderButtons(folding: h.folding)
}

// clear-clause: json-folding#2.5
@Test("json-folding#2.5: the two icon-only header buttons are always enabled and act on the folding", .disabled("BACKLOG: needs a UI scenario test (the pane header buttons)"))
func headerButtonsEnabled() {}

// MARK: - 2.6 Selection

private func selectionAfterFold(_ selection: NSRange) -> NSRange {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    return model.toggle(inner, selection: selection)
}

// clear-clause: json-folding#2.6
@Test("json-folding#2.6: T1, insertion point at 15, fold (9, 26) → insertion point at 27")
func selectionInsideMoves() {
    #expect(selectionAfterFold(NSRange(location: 15, length: 0)) == NSRange(location: 27, length: 0), "clause 2.6: expected 27, got \(selectionAfterFold(NSRange(location: 15, length: 0)))")
}

// clear-clause: json-folding#2.6
@Test("json-folding#2.6: insertion point at 26 (before `]`) → 27; at 9 (before `[`) → stays at 9")
func selectionAtEdges() {
    #expect(selectionAfterFold(NSRange(location: 26, length: 0)) == NSRange(location: 27, length: 0), "clause 2.6: expected 27 for 26, got \(selectionAfterFold(NSRange(location: 26, length: 0)))")
    #expect(selectionAfterFold(NSRange(location: 9, length: 0)) == NSRange(location: 9, length: 0), "clause 2.6: expected 9 to stay, got \(selectionAfterFold(NSRange(location: 9, length: 0)))")
    #expect(selectionAfterFold(NSRange(location: 10, length: 0)) == NSRange(location: 27, length: 0), "clause 2.6: expected 27 for 10 (just after the bracket), got \(selectionAfterFold(NSRange(location: 10, length: 0)))")
    #expect(selectionAfterFold(NSRange(location: 27, length: 0)) == NSRange(location: 27, length: 0), "clause 2.6: expected 27 to stay (after the closing bracket)")
}

// clear-clause: json-folding#2.6
@Test("json-folding#2.6: a selection that starts inside the block moves to an insertion point after it; one that starts outside stays")
func selectionStartRule() {
    #expect(selectionAfterFold(NSRange(location: 15, length: 30)) == NSRange(location: 27, length: 0), "clause 2.6: expected a selection starting inside to collapse to 27, got \(selectionAfterFold(NSRange(location: 15, length: 30)))")
    #expect(selectionAfterFold(NSRange(location: 0, length: 20)) == NSRange(location: 0, length: 20), "clause 2.6: expected a selection starting outside to stay, got \(selectionAfterFold(NSRange(location: 0, length: 20)))")
    #expect(selectionAfterFold(NSRange(location: 30, length: 5)) == NSRange(location: 30, length: 5), "clause 2.6: expected a selection after the block to stay")
    #expect(selectionAfterFold(NSRange(location: 3, length: 0)) == NSRange(location: 3, length: 0), "clause 2.6: expected a selection before the block to stay")
}

// clear-clause: json-folding#2.6
@Test("json-folding#2.6: unfolding never moves the selection")
func unfoldingKeepsSelection() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    _ = model.toggle(inner, selection: noSelection)
    for sel in [NSRange(location: 10, length: 0), NSRange(location: 26, length: 0), NSRange(location: 15, length: 4), NSRange(location: 9, length: 18)] {
        let m = JSONFoldingUnit.makeFoldModel(text: T1)
        _ = m.toggle(inner, selection: noSelection)
        #expect(m.toggle(inner, selection: sel) == sel, "clause 2.6: expected \(sel) unchanged by unfolding")
    }
    #expect(model.folds.count == 1)
}

// clear-clause: json-folding#2.6
@Test("json-folding#2.6: Fold All moves the selection out of the first outermost fold only")
func foldAllSelection() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    #expect(model.foldAll(selection: NSRange(location: 15, length: 0)) == NSRange(location: 27, length: 0), "clause 2.6: expected 27 after Fold All with the insertion point inside (9, 26)")
    let model2 = JSONFoldingUnit.makeFoldModel(text: T1)
    #expect(model2.foldAll(selection: NSRange(location: 3, length: 0)) == NSRange(location: 3, length: 0), "clause 2.6: expected a selection outside every fold to stay")
    let text = "[\n  [\n    {\n      \"k\": [\n        1\n      ]\n    }\n  ]\n]"
    let model3 = JSONFoldingUnit.makeFoldModel(text: text)
    let sel = NSRange(location: (text as NSString).range(of: "1").location, length: 0)
    let outerFold = model3.blocks.first { $0.depth == 1 }!
    #expect(model3.foldAll(selection: sel) == NSRange(location: outerFold.close + 1, length: 0), "clause 2.6: expected the selection after the first outermost fold, got something else")
}

// clear-clause: json-folding#2.6
@Test("json-folding#2.6: the pane's selection moves when folding through the controller, and not when unfolding")
func controllerMovesSelection() {
    let h = FoldingHarness()
    h.textView.setSelectedRange(NSRange(location: 15, length: 0))
    h.folding.foldAll()
    #expect(h.textView.selectedRange() == NSRange(location: 27, length: 0), "clause 2.6: expected the insertion point at 27, got \(h.textView.selectedRange())")
    h.textView.setSelectedRange(NSRange(location: 2, length: 0))
    h.folding.unfoldAll()
    #expect(h.textView.selectedRange() == NSRange(location: 2, length: 0), "clause 2.6: expected unfolding not to move the selection, got \(h.textView.selectedRange())")
}

// MARK: - 2.7 Text never changes

// clear-clause: json-folding#2.7
@Test("json-folding#2.7: folding never changes the text: T1 with Fold All, select all and copy → the clipboard holds T1")
func foldingKeepsTextAndClipboard() {
    let h = FoldingHarness()
    h.folding.foldAll()
    h.layoutNow()
    #expect(h.textView.string == T1, "clause 2.7: expected the text unchanged, got \(h.textView.string.debugDescription)")
    #expect(h.model.text == T1, "clause 2.7: expected the model's text unchanged")
    let pb = NSPasteboard(name: NSPasteboard.Name("clear-audit-\(UUID().uuidString)"))
    h.textView.setSelectedRange(NSRange(location: 0, length: (T1 as NSString).length))
    pb.clearContents()
    _ = h.textView.writeSelection(to: pb, types: [.string])
    #expect(pb.string(forType: .string) == T1, "clause 2.7: expected the clipboard to hold T1 exactly, got \(String(describing: pb.string(forType: .string)))")
    h.folding.unfoldAll()
    #expect(h.textView.string == T1, "clause 2.7: expected the text unchanged after Unfold All")
}

// clear-clause: json-folding#2.7
@Test("json-folding#2.7: folding and unfolding add no undo step")
func foldingAddsNoUndoStep() {
    let h = FoldingHarness()
    h.window.makeFirstResponder(h.textView)
    h.folding.foldAll()
    h.folding.unfoldAll()
    h.folding.foldAll()
    let um = h.textView.undoManager
    while (um?.groupingLevel ?? 0) > 0 { um?.endUndoGrouping() }
    #expect(um?.canUndo != true, "clause 2.7: expected nothing to undo after folding")
}

// clear-clause: json-folding#2.7
@Test("json-folding#2.7: a fold doesn't replace text with … and doesn't mark the document edited or save it", .disabled("BACKLOG: needs a UI scenario test (document edited state and saved file); the text view's string is checked above"))
func documentNotEdited() {}
