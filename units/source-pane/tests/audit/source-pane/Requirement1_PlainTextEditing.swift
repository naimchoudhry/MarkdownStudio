import AppKit
import SwiftUI
import Testing
import FindReplaceContract
import SourcePane
import SourcePaneContract

// MARK: - 1.1 Reporting changes

// clear-clause: source-pane#1.1
@Test("source-pane#1.1: typing reports the whole new text, and Undo reports the old one")
func typingAndUndoAreReported() {
    let h = PaneHarness(text: "ab")
    h.focus()
    h.textView.setSelectedRange(NSRange(location: 2, length: 0))
    h.type("c")
    #expect(h.reportedTexts == ["abc"], "clause 1.1: expected [\"abc\"] after typing c, got \(h.reportedTexts)")
    #expect(h.editor.text == "abc", "clause 1.1: expected pane text abc, got \(h.editor.text)")
    h.undo()
    #expect(h.reportedTexts.last == "ab", "clause 1.1: expected the last report to be ab after Undo, got \(String(describing: h.reportedTexts.last))")
    #expect(h.editor.text == "ab", "clause 1.1: expected pane text ab after Undo, got \(h.editor.text)")
}

// clear-clause: source-pane#1.1
@Test("source-pane#1.1: pasting, deleting and replacing text are each reported")
func pasteDeleteReplaceAreReported() {
    let h = PaneHarness(text: "hello")
    h.focus()
    h.type(" world", replacing: NSRange(location: 5, length: 0))
    h.textView.setSelectedRange(NSRange(location: 0, length: 6))
    h.textView.deleteBackward(nil)
    h.type("J", replacing: NSRange(location: 0, length: 1))
    #expect(h.reportedTexts == ["hello world", "world", "Jorld"],
            "clause 1.1: expected [hello world, world, Jorld], got \(h.reportedTexts)")
}

// clear-clause: source-pane#1.1
@Test("source-pane#1.1: nothing is reported when nothing changed")
func nothingChangedNothingReported() async {
    let h = PaneHarness(text: "abc", settings: SourcePaneSettings(zoom: 1, syntaxLanguage: "swift", background: .plain))
    h.focus()
    h.textView.setSelectedRange(NSRange(location: 1, length: 1))
    h.textView.setSelectedRange(NSRange(location: 3, length: 0))
    h.applyOutside("abc")
    h.apply(SourcePaneSettings(zoom: 1.5, syntaxLanguage: "swift", background: .paper))
    h.blur()
    h.focus()
    await h.settleColouring()
    #expect(h.reportedTexts.isEmpty, "clause 1.1: expected no reports when nothing changed, got \(h.reportedTexts)")
}

// clear-clause: source-pane#1.1
@Test("source-pane#1.1: property: after each of 150 random edits the report equals the pane's text and none is skipped")
func randomEditsAreAllReportedWithoutLag() {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    let h = PaneHarness(text: "start")
    h.focus()
    var expectedCount = 0
    for step in 0..<150 {
        let length = h.editor.text.utf16.count
        let loc = Int.random(in: 0...length, using: &rng)
        let len = Int.random(in: 0...min(3, length - loc), using: &rng)
        let ins = randomText(&rng, maxLength: 3, alphabet: ["a", "b", " ", "\n", "é", "😀"])
        if len == 0 && ins.isEmpty { continue }
        let before = h.editor.text
        h.type(ins, replacing: NSRange(location: loc, length: len))
        expectedCount += 1
        if h.editor.text == before { expectedCount -= 1; continue }
        #expect(h.reportedTexts.count == expectedCount,
                "clause 1.1: expected \(expectedCount) reports at step \(step), got \(h.reportedTexts.count) (CLEAR_SEED=\(seed))")
        #expect(h.reportedTexts.last == h.textView.string,
                "clause 1.1: expected the last report to equal the pane text \(h.textView.string.debugDescription), got \(String(describing: h.reportedTexts.last)) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: source-pane#1.1
@Test("source-pane#1.1: a replacement made by find & replace in this pane is reported")
func findReplaceIsReported() async {
    let h = PaneHarness(text: "cat dog cat")
    let search = FindSearch(query: "cat", isRegex: false, matchCase: true, mode: .contains)
    let found = await h.editor.find(search)
    #expect(found.count == 2, "clause 1.1: expected 2 matches, got \(found.count)")
    _ = await h.editor.replaceMatch(at: 0, with: "bird")
    #expect(h.reportedTexts.last == "bird dog cat", "clause 1.1: expected the report bird dog cat after Replace, got \(String(describing: h.reportedTexts.last))")
    _ = await h.editor.replaceAll(with: "fish")
    #expect(h.reportedTexts.last == h.editor.text, "clause 1.1: expected the report to equal the pane text after Replace All, got \(String(describing: h.reportedTexts.last)) vs \(h.editor.text)")
    #expect(h.editor.text == "bird dog fish" || h.editor.text == "bird dog cat".replacingOccurrences(of: "cat", with: "fish"),
            "clause 1.1: expected Replace All to replace the remaining match, got \(h.editor.text)")
}

// clear-clause: source-pane#1.1
@Test("source-pane#1.1: through the SwiftUI view, typing updates the text binding")
func bindingIsUpdated() async {
    _ = NSApplication.shared
    final class Box { var text = "ab" }
    let box = Box()
    let binding = Binding(get: { box.text }, set: { box.text = $0 })
    let deps = SourcePaneDependencies(textMatcher: FakeMatcher(), tokenizer: FakeTokenizer())
    let view = SourcePaneUnit.makeSourceEditorView(text: binding, settings: SourcePaneSettings(background: .plain), dependencies: deps)
    let host = NSHostingView(rootView: view)
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 300), styleMask: [.titled], backing: .buffered, defer: false)
    window.isReleasedWhenClosed = false
    window.contentView = host
    host.layoutSubtreeIfNeeded()
    func findTextView(_ v: NSView) -> NSTextView? {
        if let t = v as? NSTextView { return t }
        for s in v.subviews { if let t = findTextView(s) { return t } }
        return nil
    }
    let ok = await waitUntil { findTextView(host) != nil }
    #expect(ok, "clause 1.1: expected the view to contain a text view")
    guard let tv = findTextView(host) else { return }
    tv.insertText("c", replacementRange: NSRange(location: 2, length: 0))
    let updated = await waitUntil { box.text == "abc" }
    #expect(updated, "clause 1.1: expected the binding to hold abc after typing, got \(box.text)")
}

// clear-clause: source-pane#1.1
@Test("source-pane#1.1: text dragged within the pane is reported", .disabled("BACKLOG: needs a UI scenario test (a drag-and-drop session can't be driven off-screen)"))
func draggedTextIsReported() {}

// MARK: - 1.2 Plain text only

private func richPasteboard(withAttachment: Bool = false) -> NSPasteboard {
    let pb = NSPasteboard(name: NSPasteboard.Name("clear-audit-\(UUID().uuidString)"))
    let attrs: [NSAttributedString.Key: Any] = [
        .font: NSFont.boldSystemFont(ofSize: 24), .foregroundColor: NSColor.red,
        .link: URL(string: "https://example.invalid/")!,
    ]
    let s = NSMutableAttributedString(string: "Hi", attributes: attrs)
    if withAttachment {
        let attachment = NSTextAttachment()
        attachment.fileWrapper = FileWrapper(regularFileWithContents: Data([1, 2, 3]))
        attachment.fileWrapper?.preferredFilename = "x.png"
        s.append(NSAttributedString(attachment: attachment))
    }
    pb.clearContents()
    if withAttachment {
        pb.setData(s.rtfd(from: NSRange(location: 0, length: s.length)), forType: .rtfd)
    } else {
        pb.setData(s.rtf(from: NSRange(location: 0, length: s.length)), forType: .rtf)
        pb.setString("Hi", forType: .string)
    }
    return pb
}

// clear-clause: source-pane#1.2
@Test("source-pane#1.2: pasting bold red 24 pt rich text gives its characters in the pane's own font and colour")
func pastedRichTextIsPlain() {
    let h = PaneHarness(text: "")
    h.focus()
    let pb = richPasteboard()
    let types = pb.types ?? []
    let type: NSPasteboard.PasteboardType = types.contains(.rtf) ? .rtf : .string
    _ = h.textView.readSelection(from: pb, type: type)
    #expect(h.editor.text == "Hi", "clause 1.2: expected the pane text Hi, got \(h.editor.text.debugDescription)")
    #expect(h.reportedTexts.last == "Hi", "clause 1.2: expected the document text Hi, got \(String(describing: h.reportedTexts.last))")
    let storage = h.textView.textStorage!
    for i in 0..<storage.length {
        let attrs = storage.attributes(at: i, effectiveRange: nil)
        let font = attrs[.font] as? NSFont
        #expect(font?.pointSize == 13, "clause 1.2: expected the pane's 13 pt font at \(i), got \(String(describing: font?.pointSize))")
        #expect(font?.fontName == expectedFont(zoom: 1).fontName, "clause 1.2: expected the monospaced font at \(i), got \(String(describing: font?.fontName))")
        #expect(attrs[.link] == nil, "clause 1.2: expected no pasted link at \(i), got \(String(describing: attrs[.link]))")
        let colour = (attrs[.foregroundColor] as? NSColor)
        #expect(colour == nil || colour == h.textView.textColor || colour == NSColor.textColor,
                "clause 1.2: expected the pane's own text colour at \(i), got \(String(describing: colour))")
    }
}

// clear-clause: source-pane#1.2
@Test("source-pane#1.2: an attachment can't be inserted, by paste or by insertText")
func attachmentsCannotBeInserted() {
    let h = PaneHarness(text: "")
    h.focus()
    let pb = richPasteboard(withAttachment: true)
    _ = h.textView.readSelection(from: pb, type: .rtfd)
    #expect(!h.editor.text.contains("\u{FFFC}"), "clause 1.2: expected no U+FFFC after pasting an attachment, got \(h.editor.text.debugDescription)")
    let attachment = NSTextAttachment()
    attachment.fileWrapper = FileWrapper(regularFileWithContents: Data([9]))
    h.textView.insertText(NSAttributedString(attachment: attachment), replacementRange: h.textView.selectedRange())
    #expect(!h.editor.text.contains("\u{FFFC}"), "clause 1.2: expected no U+FFFC after inserting an attachment, got \(h.editor.text.debugDescription)")
    #expect(!h.reportedTexts.contains { $0.contains("\u{FFFC}") }, "clause 1.2: expected no report containing U+FFFC, got \(h.reportedTexts)")
    #expect(!h.textView.isRichText, "clause 1.2: expected isRichText to be false")
    #expect(!h.textView.importsGraphics, "clause 1.2: expected importsGraphics to be false")
}

// clear-clause: source-pane#1.2
@Test("source-pane#1.2: attributed text inserted with a bold red font keeps the pane's font")
func insertedAttributedTextIsPlain() {
    let h = PaneHarness(text: "")
    h.focus()
    let s = NSAttributedString(string: "Hi", attributes: [.font: NSFont.boldSystemFont(ofSize: 24), .foregroundColor: NSColor.red])
    h.textView.insertText(s, replacementRange: h.textView.selectedRange())
    #expect(h.editor.text == "Hi", "clause 1.2: expected Hi, got \(h.editor.text.debugDescription)")
    let attrs = h.textView.textStorage!.attributes(at: 0, effectiveRange: nil)
    #expect((attrs[.font] as? NSFont)?.pointSize == 13, "clause 1.2: expected 13 pt, got \(String(describing: (attrs[.font] as? NSFont)?.pointSize))")
    #expect((attrs[.foregroundColor] as? NSColor) != NSColor.red, "clause 1.2: expected the red colour to be dropped")
}

// MARK: - 1.3 Exactly as typed

// clear-clause: source-pane#1.3
@Test("source-pane#1.3: smart quotes, dashes, text replacement and spelling correction are off")
func substitutionsAreOff() {
    let h = PaneHarness(text: "")
    let tv = h.textView
    #expect(!tv.isAutomaticQuoteSubstitutionEnabled, "clause 1.3: expected smart quotes off")
    #expect(!tv.isAutomaticDashSubstitutionEnabled, "clause 1.3: expected smart dashes off")
    #expect(!tv.isAutomaticTextReplacementEnabled, "clause 1.3: expected text replacement off")
    #expect(!tv.isAutomaticSpellingCorrectionEnabled, "clause 1.3: expected automatic spelling correction off")
}

// clear-clause: source-pane#1.3
@Test("source-pane#1.3: typing \"quote\" -- teh gives exactly that text")
func typedTextIsExact() {
    let h = PaneHarness(text: "")
    h.focus()
    for ch in "\"quote\" -- teh " { h.type(String(ch)) }
    #expect(h.editor.text == "\"quote\" -- teh ", "clause 1.3: expected straight quotes, two hyphens and teh, got \(h.editor.text.debugDescription)")
    #expect(h.reportedTexts.last == "\"quote\" -- teh ", "clause 1.3: expected the same text reported, got \(String(describing: h.reportedTexts.last))")
    h.type("'")
    #expect(h.editor.text.hasSuffix("'") && !h.editor.text.contains("\u{2019}") && !h.editor.text.contains("\u{201C}"),
            "clause 1.3: expected a straight apostrophe, got \(h.editor.text.debugDescription)")
}

// MARK: - 1.4 Undo and Redo

// clear-clause: source-pane#1.4
@Test("source-pane#1.4: a change from the rendered pane is undone by Undo and redone by Redo")
func outsideChangeIsUndoable() {
    let h = PaneHarness(text: "one two")
    h.focus()
    h.applyOutside("one **two**")
    #expect(h.editor.text == "one **two**", "clause 1.4: expected the pane to show one **two**, got \(h.editor.text)")
    h.undo()
    #expect(h.editor.text == "one two", "clause 1.4: expected one two after Undo, got \(h.editor.text)")
    #expect(h.reportedTexts.last == "one two", "clause 1.4: expected the document text one two after Undo, got \(String(describing: h.reportedTexts.last))")
    h.redo()
    #expect(h.editor.text == "one **two**", "clause 1.4: expected one **two** after Redo, got \(h.editor.text)")
    #expect(h.reportedTexts.last == "one **two**", "clause 1.4: expected the document text one **two** after Redo, got \(String(describing: h.reportedTexts.last))")
}

// clear-clause: source-pane#1.4
@Test("source-pane#1.4: every change (outside changes, paste, typing after the caret moves) can be undone back to the start, step by step")
func everyChangeIsUndoable() {
    let h = PaneHarness(text: "a")
    h.focus()
    var states = ["a"]
    // Steps AppKit doesn't merge: a change from elsewhere, a paste, typing at another place, another outside change.
    h.applyOutside("ab")
    h.closeUndoGroup()
    states.append(h.editor.text)
    let pb = NSPasteboard(name: NSPasteboard.Name("clear-audit-\(UUID().uuidString)"))
    pb.clearContents()
    pb.setString("PASTE", forType: .string)
    h.textView.setSelectedRange(NSRange(location: 2, length: 0))
    _ = h.textView.readSelection(from: pb, type: .string)
    h.closeUndoGroup()
    states.append(h.editor.text)
    h.textView.setSelectedRange(NSRange(location: 0, length: 0))
    h.type("X")
    h.closeUndoGroup()
    states.append(h.editor.text)
    h.applyOutside(h.editor.text + "!")
    h.closeUndoGroup()
    states.append(h.editor.text)
    for expected in states.dropLast().reversed() {
        h.undo()
        #expect(h.editor.text == expected, "clause 1.4: expected \(expected) after Undo, got \(h.editor.text)")
    }
    for expected in states.dropFirst() {
        h.redo()
        #expect(h.editor.text == expected, "clause 1.4: expected \(expected) after Redo, got \(h.editor.text)")
    }
}

// clear-clause: source-pane#1.4
@Test("source-pane#1.4: a run of typing is undone and redone as a whole (AppKit merges consecutive typing into one step)")
func typingRunIsUndoable() {
    let h = PaneHarness(text: "a")
    h.focus()
    h.textView.setSelectedRange(NSRange(location: 1, length: 0))
    for s in ["b", "c", "d"] { h.type(s) }
    h.closeUndoGroup()
    #expect(h.editor.text == "abcd", "test set-up: expected abcd, got \(h.editor.text)")
    h.undo()
    #expect(h.editor.text == "a", "clause 1.4: expected the typed run undone back to a, got \(h.editor.text)")
    h.redo()
    #expect(h.editor.text == "abcd", "clause 1.4: expected Redo to bring abcd back, got \(h.editor.text)")
}

// clear-clause: source-pane#1.4
@Test("source-pane#1.4: two typing runs split by moving the insertion point are two steps: `a` + `bc`, click to 0, `x` → xabc; Undo → abc; Undo → a; Redo twice")
func twoTypingRunsAreTwoSteps() {
    let h = PaneHarness(text: "a")
    h.focus()
    h.textView.setSelectedRange(NSRange(location: 1, length: 0))
    for s in ["b", "c"] { h.type(s) }
    h.closeUndoGroup()
    h.textView.setSelectedRange(NSRange(location: 0, length: 0))   // the click
    h.closeUndoGroup()
    h.type("x")
    h.closeUndoGroup()
    #expect(h.editor.text == "xabc", "test set-up: expected xabc, got \(h.editor.text)")
    h.undo()
    #expect(h.editor.text == "abc", "clause 1.4: expected the second run undone alone (abc), got \(h.editor.text)")
    h.undo()
    #expect(h.editor.text == "a", "clause 1.4: expected the first run undone as one step (a), got \(h.editor.text)")
    h.redo()
    #expect(h.editor.text == "abc", "clause 1.4: expected the first run redone as one step (abc), got \(h.editor.text)")
    h.redo()
    #expect(h.editor.text == "xabc", "clause 1.4: expected the second run redone (xabc), got \(h.editor.text)")
}

// clear-clause: source-pane#1.4
@Test("source-pane#1.4: a longer typing run, 40 characters typed one after another, is one Undo step and one Redo step")
func longTypingRunIsOneStep() {
    let h = PaneHarness(text: "start")
    h.focus()
    h.textView.setSelectedRange(NSRange(location: 5, length: 0))
    let typed = String((0..<40).map { Character(UnicodeScalar(97 + $0 % 26)!) })
    for c in typed { h.type(String(c)) }
    h.closeUndoGroup()
    #expect(h.editor.text == "start" + typed, "test set-up: expected the typed text after start, got \(h.editor.text)")
    h.undo()
    #expect(h.editor.text == "start", "clause 1.4: expected one Undo to remove the whole run, got \(h.editor.text)")
    h.redo()
    #expect(h.editor.text == "start" + typed, "clause 1.4: expected one Redo to restore the whole run, got \(h.editor.text)")
}

// clear-clause: source-pane#1.4
@Test("source-pane#1.4: zoom, background and language changes don't lose the undo history")
func undoHistorySurvivesSettingChanges() {
    let h = PaneHarness(text: "x")
    h.focus()
    h.textView.setSelectedRange(NSRange(location: 1, length: 0))
    h.type("y")
    h.closeUndoGroup()
    h.apply(SourcePaneSettings(zoom: 1.5, syntaxLanguage: nil, background: .plain))
    h.apply(SourcePaneSettings(zoom: 1.5, syntaxLanguage: nil, background: .paper))
    h.apply(SourcePaneSettings(zoom: 1.5, syntaxLanguage: "swift", background: .paper))
    #expect(h.textView.undoManager?.canUndo == true, "clause 1.4: expected the undo history to survive")
    h.undo()
    #expect(h.editor.text == "x", "clause 1.4: expected x after Undo, got \(h.editor.text)")
}

// MARK: - 1.5 Font and zoom

// clear-clause: source-pane#1.5
@Test("source-pane#1.5: font is monospaced, regular, 13 pt at zoom 1; 19.5 pt at 1.5; 9.1 pt at 0.7")
func fontSizeFollowsZoom() {
    #expect(SourcePaneLayout.baseFontSize == 13, "clause 1.5: expected baseFontSize 13, got \(SourcePaneLayout.baseFontSize)")
    for (zoom, size) in [(1.0, 13.0), (1.5, 19.5), (0.7, 9.1)] {
        let h = PaneHarness(text: "abc\ndef", settings: SourcePaneSettings(zoom: zoom, background: .plain))
        let storage = h.textView.textStorage!
        for i in 0..<storage.length {
            let font = storage.attribute(.font, at: i, effectiveRange: nil) as? NSFont
            #expect(abs((font?.pointSize ?? 0) - size) < 0.001, "clause 1.5: expected \(size) pt at zoom \(zoom), got \(String(describing: font?.pointSize)) at \(i)")
            #expect(font?.fontName == expectedFont(zoom: zoom).fontName, "clause 1.5: expected the monospaced regular system font, got \(String(describing: font?.fontName))")
            #expect(font?.isFixedPitch == true, "clause 1.5: expected a fixed-pitch font at \(i)")
        }
    }
}

// clear-clause: source-pane#1.5
@Test("source-pane#1.5: when the zoom changes all the text, and text typed afterwards, is at the new size, and the text is unchanged")
func zoomChangeResizesAllText() {
    let h = PaneHarness(text: "abc\ndef\nghi")
    h.focus()
    h.apply(SourcePaneSettings(zoom: 1.5, background: .plain))
    #expect(h.editor.text == "abc\ndef\nghi", "clause 1.5: expected the text unchanged, got \(h.editor.text.debugDescription)")
    h.textView.setSelectedRange(NSRange(location: 3, length: 0))
    h.type("Z")
    h.textView.setSelectedRange(NSRange(location: h.editor.text.utf16.count, length: 0))
    h.type("\nend")
    let storage = h.textView.textStorage!
    for i in 0..<storage.length {
        let font = storage.attribute(.font, at: i, effectiveRange: nil) as? NSFont
        #expect(abs((font?.pointSize ?? 0) - 19.5) < 0.001, "clause 1.5: expected 19.5 pt at \(i), got \(String(describing: font?.pointSize))")
    }
    #expect(h.reportedTexts.count == 2, "clause 1.5: expected only the two typed changes to be reported, got \(h.reportedTexts)")
}

// MARK: - 1.6 Insets

// clear-clause: source-pane#1.6
@Test("source-pane#1.6: text starts 17 pt (12 inset + 5 line padding) from the left edge and 16 pt below the top edge, at zoom 1")
func insetsAtTop() {
    #expect(SourcePaneLayout.horizontalInset == 12 && SourcePaneLayout.linePadding == 5 && SourcePaneLayout.verticalInset == 16,
            "clause 1.6: expected insets 12, line padding 5 and vertical inset 16, got \(SourcePaneLayout.horizontalInset), \(SourcePaneLayout.linePadding), \(SourcePaneLayout.verticalInset)")
    let h = PaneHarness(text: "first line\nsecond")
    h.scrollUser(toY: 0)
    let lm = h.textView.layoutManager!
    let frag = lm.lineFragmentRect(forGlyphAt: 0, effectiveRange: nil)
    let glyphX = lm.location(forGlyphAt: 0).x
    let origin = h.textView.textContainerOrigin
    let visible = h.textView.visibleRect
    let x = origin.x + frag.minX + glyphX - visible.minX
    let y = origin.y + frag.minY - visible.minY
    #expect(abs(x - 17) < 0.5, "clause 1.6: expected the first glyph 17 pt from the left edge, got \(x)")
    #expect(abs(y - 16) < 0.5, "clause 1.6: expected the first line 16 pt below the top edge, got \(y)")
}

// clear-clause: source-pane#1.6
@Test("source-pane#1.6: 16 pt of space remain below the last line, and 17 pt to the right edge of wrapped text")
func insetsAtBottomAndRight() {
    let h = PaneHarness(text: numberedLines(80))
    h.scrollUser(toY: h.maxScrollY)
    let lm = h.textView.layoutManager!
    let last = lm.lineFragmentRect(forGlyphAt: lm.numberOfGlyphs - 1, effectiveRange: nil)
    let bottomGap = h.textView.visibleRect.maxY - (h.textView.textContainerOrigin.y + last.maxY)
    #expect(abs(bottomGap - 16) < 0.5, "clause 1.6: expected 16 pt below the last line when scrolled to the end, got \(bottomGap)")
    let tc = h.textView.textContainer!
    let rightGap = h.textView.bounds.width - (h.textView.textContainerOrigin.x + tc.size.width - tc.lineFragmentPadding)
    #expect(abs(rightGap - 17) < 0.5, "clause 1.6: expected 17 pt between the text's right limit and the right edge, got \(rightGap)")
}

// MARK: - 1.7 Backgrounds

// Displayed sRGB brightness: the view is drawn into a bitmap that is tagged sRGB, so the raw bytes are sRGB values.
// (`bitmapImageRepForCachingDisplay` + `colorAt(...).usingColorSpace(.sRGB)` mis-measures: sRGB 0.14 reads 0.188.)
typealias BackgroundSample = (min: CGFloat, max: CGFloat, pixels: [CGFloat], adjacentDifferent: Double)

@MainActor
private func sampleView(_ view: NSView) -> BackgroundSample {
    let scale = view.window?.backingScaleFactor ?? 2
    let w = Int(view.bounds.width * scale), h = Int(view.bounds.height * scale)
    guard w > 0, h > 0,
          let raw = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: w, pixelsHigh: h, bitsPerSample: 8, samplesPerPixel: 4,
                                     hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0),
          let rep = raw.retagging(with: .sRGB),
          let data = rep.bitmapData else { return (0, 0, [], 0) }
    view.cacheDisplay(in: view.bounds, to: rep)
    var values: [CGFloat] = []
    var different = 0, pairs = 0
    let x0 = Int(Double(w) * 0.4), y0 = Int(Double(h) * 0.5)
    for y in y0..<(y0 + 40) {
        var previous: CGFloat?
        for x in x0..<(x0 + 40) {
            let o = y * rep.bytesPerRow + x * 4
            let b = (CGFloat(data[o]) + CGFloat(data[o + 1]) + CGFloat(data[o + 2])) / (3 * 255)
            values.append(b)
            if let p = previous { pairs += 1; if abs(p - b) > 0.0005 { different += 1 } }
            previous = b
        }
    }
    return (values.min() ?? 0, values.max() ?? 0, values, pairs == 0 ? 0 : Double(different) / Double(pairs))
}

@MainActor
private func sampleBackground(_ h: PaneHarness, appearance: NSAppearance.Name) -> BackgroundSample {
    h.window.appearance = NSAppearance(named: appearance)
    h.textView.needsDisplay = true
    h.scrollView.needsDisplay = true
    h.layout()
    return sampleView(h.scrollView)
}

private final class FlatView: NSView {
    let fill: NSColor
    init(frame: NSRect, fill: NSColor) { self.fill = fill; super.init(frame: frame) }
    required init?(coder: NSCoder) { fatalError() }
    override func draw(_ dirtyRect: NSRect) { fill.setFill(); bounds.fill() }
}

// clear-clause: source-pane#1.7
@Test("source-pane#1.7: reference check: the sampler reads a plain view filled with sRGB 0.14 (and 0.965) as 0.14 (0.965)")
@MainActor
func samplerReadsSRGBCorrectly() {
    for level in [0.14, 0.965] as [CGFloat] {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
        let view = FlatView(frame: NSRect(x: 0, y: 0, width: 300, height: 200), fill: NSColor(srgbRed: level, green: level, blue: level, alpha: 1))
        window.contentView = view
        let s = sampleView(view)
        let mean = s.pixels.reduce(0, +) / CGFloat(max(s.pixels.count, 1))
        #expect(abs(mean - level) < 0.005, "clause 1.7: expected the sampler to read sRGB \(level) as \(level) ± 0.005, got \(mean)")
    }
}

// clear-clause: source-pane#1.7
@Test("source-pane#1.7: the paper background is a light gray of about 96.5% with a fine grain of about ±3.5% in light mode")
func paperLight() {
    let h = PaneHarness(text: "", settings: SourcePaneSettings(background: .paper), size: NSSize(width: 400, height: 300))
    let s = sampleBackground(h, appearance: .aqua)
    #expect(s.min >= 0.965 - 0.035 - 0.02 && s.max <= 0.965 + 0.035 + 0.02,
            "clause 1.7: expected brightness within 96.5% ± 3.5%, got \(s.min) to \(s.max)")
    let mean = s.pixels.reduce(0, +) / CGFloat(max(s.pixels.count, 1))
    #expect(abs(mean - 0.965) < 0.02, "clause 1.7: expected a mean brightness of about 96.5%, got \(mean)")
    #expect(s.max - s.min > 0.01, "clause 1.7: expected a visible grain, got a range of \(s.max - s.min)")
    #expect(s.adjacentDifferent > 0.5, "clause 1.7: expected a fine grain (most neighbouring pixels differ), got \(s.adjacentDifferent)")
}

// clear-clause: source-pane#1.7
@Test("source-pane#1.7: the paper background is a dark gray of about 14% with a grain of about ±3% in dark mode")
func paperDark() {
    let h = PaneHarness(text: "", settings: SourcePaneSettings(background: .paper), size: NSSize(width: 400, height: 300))
    let s = sampleBackground(h, appearance: .darkAqua)
    #expect(s.min >= 0.14 - 0.03 - 0.02 && s.max <= 0.14 + 0.03 + 0.02,
            "clause 1.7: expected brightness within 14% ± 3%, got \(s.min) to \(s.max)")
    let mean = s.pixels.reduce(0, +) / CGFloat(max(s.pixels.count, 1))
    #expect(abs(mean - 0.14) < 0.02, "clause 1.7: expected a mean brightness of about 14%, got \(mean)")
    #expect(s.max - s.min > 0.01, "clause 1.7: expected a visible grain, got a range of \(s.max - s.min)")
}

// clear-clause: source-pane#1.7
@Test("source-pane#1.7: the plain background is the system text background, white in light mode, with no grain")
func plainBackground() {
    let h = PaneHarness(text: "", settings: SourcePaneSettings(background: .plain), size: NSSize(width: 400, height: 300))
    let light = sampleBackground(h, appearance: .aqua)
    #expect(light.min > 0.99 && light.max - light.min < 0.005, "clause 1.7: expected white without grain in light mode, got \(light.min) to \(light.max)")
    let dark = sampleBackground(h, appearance: .darkAqua)
    #expect(dark.max < 0.3 && dark.max - dark.min < 0.005, "clause 1.7: expected a flat dark text background in dark mode, got \(dark.min) to \(dark.max)")
}

// clear-clause: source-pane#1.7
@Test("source-pane#1.7: the grain is the same in two panes and on every redraw (not random per launch or per draw)")
func grainIsDeterministic() {
    let a = PaneHarness(text: "", settings: SourcePaneSettings(background: .paper), size: NSSize(width: 400, height: 300))
    let b = PaneHarness(text: "", settings: SourcePaneSettings(background: .paper), size: NSSize(width: 400, height: 300))
    let sa = sampleBackground(a, appearance: .aqua)
    let sb = sampleBackground(b, appearance: .aqua)
    let sa2 = sampleBackground(a, appearance: .aqua)
    #expect(sa.pixels == sb.pixels, "clause 1.7: expected two panes to draw the same grain")
    #expect(sa.pixels == sa2.pixels, "clause 1.7: expected a redraw to draw the same grain")
}

// clear-clause: source-pane#1.7
@Test("source-pane#1.7: the background follows a switch between light and dark appearance without any other change")
func backgroundFollowsAppearance() {
    let h = PaneHarness(text: "", settings: SourcePaneSettings(background: .paper), size: NSSize(width: 400, height: 300))
    let light = sampleBackground(h, appearance: .aqua)
    let dark = sampleBackground(h, appearance: .darkAqua)
    let light2 = sampleBackground(h, appearance: .aqua)
    #expect(light.max > 0.9, "clause 1.7: expected a light background in light mode, got \(light.max)")
    #expect(dark.max < 0.3, "clause 1.7: expected the dark background after switching to dark mode, got \(dark.max)")
    #expect(light2.min > 0.9, "clause 1.7: expected the light background again after switching back, got \(light2.min)")
}

// clear-clause: source-pane#1.7
@Test("source-pane#1.7: Markdown and HTML documents use paper and every other file plain (names of the two backgrounds)")
func backgroundNames() {
    #expect(SourcePaneBackground.allCases == [.paper, .plain], "clause 1.7: expected exactly paper and plain, got \(SourcePaneBackground.allCases)")
}

// clear-clause: source-pane#1.7
@Test("source-pane#1.7: notes.md and index.html → paper; main.swift, data.json, README → plain (choosing the background from the file name is the app's)", .disabled("BACKLOG: the mapping from file name to background isn't part of the source-pane contract; see report (contract gap)"))
func backgroundForFileNames() {}

// MARK: - 1.8 Changes in place

// clear-clause: source-pane#1.8
@Test("source-pane#1.8: a zoom change keeps the views, the insertion point, and the undo history")
func zoomChangeInPlace() {
    let text = String(repeating: "0123456789", count: 20)
    let h = PaneHarness(text: text)
    h.focus()
    let tv = h.textView, sv = h.scrollView
    h.textView.setSelectedRange(NSRange(location: 120, length: 0))
    h.type("!")
    h.closeUndoGroup()
    h.textView.setSelectedRange(NSRange(location: 120, length: 0))
    h.apply(SourcePaneSettings(zoom: 1.25, background: .plain))
    #expect(h.textView === tv && h.scrollView === sv, "clause 1.8: expected the same text view and scroll view after a zoom change")
    #expect(h.textView.selectedRange() == NSRange(location: 120, length: 0), "clause 1.8: expected the insertion point still at 120, got \(h.textView.selectedRange())")
    h.undo()
    #expect(h.editor.text == text, "clause 1.8: expected Undo to undo the last edit, got \(h.editor.text.count) characters")
}

// clear-clause: source-pane#1.8
@Test("source-pane#1.8: a background or language change keeps text, selection, scroll position and the views")
func backgroundAndLanguageInPlace() {
    let text = numberedLines(200)
    let h = PaneHarness(text: text)
    let tv = h.textView
    h.textView.setSelectedRange(NSRange(location: 40, length: 5))
    h.scrollUser(toY: 500)
    let y = h.scrollY
    h.apply(SourcePaneSettings(zoom: 1, syntaxLanguage: nil, background: .paper))
    h.apply(SourcePaneSettings(zoom: 1, syntaxLanguage: "swift", background: .paper))
    #expect(h.textView === tv, "clause 1.8: expected the same text view")
    #expect(h.editor.text == text, "clause 1.8: expected the text unchanged")
    #expect(h.textView.selectedRange() == NSRange(location: 40, length: 5), "clause 1.8: expected the selection kept, got \(h.textView.selectedRange())")
    #expect(abs(h.scrollY - y) < 0.5, "clause 1.8: expected the scroll position kept at \(y), got \(h.scrollY)")
    #expect(h.reportedTexts.isEmpty, "clause 1.8: expected nothing reported, got \(h.reportedTexts.count) reports")
}

// clear-clause: source-pane#1.8
@Test("source-pane#1.8: a zoom change doesn't scroll to the top")
func zoomChangeDoesNotScrollToTop() {
    let h = PaneHarness(text: numberedLines(300))
    h.scrollUser(toY: 1000)
    h.apply(SourcePaneSettings(zoom: 1.1, background: .plain))
    #expect(h.scrollY > 100, "clause 1.8: expected the pane not to scroll to the top, got scroll offset \(h.scrollY)")
}
