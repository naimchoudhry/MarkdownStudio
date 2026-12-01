import AppKit
import SwiftUI
import Testing
import SourcePane
import SourcePaneContract
import SyntaxColouring
import SyntaxColouringContract

private func swiftSettings(_ language: String? = "swift") -> SourcePaneSettings {
    SourcePaneSettings(zoom: 1, syntaxLanguage: language, background: .plain)
}

// MARK: - 2.1 / 2.2 Colours in the pane

// clear-clause: syntax-colouring#2.1
@Test("syntax-colouring#2.1: the source pane draws each kind with the colours of the table (all 13 kinds)")
func paneUsesTheColourTable() async {
    let kinds = SyntaxTokenKind.allCases
    let tokenizer = FakeTokenizer(fallback: { code in
        // one token per character, kinds in turn
        (0..<code.utf16.count).map { SyntaxToken(range: NSRange(location: $0, length: 1), kind: kinds[$0 % kinds.count]) }
    })
    let text = String(repeating: "x", count: kinds.count)
    let h = PaneHarness(text: text, settings: swiftSettings(), tokenizer: tokenizer)
    await h.settleColouring()
    for (i, kind) in kinds.enumerated() {
        let want = SyntaxColourTable.colours[kind]
        #expect(h.editor.syntaxColour(atCharacter: i) == want, "clause 2.1: expected \(String(describing: want)) for \(kind) at \(i), got \(String(describing: h.editor.syntaxColour(atCharacter: i)))")
    }
}

// clear-clause: syntax-colouring#2.1
@Test("syntax-colouring#2.1: a Swift `let` in light mode is #9B2393 in the pane (the real tokenizer)")
func paneColoursSwiftLet() async {
    let h = PaneHarness(text: "let x = 1", settings: swiftSettings(), tokenizer: SyntaxColouringUnit.makeTokenizer())
    await h.settleColouring()
    let c = h.editor.syntaxColour(atCharacter: 0)
    #expect(c?.light == 0x9B2393 && c?.dark == 0xFF7AB2, "clause 2.1: expected #9B2393 light and #FF7AB2 dark for `let`, got \(String(describing: c))")
    #expect(h.editor.syntaxColour(atCharacter: 3) == nil, "clause 2.1: expected the space left uncoloured")
}

private func solidPixels(_ h: PaneHarness) -> [(r: Int, g: Int, b: Int)] {
    h.textView.needsDisplay = true
    h.layout()
    let view = h.scrollView
    guard let rep = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { return [] }
    view.cacheDisplay(in: view.bounds, to: rep)
    var out: [(Int, Int, Int)] = []
    for y in 0..<rep.pixelsHigh {
        for x in 0..<rep.pixelsWide {
            guard let c = rep.colorAt(x: x, y: y)?.usingColorSpace(.sRGB) else { continue }
            out.append((Int((c.redComponent * 255).rounded()), Int((c.greenComponent * 255).rounded()), Int((c.blueComponent * 255).rounded())))
        }
    }
    return out
}

private func hasPixel(_ pixels: [(r: Int, g: Int, b: Int)], near hex: UInt32, tolerance: Int = 6) -> Bool {
    let r = Int((hex >> 16) & 0xFF), g = Int((hex >> 8) & 0xFF), b = Int(hex & 0xFF)
    return pixels.contains { abs($0.r - r) <= tolerance && abs($0.g - g) <= tolerance && abs($0.b - b) <= tolerance }
}

// clear-clause: syntax-colouring#2.2
@Test("syntax-colouring#2.2: switching the appearance to dark turns the drawn keyword colour from #9B2393 to #FF7AB2, without editing")
func appearanceSwitchRecolours() async {
    let tokenizer = FakeTokenizer(fallback: { code in [SyntaxToken(range: NSRange(location: 0, length: code.utf16.count), kind: .keyword)] })
    let h = PaneHarness(text: String(repeating: "\u{2588}", count: 30), settings: SourcePaneSettings(zoom: 4, syntaxLanguage: "swift", background: .plain),
                        size: NSSize(width: 500, height: 200), tokenizer: tokenizer)
    await h.settleColouring()
    h.window.appearance = NSAppearance(named: .aqua)
    let light = solidPixels(h)
    #expect(hasPixel(light, near: 0x9B2393), "clause 2.2: expected keyword-coloured pixels #9B2393 in light mode")
    #expect(!hasPixel(light, near: 0xFF7AB2), "clause 2.2: expected no dark-mode keyword colour in light mode")
    h.window.appearance = NSAppearance(named: .darkAqua)
    let dark = solidPixels(h)
    #expect(hasPixel(dark, near: 0xFF7AB2), "clause 2.2: expected keyword-coloured pixels #FF7AB2 in dark mode")
    #expect(!hasPixel(dark, near: 0x9B2393, tolerance: 3), "clause 2.2: expected the light keyword colour to be gone in dark mode")
    #expect(h.reportedTexts.isEmpty, "clause 2.2: expected no edit")
}

// MARK: - 3.1 Which language

// clear-clause: syntax-colouring#3.1
@Test("syntax-colouring#3.1: a pane with no language (Markdown, plain text) stays uncoloured and never tokenizes")
func noLanguageNoColour() async {
    let tokenizer = FakeTokenizer()
    let h = PaneHarness(text: "let x\nfunc y", settings: swiftSettings(nil), tokenizer: tokenizer)
    await h.settleColouring()
    h.type("let", replacing: NSRange(location: 0, length: 0))
    await h.settleColouring()
    for i in 0..<h.editor.text.utf16.count {
        #expect(h.editor.syntaxColour(atCharacter: i) == nil, "clause 3.1: expected no colour at \(i)")
    }
    #expect(tokenizer.calls.isEmpty, "clause 3.1: expected the tokenizer not to be called without a language, got \(tokenizer.calls.count) calls")
}

// clear-clause: syntax-colouring#3.1
@Test("syntax-colouring#3.1: swift gives Swift colouring and html gives HTML colouring (the language is passed to the tokenizer)")
func languageIsPassedOn() async {
    let tokenizer = FakeTokenizer()
    let h = PaneHarness(text: "let a", settings: swiftSettings("swift"), tokenizer: tokenizer)
    await h.settleColouring()
    #expect(tokenizer.calls.last?.language == "swift", "clause 3.1: expected the tokenizer to be asked for swift, got \(String(describing: tokenizer.calls.last?.language))")
    h.apply(swiftSettings("html"))
    await h.settleColouring()
    #expect(tokenizer.calls.last?.language == "html", "clause 3.1: expected the tokenizer to be asked for html, got \(String(describing: tokenizer.calls.last?.language))")
}

// clear-clause: syntax-colouring#3.1
@Test("syntax-colouring#3.1: main.swift → Swift, index.html → HTML, notes.md and notes.txt → uncoloured (choosing the language from the file name)", .disabled("BACKLOG: the mapping from file name to language isn't part of the source-pane contract; see report (contract gap)"))
func languageForFileNames() {}

// MARK: - 3.2 Open and language change

// clear-clause: syntax-colouring#3.2
@Test("syntax-colouring#3.2: when the pane opens it colours the whole text")
func opensColoured() async {
    let h = PaneHarness(text: "let a\nlet b\nlet c", settings: swiftSettings())
    await h.settleColouring()
    let keyword = h.syntaxKindColour(.keyword)
    for i in [0, 6, 12] { #expect(h.editor.syntaxColour(atCharacter: i) == keyword, "clause 3.2: expected `let` coloured at \(i)") }
    #expect(h.editor.syntaxColour(atCharacter: 4) == nil, "clause 3.2: expected `a` uncoloured")
}

// clear-clause: syntax-colouring#3.2
@Test("syntax-colouring#3.2: a language change recolours in the new language, and none removes all colours")
func languageChangeRecolours() async {
    let tokenizer = FakeTokenizer(fallback: { _ in [] })
    tokenizer.setHandler(for: "swift") { FakeTokenizer.keywords(["let"])($0) }
    tokenizer.setHandler(for: "python") { FakeTokenizer.keywords(["def"], kind: .function)($0) }
    let h = PaneHarness(text: "let def", settings: swiftSettings(nil), tokenizer: tokenizer)
    await h.settleColouring()
    #expect(h.editor.syntaxColour(atCharacter: 0) == nil, "clause 3.2: expected an uncoloured .txt")
    h.apply(swiftSettings("python"))
    await h.settleColouring()
    #expect(h.editor.syntaxColour(atCharacter: 4) == h.syntaxKindColour(.function), "clause 3.2: expected `def` coloured as Python")
    #expect(h.editor.syntaxColour(atCharacter: 0) == nil, "clause 3.2: expected no colour left from another language at 0")
    h.apply(swiftSettings("swift"))
    await h.settleColouring()
    #expect(h.editor.syntaxColour(atCharacter: 0) == h.syntaxKindColour(.keyword), "clause 3.2: expected `let` coloured as Swift")
    #expect(h.editor.syntaxColour(atCharacter: 4) == nil, "clause 3.2: expected the Python colour at 4 to be gone, got \(String(describing: h.editor.syntaxColour(atCharacter: 4)))")
    h.apply(swiftSettings(nil))
    await h.settleColouring()
    for i in 0..<7 { #expect(h.editor.syntaxColour(atCharacter: i) == nil, "clause 3.2: expected all colours removed when the language becomes none, found one at \(i)") }
}

// MARK: - 3.3 Pause

// clear-clause: syntax-colouring#3.3
@Test("syntax-colouring#3.3: typing `func` one letter per 50 ms → nothing is coloured until 80 ms after the last letter")
func recolouringWaitsForPause() async {
    #expect(SourcePaneLayout.colouringPause == .milliseconds(80), "clause 3.3: expected an 80 ms pause, got \(SourcePaneLayout.colouringPause)")
    let tokenizer = FakeTokenizer()
    let h = PaneHarness(text: "", settings: swiftSettings(), tokenizer: tokenizer)
    await h.settleColouring()
    let baseline = tokenizer.calls.count
    h.focus()
    for ch in "func" {
        h.type(String(ch))
        await h.advance(50)
    }
    #expect(tokenizer.calls.count == baseline, "clause 3.3: expected no recolouring while typing, got \(tokenizer.calls.count - baseline) calls")
    await h.advance(29)
    #expect(tokenizer.calls.count == baseline, "clause 3.3: expected no recolouring 79 ms after the last letter, got \(tokenizer.calls.count - baseline) calls")
    #expect(h.editor.syntaxColour(atCharacter: 0) == nil, "clause 3.3: expected `func` not yet coloured")
    await h.advance(1)
    await h.settleColouring()
    #expect(tokenizer.calls.count == baseline + 1, "clause 3.3: expected exactly one recolouring after the pause, got \(tokenizer.calls.count - baseline)")
    #expect(h.editor.syntaxColour(atCharacter: 0) == h.syntaxKindColour(.keyword), "clause 3.3: expected `func` coloured as a keyword")
}

// clear-clause: syntax-colouring#3.3
@Test("syntax-colouring#3.3: each change restarts the wait")
func changeRestartsWait() async {
    let tokenizer = FakeTokenizer()
    let h = PaneHarness(text: "", settings: swiftSettings(), tokenizer: tokenizer)
    await h.settleColouring()
    let baseline = tokenizer.calls.count
    h.focus()
    h.type("l")
    await h.advance(79)
    h.type("e")
    await h.advance(79)
    #expect(tokenizer.calls.count == baseline, "clause 3.3: expected the second change to restart the 80 ms wait, got \(tokenizer.calls.count - baseline) calls")
    await h.advance(1)
    await h.settleColouring()
    #expect(tokenizer.calls.count == baseline + 1, "clause 3.3: expected one recolouring, got \(tokenizer.calls.count - baseline)")
}

// clear-clause: syntax-colouring#3.3
@Test("syntax-colouring#3.3: each colouring replaces all earlier colours")
func colouringReplacesEarlier() async {
    let h = PaneHarness(text: "let a let", settings: swiftSettings())
    await h.settleColouring()
    #expect(h.editor.syntaxColour(atCharacter: 6) == h.syntaxKindColour(.keyword), "clause 3.3: expected the second `let` coloured")
    h.applyOutside("let a")
    await h.settleColouring()
    #expect(h.editor.syntaxColour(atCharacter: 0) == h.syntaxKindColour(.keyword), "clause 3.3: expected the first `let` still coloured")
    h.applyOutside("a a a")
    await h.settleColouring()
    for i in 0..<5 { #expect(h.editor.syntaxColour(atCharacter: i) == nil, "clause 3.3: expected no stale colour at \(i), got \(String(describing: h.editor.syntaxColour(atCharacter: i)))") }
}

// clear-clause: syntax-colouring#3.3
@Test("syntax-colouring#3.3: deleting a string's closing quote extends the string colour to the end of its line (real tokenizer)")
func deletingClosingQuote() async {
    let text = "let s = \"abc\"\nlet t"
    let h = PaneHarness(text: text, settings: swiftSettings(), tokenizer: SyntaxColouringUnit.makeTokenizer())
    await h.settleColouring()
    let string = h.syntaxKindColour(.string)
    #expect(h.editor.syntaxColour(atCharacter: 12) == string, "clause 3.3: expected the closing quote coloured as a string at first")
    h.focus()
    h.type("", replacing: NSRange(location: 12, length: 1))
    h.textView.layoutManager?.ensureLayout(for: h.textView.textContainer!)
    await h.settleColouring()
    #expect(h.editor.text == "let s = \"abc\nlet t", "clause 3.3: expected the quote deleted, got \(h.editor.text.debugDescription)")
    for i in 8...11 { #expect(h.editor.syntaxColour(atCharacter: i) == string, "clause 3.3: expected the string colour at \(i)") }
    #expect(h.editor.syntaxColour(atCharacter: 13) == h.syntaxKindColour(.keyword), "clause 3.3: expected `let` on the next line to be a keyword, got \(String(describing: h.editor.syntaxColour(atCharacter: 13)))")
}

// clear-clause: syntax-colouring#3.3
@Test("syntax-colouring#3.3: a text of 200,000 units waits 80 ms, one of 200,001 waits 400 ms (largeTextColouringPause)")
func largeTextWaitsLonger() async {
    #expect(SourcePaneLayout.largeTextColouringPause == .milliseconds(400), "clause 3.3: expected 400 ms, got \(SourcePaneLayout.largeTextColouringPause)")
    for (length, pause) in [(SyntaxColouringLimits.backgroundTokenizingLength, 80), (SyntaxColouringLimits.backgroundTokenizingLength + 1, 400)] {
        let base = String(repeating: "abcdefghi\n", count: length / 10) + String(repeating: "a", count: length % 10)
        let tokenizer = FakeTokenizer()
        let h = PaneHarness(text: String(base.dropLast()), settings: swiftSettings(), tokenizer: tokenizer)
        await h.settleColouring()
        let before = tokenizer.calls.count
        h.focus()
        h.type("a", replacing: NSRange(location: length - 1, length: 0))
        #expect(h.editor.text.utf16.count == length, "test set-up: expected \(length) units, got \(h.editor.text.utf16.count)")
        await h.advance(pause - 1)
        try? await Task.sleep(for: .milliseconds(20))
        #expect(tokenizer.calls.count == before, "clause 3.3: expected no colouring \(pause - 1) ms after a change in a \(length)-unit text, got \(tokenizer.calls.count - before) calls")
        await h.advance(1)
        let started = await waitUntil { tokenizer.calls.count == before + 1 }
        #expect(started, "clause 3.3: expected colouring \(pause) ms after a change in a \(length)-unit text")
        await h.settleColouring()
    }
}

// MARK: - 3.4 Large texts in the background

// clear-clause: syntax-colouring#3.4
@Test("syntax-colouring#3.4: 200,000 units are tokenized on the main thread, 200,001 in the background")
func backgroundThreshold() async {
    for (length, onMain) in [(SyntaxColouringLimits.backgroundTokenizingLength, true), (SyntaxColouringLimits.backgroundTokenizingLength + 1, false)] {
        let tokenizer = FakeTokenizer()
        let text = String(repeating: "abcdefghi\n", count: length / 10) + String(repeating: "a", count: length % 10)
        let h = PaneHarness(text: text, settings: swiftSettings(), tokenizer: tokenizer)
        await h.settleColouring()
        let call = tokenizer.calls.last
        #expect(call?.code.utf16.count == length, "test set-up: expected a call for \(length) units, got \(String(describing: call?.code.utf16.count))")
        #expect(call?.onMainThread == onMain, "clause 3.4: expected main thread = \(onMain) for \(length) units, got \(String(describing: call?.onMainThread))")
    }
}

// clear-clause: syntax-colouring#3.4
@Test("syntax-colouring#3.4: a character typed while a large text is tokenized: the stale tokens are dropped and the new text is coloured after 400 ms")
func staleLargeTokensDropped() async {
    let n = SyntaxColouringLimits.backgroundTokenizingLength + 10
    let text = "let " + String(repeating: "abcdefghi\n", count: n / 10)
    let tokenizer = FakeTokenizer()
    tokenizer.holdNextCall()
    let h = PaneHarness(text: text, settings: swiftSettings(), tokenizer: tokenizer)
    await h.advance(400)
    let started = await waitUntil { tokenizer.waitingCount == 1 }
    #expect(started, "test set-up: expected the tokenizer to be running")
    h.focus()
    h.type("x ", replacing: NSRange(location: 0, length: 0))
    tokenizer.release()
    await letThingsHappen()
    #expect(h.editor.syntaxColour(atCharacter: 0) == nil && h.editor.syntaxColour(atCharacter: 2) == nil,
            "clause 3.4: expected the tokens for the old text to be discarded, found a colour")
    await h.settleColouring()
    #expect(h.editor.syntaxColour(atCharacter: 2) == h.syntaxKindColour(.keyword), "clause 3.4: expected `let` at 2 coloured after the pause")
    #expect(h.editor.syntaxColour(atCharacter: 0) == nil, "clause 3.4: expected nothing coloured at 0")
}

// clear-clause: syntax-colouring#3.4
@Test("syntax-colouring#3.4: typing goes on while a large text is tokenized (the main thread isn't blocked)")
func typingDuringLargeTokenizing() async {
    let n = SyntaxColouringLimits.backgroundTokenizingLength + 10
    let tokenizer = FakeTokenizer()
    tokenizer.holdNextCall()
    let h = PaneHarness(text: String(repeating: "abcdefghi\n", count: n / 10), settings: swiftSettings(), tokenizer: tokenizer)
    await h.advance(400)
    let started = await waitUntil { tokenizer.waitingCount == 1 }
    #expect(started, "test set-up: expected the tokenizer to be running")
    h.focus()
    h.type("typed")
    #expect(h.editor.text.hasPrefix("typed") || h.editor.text.contains("typed"), "clause 3.4: expected typing to work during tokenizing")
    #expect(h.reportedTexts.last == h.editor.text, "clause 3.4: expected the typed text reported")
    tokenizer.release()
    await h.settleColouring()
}

// MARK: - 3.5 Too large

// clear-clause: syntax-colouring#3.5
@Test("syntax-colouring#3.5: a text of 20,000,001 units is shown uncoloured and never tokenized; the colours it had are removed")
func tooLargeIsUncoloured() async {
    let limit = SyntaxColouringLimits.maximumColouredLength
    let tokenizer = FakeTokenizer(fallback: { code in [SyntaxToken(range: NSRange(location: 0, length: min(3, code.utf16.count)), kind: .keyword)] })
    let h = PaneHarness(text: "let small", settings: swiftSettings(), tokenizer: tokenizer)
    await h.settleColouring()
    #expect(h.editor.syntaxColour(atCharacter: 0) != nil, "test set-up: expected the small text coloured")
    let line = String(repeating: "x", count: 99) + "\n"
    let huge = "let" + String(repeating: line, count: (limit + 1 - 3) / 100) + String(repeating: "x", count: (limit + 1 - 3) % 100)
    #expect(huge.utf16.count == limit + 1, "test set-up: expected \(limit + 1) units, got \(huge.utf16.count)")
    let callsBefore = tokenizer.calls.count
    h.applyOutside(huge)
    await h.advance(400)
    await h.settleColouring()
    #expect(h.editor.syntaxColour(atCharacter: 0) == nil, "clause 3.5: expected the text uncoloured and its old colours removed")
    #expect(!tokenizer.calls.dropFirst(callsBefore).contains { $0.code.utf16.count > limit }, "clause 3.5: expected the oversized text not to be tokenized")
}

// clear-clause: syntax-colouring#3.5
@Test("syntax-colouring#3.5: exactly 20,000,000 units are still coloured")
func exactlyMaximumIsColoured() async {
    let limit = SyntaxColouringLimits.maximumColouredLength
    let tokenizer = FakeTokenizer(fallback: { code in [SyntaxToken(range: NSRange(location: 0, length: min(3, code.utf16.count)), kind: .keyword)] })
    let line = String(repeating: "x", count: 99) + "\n"
    let text = "let" + String(repeating: line, count: (limit - 3) / 100) + String(repeating: "x", count: (limit - 3) % 100)
    #expect(text.utf16.count == limit, "test set-up: expected \(limit) units, got \(text.utf16.count)")
    let h = PaneHarness(text: text, settings: swiftSettings(), tokenizer: tokenizer)
    await h.advance(400)
    await h.settleColouring()
    #expect(h.editor.syntaxColour(atCharacter: 0) == h.syntaxKindColour(.keyword), "clause 3.5: expected exactly 20,000,000 units to be coloured")
}

// MARK: - 3.6 Colouring doesn't touch the text

// clear-clause: syntax-colouring#3.6
@Test("syntax-colouring#3.6: colouring adds no undo step, doesn't report an edit, and leaves the document unedited")
func colouringIsNotAnEdit() async {
    let h = PaneHarness(text: "let a = 1\nlet b", settings: swiftSettings())
    h.focus()
    await h.settleColouring()
    h.closeUndoGroup()
    #expect(h.editor.syntaxColour(atCharacter: 0) != nil, "test set-up: expected the text coloured")
    #expect(h.textView.undoManager?.canUndo != true, "clause 3.6: expected nothing to undo after colouring")
    #expect(h.reportedTexts.isEmpty, "clause 3.6: expected no report, got \(h.reportedTexts)")
}

// clear-clause: syntax-colouring#3.6
@Test("syntax-colouring#3.6: no colour attributes are put into the text, so copying gives plain text")
func copyingGivesPlainText() async {
    let h = PaneHarness(text: "let a = 1", settings: swiftSettings())
    await h.settleColouring()
    let colour = NSColor(srgbRed: 0x9B / 255.0, green: 0x23 / 255.0, blue: 0x93 / 255.0, alpha: 1)
    let storage = h.textView.textStorage!
    for i in 0..<storage.length {
        let fg = storage.attribute(.foregroundColor, at: i, effectiveRange: nil) as? NSColor
        #expect(fg == nil || fg == h.textView.textColor || fg == NSColor.textColor, "clause 3.6: expected no colour attribute in the text at \(i), got \(String(describing: fg)) (\(colour))")
    }
    let pb = NSPasteboard(name: NSPasteboard.Name("clear-audit-\(UUID().uuidString)"))
    h.textView.setSelectedRange(NSRange(location: 0, length: storage.length))
    pb.clearContents()
    _ = h.textView.writeSelection(to: pb, types: [.string, .rtf])
    #expect(pb.string(forType: .string) == "let a = 1", "clause 3.6: expected the plain text to be copied, got \(String(describing: pb.string(forType: .string)))")
    if let rtf = pb.data(forType: .rtf), let attributed = NSAttributedString(rtf: rtf, documentAttributes: nil) {
        var coloured = false
        attributed.enumerateAttribute(.foregroundColor, in: NSRange(location: 0, length: attributed.length)) { v, _, _ in
            if let c = v as? NSColor, c.usingColorSpace(.sRGB)?.redComponent ?? 0 > 0.5, c.usingColorSpace(.sRGB)?.greenComponent ?? 1 < 0.3 { coloured = true }
        }
        #expect(!coloured, "clause 3.6: expected copied text not to carry the syntax colours")
    }
}

// MARK: - 3.7 Never to another text

// clear-clause: syntax-colouring#3.7
@Test("syntax-colouring#3.7: `let a` → `a let` while tokens for `let a` are pending: they're dropped, then `let` at 2 is coloured and `a` at 0 isn't")
func staleTokensNeverApplied() async {
    let tokenizer = FakeTokenizer()
    tokenizer.holdNextCall()
    let h = PaneHarness(text: "let a", settings: swiftSettings(), tokenizer: tokenizer)
    await h.advance(80)
    let held = await waitUntil { tokenizer.waitingCount == 1 }
    #expect(held, "test set-up: expected the tokenizer to be holding the tokens for `let a`")
    h.applyOutside("a let")
    tokenizer.release()
    await letThingsHappen()
    #expect(h.editor.syntaxColour(atCharacter: 0) == nil, "clause 3.7: expected the old tokens not to be drawn at offset 0, got \(String(describing: h.editor.syntaxColour(atCharacter: 0)))")
    await h.settleColouring()
    #expect(h.editor.syntaxColour(atCharacter: 2) == h.syntaxKindColour(.keyword), "clause 3.7: expected `let` at 2 coloured after the pause")
    #expect(h.editor.syntaxColour(atCharacter: 0) == nil, "clause 3.7: expected `a` at 0 uncoloured")
}

// clear-clause: syntax-colouring#3.7
@Test("syntax-colouring#3.7: property: after 60 random edits and settling, the colours are exactly the tokens of the final text")
func coloursAlwaysMatchFinalText() async {
    let seed = auditSeed()
    var rng = SplitMix64(seed: seed)
    let h = PaneHarness(text: "let a", settings: swiftSettings())
    h.focus()
    await h.settleColouring()
    for step in 0..<60 {
        let len = h.editor.text.utf16.count
        let loc = Int.random(in: 0...len, using: &rng)
        let del = Int.random(in: 0...min(2, len - loc), using: &rng)
        let ins = ["let", " ", "a", "func", "\n", ""].randomElement(using: &rng)!
        h.type(ins, replacing: NSRange(location: loc, length: del))
        if Bool.random(using: &rng) { await h.advance(Int.random(in: 0...100, using: &rng)) }
        if step % 5 == 4 {
            await h.settleColouring()
            let text = h.editor.text
            let want = Set(FakeTokenizer.keywords(["let", "func"])(text).flatMap { t in (t.range.location..<(t.range.location + t.range.length)).map { $0 } })
            for i in 0..<text.utf16.count {
                let coloured = h.editor.syntaxColour(atCharacter: i) != nil
                #expect(coloured == want.contains(i), "clause 3.7: expected coloured = \(want.contains(i)) at \(i) in \(text.debugDescription), got \(coloured) (CLEAR_SEED=\(seed))")
            }
        }
    }
}
