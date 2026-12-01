import AppKit
import SwiftUI
import Testing
import JSONFolding
import JSONFoldingContract

// MARK: - 1.1

// clear-clause: json-folding#1.1
@Test("json-folding#1.1: the language that folds is named json")
func foldingLanguageName() {
    #expect(JSONFoldingLanguage.name == "json", "clause 1.1: expected the language name json, got \(JSONFoldingLanguage.name)")
}

// clear-clause: json-folding#1.1
@Test("json-folding#1.1: after detach the margin is gone and all the text shows")
func detachRemovesMarginAndUnfolds() {
    let h = FoldingHarness(attach: false)
    let before = h.textLeft
    h.folding.attach(to: h.textView, in: h.scrollView)
    h.layoutNow()
    #expect(h.folding.isAttached, "clause 1.1: expected the folding attached")
    h.folding.foldAll()
    h.layoutNow()
    #expect(h.displayedLineCount == 4, "test set-up: expected 4 lines with (9, 26) folded, got \(h.displayedLineCount)")
    h.folding.detach()
    h.layoutNow()
    #expect(!h.folding.isAttached, "clause 1.1: expected the folding detached")
    #expect(h.displayedLineCount == 7, "clause 1.1: expected all 7 lines visible after detach, got \(h.displayedLineCount)")
    #expect(abs(h.textLeft - before) < 0.5, "clause 1.1: expected the margin removed: text at \(before) before, \(h.textLeft) after")
}

// clear-clause: json-folding#1.1
@Test("json-folding#1.1: the margin and header buttons show only for JSON files (decided by the pane)", .disabled("BACKLOG: needs a UI scenario test (the pane header is part of the window); the pane's attach/detach is in SourcePaneAudit"))
func headerOnlyForJSON() {}

// MARK: - 1.2 Blocks

private func blocks(_ text: String) -> [JSONBlock] { JSONFoldingUnit.makeFoldModel(text: text).blocks }

// clear-clause: json-folding#1.2
@Test("json-folding#1.2: T1 → (0, 45, depth 0) and (9, 26, depth 1); `{\"c\": 1}` is on one line so isn't a block")
func blocksOfT1() {
    #expect(blocks(T1) == [JSONBlock(open: 0, close: 45, depth: 0), JSONBlock(open: 9, close: 26, depth: 1)], "clause 1.2: expected (0, 45, 0) and (9, 26, 1), got \(blocks(T1))")
}

// clear-clause: json-folding#1.2
@Test("json-folding#1.2: brackets in strings (with backslash escapes) are ignored → only (0, 27, 0)")
func bracketsInStrings() {
    let text = "{\"s\": \"{\\n[\",\n \"t\": \"a\\\"]\"\n}"
    #expect(blocks(text) == [JSONBlock(open: 0, close: 27, depth: 0)], "clause 1.2: expected only (0, 27, 0) for \(text.debugDescription), got \(blocks(text))")
}

// clear-clause: json-folding#1.2
@Test("json-folding#1.2: a closing bracket closes the most recent opening one, whichever kind: `{`,`]`,`}` → (0, 2, 0)")
func closingBracketKindIgnored() {
    #expect(blocks("{\n]\n}") == [JSONBlock(open: 0, close: 2, depth: 0)], "clause 1.2: expected (0, 2, 0), got \(blocks("{\n]\n}"))")
}

// clear-clause: json-folding#1.2
@Test("json-folding#1.2: a closing bracket with nothing open is ignored and an opening one never closed forms no block")
func unmatchedBrackets() {
    #expect(blocks("}\n{\n").isEmpty, "clause 1.2: expected no blocks for `}` LF `{` LF, got \(blocks("}\n{\n"))")
    #expect(blocks("{\n[\n").isEmpty, "clause 1.2: expected no blocks when nothing closes")
    #expect(blocks("]\n{\n}") == [JSONBlock(open: 2, close: 4, depth: 0)], "clause 1.2: expected (2, 4, 0), got \(blocks("]\n{\n}"))")
}

// clear-clause: json-folding#1.2
@Test("json-folding#1.2: brackets on the same line don't make a block; depth counts enclosing brackets, including same-line ones")
func sameLineAndDepth() {
    #expect(blocks("{\"a\": [1, 2]}").isEmpty, "clause 1.2: expected no block on a single line")
    let text = "[{\n[\n1\n]\n}]"
    let got = blocks(text)
    #expect(got.map(\.depth) == [0, 1, 2], "clause 1.2: expected depths 0, 1, 2 for \(text.debugDescription), got \(got)")
    #expect(got.map(\.open) == [0, 1, 3], "clause 1.2: expected blocks in order of their opening brackets, got \(got)")
}

// clear-clause: json-folding#1.2
@Test("json-folding#1.2: property: blocks agree with the oracle on 400 random texts")
func blocksMatchOracle() {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    let alphabet = ["{", "}", "[", "]", "\"", "\\", "\n", " ", "a", ",", ":", "é", "😀", "\r\n", "1"]
    for _ in 0..<400 {
        let text = randomText(&rng, maxLength: 40, alphabet: alphabet)
        let got = JSONFoldingUnit.makeFoldModel(text: text).blocks
        #expect(got == oracleBlocks(text), "clause 1.2: expected \(oracleBlocks(text)) for \(text.debugDescription), got \(got) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: json-folding#1.2
@Test("json-folding#1.2: fuzz: odd texts (huge, deep, only quotes, empty) never crash")
func blocksFuzz() {
    let texts = ["", "\"", "\\", String(repeating: "[", count: 5_000) + "\n" + String(repeating: "]", count: 5_000), String(repeating: "{\n", count: 3_000),
                 String(repeating: "\"", count: 10_001), "\u{0}\n\u{0}", String(repeating: "😀{\n}", count: 500)]
    for text in texts {
        let model = JSONFoldingUnit.makeFoldModel(text: text)
        #expect(model.blocks == oracleBlocks(text), "clause 1.2: expected the oracle's blocks for a text of \(text.utf16.count) units")
    }
}

// MARK: - 1.3 Margin and chevrons

// clear-clause: json-folding#1.3
@Test("json-folding#1.3: T1 → chevrons for blocks (0, 45) and (9, 26), both open (down), one per line")
func chevronsOfT1() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    let markers = model.markers(in: NSRange(location: 0, length: (T1 as NSString).length))
    #expect(markers == [JSONFoldMarker(block: JSONBlock(open: 0, close: 45, depth: 0), isFolded: false), JSONFoldMarker(block: JSONBlock(open: 9, close: 26, depth: 1), isFolded: false)],
            "clause 1.3: expected markers for (0, 45) and (9, 26), both unfolded, got \(markers)")
    let line0 = model.markers(in: lineRange(0, in: T1)), line1 = model.markers(in: lineRange(1, in: T1)), line2 = model.markers(in: lineRange(2, in: T1))
    #expect(line0.map(\.block.open) == [0] && line1.map(\.block.open) == [9] && line2.isEmpty, "clause 1.3: expected a chevron on line 0 and line 1 only, got \(line0), \(line1), \(line2)")
}

// clear-clause: json-folding#1.3
@Test("json-folding#1.3: `[{` LF `\"a\": 1` LF `}]` → one chevron on line 0, for the `[`")
func oneChevronPerLine() {
    let text = "[{\n\"a\": 1\n}]"
    let model = JSONFoldingUnit.makeFoldModel(text: text)
    #expect(model.blocks.count == 2, "test set-up: expected two blocks, got \(model.blocks)")
    let markers = model.markers(in: NSRange(location: 0, length: (text as NSString).length))
    #expect(markers.count == 1 && markers.first?.block.open == 0, "clause 1.3: expected one chevron for the `[`, got \(markers)")
}

// clear-clause: json-folding#1.3
@Test("json-folding#1.3: a folded block's chevron points right (isFolded), and a block hidden inside a fold has no chevron")
func foldedAndHiddenChevrons() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    _ = model.toggle(JSONBlock(open: 9, close: 26, depth: 1), selection: NSRange(location: 0, length: 0))
    var markers = model.markers(in: NSRange(location: 0, length: (T1 as NSString).length))
    #expect(markers.map(\.isFolded) == [false, true], "clause 1.3: expected the inner chevron folded, got \(markers)")
    _ = model.toggle(JSONBlock(open: 0, close: 45, depth: 0), selection: NSRange(location: 0, length: 0))
    markers = model.markers(in: NSRange(location: 0, length: (T1 as NSString).length))
    #expect(markers == [JSONFoldMarker(block: JSONBlock(open: 0, close: 45, depth: 0), isFolded: true)], "clause 1.3: expected only the outer chevron while it is folded, got \(markers)")
}

// clear-clause: json-folding#1.3
@Test("json-folding#1.3: the margin is 16 pt wide, to the left of the text; the chevron symbols are chevron.down and chevron.right at 10 pt")
func marginAndChevronConstants() {
    #expect(JSONFoldingAppearance.marginWidth == 16, "clause 1.3: expected a 16 pt margin, got \(JSONFoldingAppearance.marginWidth)")
    #expect(JSONFoldingAppearance.unfoldedSymbolName == "chevron.down" && JSONFoldingAppearance.foldedSymbolName == "chevron.right",
            "clause 1.3: expected chevron.down and chevron.right, got \(JSONFoldingAppearance.unfoldedSymbolName), \(JSONFoldingAppearance.foldedSymbolName)")
    #expect(JSONFoldingAppearance.chevronPointSize == 10, "clause 1.3: expected 10 pt, got \(JSONFoldingAppearance.chevronPointSize)")
}

// clear-clause: json-folding#1.3
@Test("json-folding#1.3: attaching moves the text right by the 16 pt margin")
func attachingAddsMargin() {
    let h = FoldingHarness(attach: false)
    let before = h.textLeft
    h.folding.attach(to: h.textView, in: h.scrollView)
    h.layoutNow()
    #expect(abs((h.textLeft - before) - 16) < 0.5, "clause 1.3: expected the text to move 16 pt right, got \(before) → \(h.textLeft)")
}

// clear-clause: json-folding#1.3
@Test("json-folding#1.3: the chevrons are drawn bold at 10 pt in the secondary label colour, centred beside the line, and the pointer over the margin is the arrow", .disabled("BACKLOG: needs a UI scenario test (drawing and cursor of the margin)"))
func chevronDrawing() {}

// clear-clause: json-folding#1.3
@Test("json-folding#1.3: the margin has the text's background colour", .disabled("BACKLOG: needs a UI scenario test (drawing of the margin)"))
func marginBackground() {}
