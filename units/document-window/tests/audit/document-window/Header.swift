import Foundation
import Testing
import DocumentWindowContract
import DocumentWindow

// Requirement 3: The source pane's header

// clear-clause: document-window#3.1
@Test("document-window#3.1: header height and symbol")
func headerConstants() {
    #expect(DocumentWindowLayout.headerHeight == 36, "clause 3.1: expected 36, got \(DocumentWindowLayout.headerHeight)")
    #expect(DocumentWindowText.headerSymbol == "number", "clause 3.1: expected number, got \(DocumentWindowText.headerSymbol)")
}

// clear-clause: document-window#3.1
@Test("document-window#3.1: header content and order: hide button (two-pane only), format name, buttons, count", .disabled("BACKLOG: needs a UI scenario test"))
func headerContent() {
    // Scenario: notes.md -> [hide button] "Markdown" … "120 words". data.json -> "JSON" … [Fold All] [Unfold All]
    // "40 lines"; no hide button in a one-pane document's header; header 36 points high on the bar background.
}

// clear-clause: document-window#3.2
@Test("document-window#3.2: word count examples")
func wordCountExamples() {
    let cases: [(String, Int)] = [("Hello  world\n", 2), ("", 0), ("**bold** text", 2), ("a\u{00A0}b", 2), ("one", 1)]
    for (text, expected) in cases {
        let actual = DocumentWindowUnit.wordCount(text)
        #expect(actual == expected, "clause 3.2: wordCount(\(text.debugDescription)) expected \(expected), got \(actual)")
    }
}

// clear-clause: document-window#3.2
@Test("document-window#3.2: header shows \"<N> words\" for Markdown, \"1 word\" for exactly one")
func wordHeaderText() {
    let cases: [(String, String)] = [
        ("Hello  world\n", "2 words"), ("", "0 words"), ("**bold** text", "2 words"), ("a\u{00A0}b", "2 words"),
        ("one", "1 word"), ("  one\n", "1 word"), ("one two", "2 words"),
    ]
    for (text, expected) in cases {
        let actual = DocumentWindowUnit.headerCountText(text, kind: .markdown)
        #expect(actual == expected, "clause 3.2: header for \(text.debugDescription) expected \(expected), got \(actual)")
    }
}

// clear-clause: document-window#3.2
@Test("document-window#3.2: never \"1 words\" or \"0 word\"; the header text agrees with the oracle on generated text (property)")
func wordHeaderProperty() {
    var rng = SeededGenerator()
    let seed = rng.seed
    for _ in 0..<300 {
        let text = randomText(&rng)
        let count = oracleWordCount(text)
        let expected = count == 1 ? "1 word" : "\(count) words"
        let actual = DocumentWindowUnit.headerCountText(text, kind: .markdown)
        #expect(actual == expected, "clause 3.2: header for \(text.debugDescription) expected \(expected), got \(actual) (CLEAR_SEED=\(seed))")
        #expect(actual != "1 words" && actual != "0 word", "clause 3.2: forbidden text \(actual) for \(text.debugDescription) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: document-window#3.2
@Test("document-window#3.2: whitespace is Unicode White_Space, in each form")
func wordCountWhitespaceForms() {
    let separators = [" ", "\t", "\n", "\r", "\r\n", "\u{000B}", "\u{000C}", "\u{0085}", "\u{00A0}", "\u{1680}", "\u{2000}", "\u{2003}", "\u{2028}", "\u{2029}", "\u{202F}", "\u{205F}", "\u{3000}"]
    for separator in separators {
        let text = "a\(separator)b"
        let actual = DocumentWindowUnit.wordCount(text)
        #expect(actual == 2, "clause 3.2: wordCount(\(text.debugDescription)) expected 2, got \(actual)")
    }
    for joiner in ["\u{200B}", "\u{FEFF}", "-", "*", "é"] {
        let text = "a\(joiner)b"
        let actual = DocumentWindowUnit.wordCount(text)
        #expect(actual == 1, "clause 3.2: wordCount(\(text.debugDescription)) expected 1, got \(actual)")
    }
}

// clear-clause: document-window#3.2
@Test("document-window#3.2: word count agrees with the oracle on generated text (property)")
func wordCountProperty() {
    var rng = SeededGenerator()
    let seed = rng.seed
    for _ in 0..<300 {
        let text = randomText(&rng)
        let expected = oracleWordCount(text)
        let actual = DocumentWindowUnit.wordCount(text)
        #expect(actual == expected, "clause 3.2: wordCount(\(text.debugDescription)) expected \(expected), got \(actual) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: document-window#3.2
@Test("document-window#3.2: only Markdown counts words; HTML and others count lines")
func wordsOnlyForMarkdown() {
    for kind in [WindowContentKind.html, .json, .text] {
        let actual = DocumentWindowUnit.headerCountText("a b c", kind: kind)
        #expect(actual == "1 line", "clause 3.2/3.3: \(kind) expected 1 line, got \(actual)")
        #expect(!actual.hasSuffix("words"), "clause 3.2: \(kind) must not count words, got \(actual)")
    }
}

// clear-clause: document-window#3.2, document-window#3.3
@Test("document-window#3.2: counting never crashes on arbitrary text (fuzz)")
func countFuzz() {
    var rng = SeededGenerator()
    let seed = rng.seed
    for _ in 0..<300 {
        var text = randomText(&rng, maxLength: 400)
        if Bool.random(using: &rng) {
            var scalars = String.UnicodeScalarView()
            for _ in 0..<Int.random(in: 0...200, using: &rng) {
                if let scalar = Unicode.Scalar(UInt32.random(in: 0...0x10FFFF, using: &rng)) { scalars.append(scalar) }
            }
            text += String(scalars)
        }
        let words = DocumentWindowUnit.wordCount(text)
        let lines = DocumentWindowUnit.lineCount(text)
        #expect(words == oracleWordCount(text), "clause 3.2: fuzz words mismatch for \(text.debugDescription) (CLEAR_SEED=\(seed))")
        #expect(lines == oracleLineCount(text), "clause 3.3: fuzz lines mismatch for \(text.debugDescription) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: document-window#3.3
@Test("document-window#3.3: line count examples")
func lineCountExamples() {
    let cases: [(String, Int)] = [("", 0), ("a", 1), ("a\n", 1), ("a\nb", 2), ("\n", 1), ("a\n\n", 2), ("a\r\nb", 2), ("a\rb", 1)]
    for (text, expected) in cases {
        let actual = DocumentWindowUnit.lineCount(text)
        #expect(actual == expected, "clause 3.3: lineCount(\(text.debugDescription)) expected \(expected), got \(actual)")
    }
}

// clear-clause: document-window#3.3
@Test("document-window#3.3: header shows \"<N> lines\" for HTML, JSON and text, \"1 line\" for exactly one")
func lineHeaderText() {
    let cases: [(String, String)] = [
        ("", "0 lines"), ("a", "1 line"), ("a\nb", "2 lines"), ("a\n", "1 line"), ("a\n\n", "2 lines"), ("\n", "1 line"),
        ("a\r\nb", "2 lines"), ("a\rb", "1 line"),
    ]
    for kind in [WindowContentKind.html, .json, .text] {
        for (text, expected) in cases {
            let actual = DocumentWindowUnit.headerCountText(text, kind: kind)
            #expect(actual == expected, "clause 3.3: \(kind) header for \(text.debugDescription) expected \(expected), got \(actual)")
        }
    }
}

// clear-clause: document-window#3.3
@Test("document-window#3.3: never \"1 lines\" or \"0 line\"; the header text agrees with the oracle on generated text (property)")
func lineHeaderProperty() {
    var rng = SeededGenerator()
    let seed = rng.seed
    for _ in 0..<300 {
        let text = randomText(&rng)
        let count = oracleLineCount(text)
        let expected = count == 1 ? "1 line" : "\(count) lines"
        for kind in [WindowContentKind.html, .json, .text] {
            let actual = DocumentWindowUnit.headerCountText(text, kind: kind)
            #expect(actual == expected, "clause 3.3: \(kind) header for \(text.debugDescription) expected \(expected), got \(actual) (CLEAR_SEED=\(seed))")
            #expect(actual != "1 lines" && actual != "0 line", "clause 3.3: forbidden text \(actual) for \(text.debugDescription) (CLEAR_SEED=\(seed))")
        }
    }
}

// clear-clause: document-window#3.3
@Test("document-window#3.3: a final line feed never starts another line")
func finalLineFeed() {
    var rng = SeededGenerator()
    let seed = rng.seed
    for _ in 0..<120 {
        let body = randomText(&rng).replacingOccurrences(of: "\n", with: "").replacingOccurrences(of: "\r\n", with: "")
        guard !body.isEmpty else { continue }
        let without = DocumentWindowUnit.lineCount(body)
        let with = DocumentWindowUnit.lineCount(body + "\n")
        #expect(with == without, "clause 3.3: lineCount(body + LF) expected \(without), got \(with) for \(body.debugDescription) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: document-window#3.3
@Test("document-window#3.3: line count agrees with the oracle on generated text (property)")
func lineCountProperty() {
    var rng = SeededGenerator()
    let seed = rng.seed
    for _ in 0..<300 {
        let text = randomText(&rng)
        let expected = oracleLineCount(text)
        let actual = DocumentWindowUnit.lineCount(text)
        #expect(actual == expected, "clause 3.3: lineCount(\(text.debugDescription)) expected \(expected), got \(actual) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: document-window#3.4
@Test("document-window#3.4: Fold All and Unfold All titles, symbols and help")
func foldText() {
    #expect(DocumentWindowText.foldAllTitle == "Fold All", "clause 3.4: got \(DocumentWindowText.foldAllTitle)")
    #expect(DocumentWindowText.unfoldAllTitle == "Unfold All", "clause 3.4: got \(DocumentWindowText.unfoldAllTitle)")
    #expect(DocumentWindowText.foldAllHelp == "Collapse every object and array inside the top level", "clause 3.4: got \(DocumentWindowText.foldAllHelp)")
    #expect(DocumentWindowText.unfoldAllHelp == "Expand every collapsed object and array", "clause 3.4: got \(DocumentWindowText.unfoldAllHelp)")
    #expect(DocumentWindowText.foldAllSymbol == "arrow.down.right.and.arrow.up.left", "clause 3.4: got \(DocumentWindowText.foldAllSymbol)")
    #expect(DocumentWindowText.unfoldAllSymbol == "arrow.up.left.and.arrow.down.right", "clause 3.4: got \(DocumentWindowText.unfoldAllSymbol)")
}

// clear-clause: document-window#3.4
@Test("document-window#3.4: the buttons appear for JSON only and call fold / unfold", .disabled("BACKLOG: needs a UI scenario test"))
func foldButtons() {
    // Scenario: data.json -> both buttons before the count; clicking them calls foldAll / unfoldAll.
    // data.yaml, notes.md, page.html -> neither button.
}

// Requirement 4: Toolbar

// clear-clause: document-window#4.1
@Test("document-window#4.1: toolbar order Show File Path, Dark Mode, Zoom, Link Scrolling (two-pane only), Find", .disabled("BACKLOG: needs a UI scenario test"))
func toolbarOrder() {
    // Scenario: notes.md -> five items in that order; main.swift -> four, with no Link Scrolling.
    // (The contract exposes no toolbar model; the toolbar is wired in app/.)
}
