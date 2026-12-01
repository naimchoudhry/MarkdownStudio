import AppKit
import Testing
import FindReplaceContract
import JSONFolding
import JSONFoldingContract
import SourcePane
import SourcePaneContract

/// T1 from the json-folding spec.
private let T1 = "{\n  \"a\": [\n    1,\n    2\n  ],\n  \"b\": {\"c\": 1}\n}"

private func jsonSettings(_ language: String? = "json") -> SourcePaneSettings {
    SourcePaneSettings(zoom: 1, syntaxLanguage: language, background: .plain)
}

/// Where the first glyph sits horizontally, in the scroll view's coordinates.
@MainActor
private func textLeft(_ h: PaneHarness) -> CGFloat {
    let lm = h.textView.layoutManager!
    let frag = lm.lineFragmentRect(forGlyphAt: 0, effectiveRange: nil)
    let p = NSPoint(x: h.textView.textContainerOrigin.x + frag.minX + lm.location(forGlyphAt: 0).x, y: 0)
    return h.textView.convert(p, to: h.scrollView).x
}

// clear-clause: json-folding#1.1
@Test("json-folding#1.1: folding is attached when the language is json, and not for Markdown, HTML or other files")
func foldingOnlyForJSON() {
    for language in [nil, "html", "swift", "markdown", "JSON5", "jsonc"] as [String?] {
        let folding = FakeFolding()
        _ = PaneHarness(text: T1, settings: jsonSettings(language), folding: folding)
        #expect(!folding.isAttached && folding.attachments.isEmpty, "clause 1.1: expected no folding for language \(String(describing: language)), but it was attached")
    }
    let folding = FakeFolding()
    let h = PaneHarness(text: T1, settings: jsonSettings("json"), folding: folding)
    #expect(folding.isAttached, "clause 1.1: expected folding attached for json")
    #expect(folding.attachments.first?.textView === h.textView && folding.attachments.first?.scrollView === h.scrollView,
            "clause 1.1: expected folding attached to the pane's text view and scroll view")
}

// clear-clause: json-folding#1.1
@Test("json-folding#1.1: the file becomes JSON → folding attaches; stops being JSON (Save As .txt) → everything unfolds, detached")
func foldingAttachesAndDetaches() {
    let folding = FakeFolding()
    let h = PaneHarness(text: T1, settings: jsonSettings(nil), folding: folding)
    #expect(!folding.isAttached, "clause 1.1: expected no folding for a .txt file")
    h.apply(jsonSettings("json"))
    #expect(folding.isAttached, "clause 1.1: expected folding attached after the file became JSON")
    h.apply(jsonSettings(nil))
    #expect(!folding.isAttached, "clause 1.1: expected folding detached after the file stopped being JSON")
    #expect(folding.unfoldAllCount >= 1 || folding.detachCount >= 1, "clause 1.1: expected everything unfolded when the file stopped being JSON (unfoldAll \(folding.unfoldAllCount), detach \(folding.detachCount))")
}

// clear-clause: json-folding#1.1
@Test("json-folding#1.1: with the real folding, after Save As .txt all text is visible and the margin is gone")
func realFoldingRemovedWithMargin() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    let folding = JSONFoldingUnit.makeFolding(model: model)
    let h = PaneHarness(text: T1, settings: jsonSettings("json"), folding: folding)
    let withMargin = textLeft(h)
    folding.foldAll()
    #expect(!model.folds.isEmpty, "test set-up: expected a fold")
    h.apply(jsonSettings(nil))
    #expect(model.folds.isEmpty, "clause 1.1: expected nothing folded after the file stopped being JSON, got \(model.folds)")
    #expect(!folding.isAttached, "clause 1.1: expected detached")
    let without = textLeft(h)
    #expect(abs((withMargin - without) - JSONFoldingAppearance.marginWidth) < 0.5, "clause 1.1: expected the margin of 16 pt to go, got \(withMargin) → \(without)")
}

// clear-clause: json-folding#1.1
@Test("json-folding#1.1: data.json shows the margin and header buttons; data.txt shows none (header buttons are drawn by the window)", .disabled("BACKLOG: needs a UI scenario test (the pane header is part of the window)"))
func headerButtonsOnlyForJSON() {}

// clear-clause: json-folding#3.1
@Test("json-folding#3.1: typing in the pane tells the folding the edited range and the new length before, and afterwards")
func typingTellsFolding() {
    let folding = FakeFolding()
    let h = PaneHarness(text: T1, settings: jsonSettings(), folding: folding)
    h.focus()
    h.type("x", replacing: NSRange(location: 0, length: 0))
    h.type("", replacing: NSRange(location: 5, length: 1))
    h.type("yz", replacing: NSRange(location: 8, length: 2))
    #expect(folding.willChange.map(\.range) == [NSRange(location: 0, length: 0), NSRange(location: 5, length: 1), NSRange(location: 8, length: 2)],
            "clause 3.1: expected the edited ranges to be reported, got \(folding.willChange.map(\.range))")
    #expect(folding.willChange.map(\.replacementLength) == [1, 0, 2], "clause 3.1: expected replacement lengths [1, 0, 2], got \(folding.willChange.map(\.replacementLength))")
    #expect(folding.didChangeCount == 3, "clause 3.1: expected textDidChange after each edit, got \(folding.didChangeCount)")
}

// clear-clause: json-folding#3.1
@Test("json-folding#3.1: with the real folding, typing before a folded block moves its fold; typing inside unfolds it")
func realFoldsFollowTyping() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    let folding = JSONFoldingUnit.makeFolding(model: model)
    let h = PaneHarness(text: T1, settings: jsonSettings(), folding: folding)
    h.focus()
    folding.foldAll()
    #expect(model.folds == [JSONFold(open: 9, close: 26)], "test set-up: expected (9, 26) folded, got \(model.folds)")
    h.type(" ", replacing: NSRange(location: 0, length: 0))
    #expect(model.folds == [JSONFold(open: 10, close: 27)], "clause 3.1: expected the fold to move to (10, 27), got \(model.folds)")
    h.type("q", replacing: NSRange(location: 26, length: 0))
    #expect(model.folds.isEmpty, "clause 3.1: expected the fold to unfold when typing inside it, got \(model.folds)")
}

// clear-clause: json-folding#2.7
@Test("json-folding#2.7: folding in the pane doesn't change the text, add an undo step or report an edit")
func foldingDoesNotEdit() {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    let folding = JSONFoldingUnit.makeFolding(model: model)
    let h = PaneHarness(text: T1, settings: jsonSettings(), folding: folding)
    h.focus()
    folding.foldAll()
    h.closeUndoGroup()
    #expect(h.editor.text == T1, "clause 2.7: expected the text unchanged, got \(h.editor.text.debugDescription)")
    #expect(h.textView.undoManager?.canUndo != true, "clause 2.7: expected no undo step")
    #expect(h.reportedTexts.isEmpty, "clause 2.7: expected no report, got \(h.reportedTexts)")
    let pb = NSPasteboard(name: NSPasteboard.Name("clear-audit-\(UUID().uuidString)"))
    h.textView.setSelectedRange(NSRange(location: 0, length: (T1 as NSString).length))
    pb.clearContents()
    _ = h.textView.writeSelection(to: pb, types: [.string])
    #expect(pb.string(forType: .string) == T1, "clause 2.7: expected the clipboard to hold T1 exactly, got \(String(describing: pb.string(forType: .string)))")
}

// clear-clause: json-folding#4.1
@Test("json-folding#4.1: find selecting a match unfolds the fold that hides it; T1 with Fold All, find `1` → (9, 26) unfolds")
func findUnfoldsHidingFold() async {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    let folding = JSONFoldingUnit.makeFolding(model: model)
    let h = PaneHarness(text: T1, settings: jsonSettings(), folding: folding)
    folding.foldAll()
    #expect(model.folds == [JSONFold(open: 9, close: 26)], "test set-up: expected (9, 26) folded")
    let result = await h.editor.find(FindSearch(query: "1", isRegex: false, matchCase: true, mode: .contains))
    #expect(result.count >= 1, "test set-up: expected a match")
    #expect(model.folds.isEmpty, "clause 4.1: expected the fold hiding the match to unfold, got \(model.folds)")
    #expect(h.textView.selectedRange() == NSRange(location: 15, length: 1), "clause 4.1: expected the match at 15 selected, got \(h.textView.selectedRange())")
}

// clear-clause: json-folding#4.1
@Test("json-folding#4.1: a match on the closing bracket of a folded block, or elsewhere, leaves folds alone")
func findLeavesOtherFolds() async {
    let model = JSONFoldingUnit.makeFoldModel(text: T1)
    let folding = JSONFoldingUnit.makeFolding(model: model)
    let h = PaneHarness(text: T1, settings: jsonSettings(), folding: folding)
    folding.foldAll()
    _ = await h.editor.find(FindSearch(query: "]", isRegex: false, matchCase: true, mode: .contains))
    #expect(model.folds == [JSONFold(open: 9, close: 26)], "clause 4.1: expected (9, 26) to stay folded for a match on its closing bracket, got \(model.folds)")
    _ = await h.editor.find(FindSearch(query: "\"b\"", isRegex: false, matchCase: true, mode: .contains))
    #expect(model.folds == [JSONFold(open: 9, close: 26)], "clause 4.1: expected folds elsewhere to stay folded, got \(model.folds)")
}

// clear-clause: json-folding#4.1
@Test("json-folding#4.1: the pane asks the folding to reveal the selected match")
func findRevealsMatch() async {
    let folding = FakeFolding()
    let h = PaneHarness(text: T1, settings: jsonSettings(), folding: folding)
    _ = await h.editor.find(FindSearch(query: "2", isRegex: false, matchCase: true, mode: .contains))
    #expect(folding.revealed.last == NSRange(location: 21, length: 1), "clause 4.1: expected reveal({21, 1}), got \(String(describing: folding.revealed.last))")
    #expect(h.textView.selectedRange() == NSRange(location: 21, length: 1), "clause 4.1: expected the match selected")
}
