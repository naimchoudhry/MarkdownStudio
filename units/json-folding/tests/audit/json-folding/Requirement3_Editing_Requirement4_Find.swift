import AppKit
import Testing
import JSONFolding
import JSONFoldingContract

private let inner = JSONBlock(open: 9, close: 26, depth: 1)
private let outer = JSONBlock(open: 0, close: 45, depth: 0)
private let noSelection = NSRange(location: 0, length: 0)

/// A model with `inner` folded, edited in `range` by `s`, the way the pane tells it.
@MainActor
private func foldedT1(after range: NSRange, with s: String) -> any JSONFoldModelling {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    _ = model.toggle(inner, selection: noSelection)
    model.textWillChange(in: range, replacementLength: (s as NSString).length)
    model.textDidChange(to: replacing(T1, range, with: s))
    return model
}

// MARK: - 3.1

// clear-clause: json-folding#3.1
@Test("json-folding#3.1: T1 with (9, 26) folded: inserting `x` at 0 → fold (10, 27)")
func insertBefore() {
    #expect(foldedT1(after: NSRange(location: 0, length: 0), with: "x").folds == [JSONFold(open: 10, close: 27)], "clause 3.1: expected (10, 27)")
}

// clear-clause: json-folding#3.1
@Test("json-folding#3.1: inserting at 9 (just before the opening bracket) → fold (10, 27)")
func insertAtOpening() {
    #expect(foldedT1(after: NSRange(location: 9, length: 0), with: "x").folds == [JSONFold(open: 10, close: 27)], "clause 3.1: expected (10, 27)")
}

// clear-clause: json-folding#3.1
@Test("json-folding#3.1: inserting at 27 (just after the closing bracket) → fold (9, 26)")
func insertAfterClosing() {
    #expect(foldedT1(after: NSRange(location: 27, length: 0), with: "x").folds == [JSONFold(open: 9, close: 26)], "clause 3.1: expected (9, 26)")
}

// clear-clause: json-folding#3.1
@Test("json-folding#3.1: inserting at 26 (just before `]`) → unfolded; inserting just after `[` (10) → unfolded")
func insertInsideUnfolds() {
    #expect(foldedT1(after: NSRange(location: 26, length: 0), with: "x").folds.isEmpty, "clause 3.1: expected the fold to be gone for an insertion at 26")
    #expect(foldedT1(after: NSRange(location: 10, length: 0), with: "x").folds.isEmpty, "clause 3.1: expected the fold to be gone for an insertion at 10")
    #expect(foldedT1(after: NSRange(location: 18, length: 0), with: "x").folds.isEmpty, "clause 3.1: expected the fold to be gone for an insertion at 18")
}

// clear-clause: json-folding#3.1
@Test("json-folding#3.1: deleting {5, 1} → fold (8, 25)")
func deleteBefore() {
    #expect(foldedT1(after: NSRange(location: 5, length: 1), with: "").folds == [JSONFold(open: 8, close: 25)], "clause 3.1: expected (8, 25)")
}

// clear-clause: json-folding#3.1
@Test("json-folding#3.1: an edit overlapping the fold's range from bracket to bracket unfolds it")
func overlapUnfolds() {
    for range in [NSRange(location: 8, length: 2), NSRange(location: 12, length: 3), NSRange(location: 25, length: 2), NSRange(location: 0, length: 40), NSRange(location: 26, length: 1), NSRange(location: 9, length: 1)] {
        #expect(foldedT1(after: range, with: "").folds.isEmpty, "clause 3.1: expected the fold to be gone for the edit \(range)")
        #expect(foldedT1(after: range, with: "zz").folds.isEmpty, "clause 3.1: expected the fold to be gone for the replacement of \(range)")
    }
    #expect(foldedT1(after: NSRange(location: 7, length: 2), with: "").folds == [JSONFold(open: 7, close: 24)], "clause 3.1: expected an edit ending right at the opening bracket to leave the fold, moved")
}

// clear-clause: json-folding#3.1
@Test("json-folding#3.1: property: after 300 random text-only edits each fold moves, stays or goes as the oracle says")
func foldsFollowEditsLikeTheOracle() {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    let text = "{\n  \"alpha\": [\n    {\n      \"beta\": [\n        1,\n        2\n      ]\n    },\n    [\n      3\n    ]\n  ],\n  \"gamma\": {\n    \"delta\": [\n      4\n    ]\n  }\n}"
    let structural: Set<UInt16> = [0x7B, 0x7D, 0x5B, 0x5D, 0x22, 0x0A, 0x5C]
    for _ in 0..<300 {
        let model = JSONFoldingUnit.makeFoldModel(text: text)
        for b in model.blocks where Bool.random(using: &rng) { _ = model.toggle(b, selection: noSelection) }
        let before = model.folds
        let u = Array(text.utf16)
        let loc = Int.random(in: 0...u.count, using: &rng)
        var len = Int.random(in: 0...6, using: &rng)
        len = min(len, u.count - loc)
        // Keep to edits that don't change the structure, so that rule 3.2 doesn't interfere.
        if u[loc..<(loc + len)].contains(where: structural.contains) { len = 0 }
        let ins = Bool.random(using: &rng) ? "" : String(repeating: "q", count: Int.random(in: 1...4, using: &rng))
        let range = NSRange(location: loc, length: len)
        model.textWillChange(in: range, replacementLength: ins.utf16.count)
        model.textDidChange(to: replacing(text, range, with: ins))
        let want = before.compactMap { oracleFoldAfterEdit($0, range: range, newLength: ins.utf16.count) }.sorted { $0.open < $1.open }
        #expect(model.folds == want, "clause 3.1: expected \(want) from \(before) after replacing \(range) by \(ins.debugDescription), got \(model.folds) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: json-folding#3.1
@Test("json-folding#3.1: through the controller, typing before a fold moves it and typing inside unfolds it")
func controllerFollowsEdits() {
    let h = FoldingHarness()
    h.folding.foldAll()
    h.edit(NSRange(location: 0, length: 0), with: "x")
    #expect(h.model.folds == [JSONFold(open: 10, close: 27)], "clause 3.1: expected (10, 27), got \(h.model.folds)")
    h.edit(NSRange(location: 20, length: 0), with: "y")
    #expect(h.model.folds.isEmpty, "clause 3.1: expected the fold to be gone, got \(h.model.folds)")
}

// MARK: - 3.2

// clear-clause: json-folding#3.2
@Test("json-folding#3.2: typing `\"` at 1 swallows the brackets: the fold is dropped and all text shows")
func foldDroppedWhenBracketsStopPairing() {
    let text = "{\n\"a\": [\n1\n]\n}"
    let model = JSONFoldingUnit.makeFoldModel(text: text)
    let block = model.blocks.first { $0.open == 7 }!
    #expect(block.close == 11, "test set-up: expected the block (7, 11)")
    _ = model.toggle(block, selection: noSelection)
    model.textWillChange(in: NSRange(location: 1, length: 0), replacementLength: 1)
    let edited = replacing(text, NSRange(location: 1, length: 0), with: "\"")
    model.textDidChange(to: edited)
    #expect(model.folds.isEmpty, "clause 3.2: expected the fold dropped, got \(model.folds)")
    #expect(model.text == edited && model.blocks == oracleBlocks(edited), "clause 3.2: expected the blocks found again, got \(model.blocks)")
    for i in 0..<edited.utf16.count { #expect(!model.isHidden(i), "clause 3.2: expected \(i) visible") }
}

// clear-clause: json-folding#3.2
@Test("json-folding#3.2: the blocks are found again after an edit, so new blocks get chevrons")
func blocksFoundAgain() {
    let model = JSONFoldingUnit.makeFoldModel(text: "{\n}")
    #expect(model.blocks.count == 1, "test set-up")
    let edited = "{\n  [\n  ]\n}"
    model.textWillChange(in: NSRange(location: 2, length: 0), replacementLength: 8)
    model.textDidChange(to: edited)
    #expect(model.blocks == oracleBlocks(edited), "clause 3.2: expected \(oracleBlocks(edited)), got \(model.blocks)")
    #expect(model.markers(in: NSRange(location: 0, length: edited.utf16.count)).count == 2, "clause 3.2: expected chevrons for both blocks")
}

// clear-clause: json-folding#3.2
@Test("json-folding#3.2: property: after 300 random edits every fold is a block of the new text, and the blocks equal the oracle's")
func foldsAlwaysMatchBlocks() {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    let alphabet = ["{", "}", "[", "]", "\"", "\n", " ", "a", ",", "\\"]
    var text = "{\n  \"a\": [\n    {\n      \"b\": [\n        1\n      ]\n    }\n  ],\n  \"c\": {\n    \"d\": 2\n  }\n}"
    let model = JSONFoldingUnit.makeFoldModel(text: text)
    for _ in 0..<300 {
        for b in model.blocks where Int.random(in: 0..<3, using: &rng) == 0 { _ = model.toggle(b, selection: noSelection) }
        let u = Array(text.utf16)
        let loc = Int.random(in: 0...u.count, using: &rng)
        let len = Int.random(in: 0...min(3, u.count - loc), using: &rng)
        let ins = randomText(&rng, maxLength: 3, alphabet: alphabet)
        let range = NSRange(location: loc, length: len)
        model.textWillChange(in: range, replacementLength: ins.utf16.count)
        text = replacing(text, range, with: ins)
        model.textDidChange(to: text)
        let blocks = oracleBlocks(text)
        #expect(model.blocks == blocks, "clause 3.2: expected the blocks of \(text.debugDescription) to be found again (CLEAR_SEED=\(seed))")
        for f in model.folds {
            #expect(blocks.contains { $0.open == f.open && $0.close == f.close }, "clause 3.2: expected the fold \(f) to be a block of \(text.debugDescription) (CLEAR_SEED=\(seed))")
        }
        if blocks.count < 2 { text = "{\n  \"a\": [\n    {\n      \"b\": [\n        1\n      ]\n    }\n  ],\n  \"c\": {\n    \"d\": 2\n  }\n}"; model.textDidChange(to: text) }
    }
}

// clear-clause: json-folding#3.2
@Test("json-folding#3.2: through the controller, a dropped fold leaves all the text showing in the layout")
func controllerDropsFold() {
    let text = "{\n\"a\": [\n1\n]\n}"
    let h = FoldingHarness(text: text)
    h.folding.foldAll()
    h.layoutNow()
    #expect(h.displayedLineCount == 3, "test set-up: expected 3 lines with the array folded, got \(h.displayedLineCount)")
    h.edit(NSRange(location: 1, length: 0), with: "\"")
    #expect(h.model.folds.isEmpty, "clause 3.2: expected the fold dropped, got \(h.model.folds)")
    #expect(h.displayedLineCount == 5, "clause 3.2: expected all 5 lines visible, got \(h.displayedLineCount)")
}

// MARK: - 4.1 Find

private func foldedAll() -> any JSONFoldModelling {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    _ = model.foldAll(selection: noSelection)
    return model
}

// clear-clause: json-folding#4.1
@Test("json-folding#4.1: T1 with Fold All, find `1` → the match at 15 is inside (9, 26), which unfolds")
func revealUnfoldsHidingFold() {
    let model = foldedAll()
    let changed = model.reveal(NSRange(location: 15, length: 1))
    #expect(changed, "clause 4.1: expected reveal to report that something unfolded")
    #expect(model.folds.isEmpty, "clause 4.1: expected (9, 26) unfolded, got \(model.folds)")
}

// clear-clause: json-folding#4.1
@Test("json-folding#4.1: T1 with (9, 26) folded, a match {26, 1} (the `]`) → nothing unfolds")
func revealClosingBracket() {
    let model = foldedAll()
    #expect(!model.reveal(NSRange(location: 26, length: 1)), "clause 4.1: expected reveal to report nothing unfolded")
    #expect(model.folds == [JSONFold(open: 9, close: 26)], "clause 4.1: expected (9, 26) to stay folded, got \(model.folds)")
    #expect(!model.reveal(NSRange(location: 9, length: 1)), "clause 4.1: expected a match on the opening bracket to unfold nothing")
    #expect(!model.reveal(NSRange(location: 40, length: 2)) && model.folds.count == 1, "clause 4.1: expected a match elsewhere to unfold nothing")
}

// clear-clause: json-folding#4.1
@Test("json-folding#4.1: a match that overlaps the interior or starts in it unfolds; one touching only a bracket doesn't")
func revealBoundaries() {
    for (range, unfolds) in [(NSRange(location: 9, length: 2), true), (NSRange(location: 25, length: 2), true), (NSRange(location: 5, length: 8), true),
                             (NSRange(location: 10, length: 0), true), (NSRange(location: 25, length: 0), true), (NSRange(location: 8, length: 2), false),
                             (NSRange(location: 26, length: 0), false), (NSRange(location: 9, length: 1), false)] {
        let model = foldedAll()
        let changed = model.reveal(range)
        #expect(changed == unfolds && model.folds.isEmpty == unfolds, "clause 4.1: expected the match \(range) to \(unfolds ? "unfold" : "leave") the fold, got folds \(model.folds)")
    }
}

// clear-clause: json-folding#4.1
@Test("json-folding#4.1: nested folds: a match hidden by both unfolds both; one hidden only by the outer unfolds only the outer")
func revealNested() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    _ = model.toggle(inner, selection: noSelection)
    _ = model.toggle(outer, selection: noSelection)
    _ = model.reveal(NSRange(location: 15, length: 1))
    #expect(model.folds.isEmpty, "clause 4.1: expected both folds unfolded for a match inside the inner one, got \(model.folds)")
    let model2 = JSONFoldingUnit.makeFoldModel(text: T1)
    _ = model2.toggle(inner, selection: noSelection)
    _ = model2.toggle(outer, selection: noSelection)
    _ = model2.reveal(NSRange(location: 36, length: 1))
    #expect(model2.folds == [JSONFold(open: 9, close: 26)], "clause 4.1: expected only the outer fold to unfold, got \(model2.folds)")
}

// clear-clause: json-folding#4.1
@Test("json-folding#4.1: property: reveal leaves exactly the folds that don't hide the match, for 300 random folds and matches")
func revealMatchesOracle() {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    let text = "{\n  \"a\": [\n    {\n      \"x\": [\n        1,\n        2\n      ]\n    },\n    [\n      3\n    ]\n  ],\n  \"b\": {\n    \"c\": [\n      4\n    ]\n  }\n}"
    let n = text.utf16.count
    for _ in 0..<300 {
        let model = JSONFoldingUnit.makeFoldModel(text: text)
        for b in model.blocks where Bool.random(using: &rng) { _ = model.toggle(b, selection: noSelection) }
        let before = model.folds
        let loc = Int.random(in: 0..<n, using: &rng)
        let range = NSRange(location: loc, length: Int.random(in: 1...min(4, n - loc), using: &rng))
        let changed = model.reveal(range)
        let want = oracleFoldsAfterReveal(before, range: range)
        #expect(model.folds == want, "clause 4.1: expected \(want) from \(before) after revealing \(range), got \(model.folds) (CLEAR_SEED=\(seed))")
        #expect(changed == (want.count != before.count), "clause 4.1: expected reveal to return \(want.count != before.count), got \(changed) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: json-folding#4.1
@Test("json-folding#4.1: the controller's reveal unfolds in the layout, so the match is shown")
func controllerReveal() {
    let h = FoldingHarness()
    h.folding.foldAll()
    h.layoutNow()
    #expect(h.displayedLineCount == 4, "test set-up: expected 4 lines")
    h.folding.reveal(NSRange(location: 15, length: 1))
    h.layoutNow()
    #expect(h.model.folds.isEmpty && h.displayedLineCount == 7, "clause 4.1: expected the array unfolded and all 7 lines visible, got folds \(h.model.folds), \(h.displayedLineCount) lines")
}
