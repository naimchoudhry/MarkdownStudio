import AppKit
import Testing
import FindReplaceContract
import LinkedScrollingContract
import SourcePane
import SourcePaneContract
import SyntaxColouringContract

/// A literal, case-sensitive matcher standing in for find-replace's.
nonisolated struct LiteralMatcher: TextMatching {
    func matches(of search: FindSearch, in text: String) throws(FindError) -> [NSRange] {
        let string = text as NSString
        var result: [NSRange] = []
        var location = 0
        while location < string.length {
            let found = string.range(of: search.query, range: NSRange(location: location, length: string.length - location))
            guard found.location != NSNotFound, found.length > 0 else { break }
            result.append(found)
            location = NSMaxRange(found)
        }
        return result
    }

    func replacementText(forMatchAt range: NSRange, in text: String, search: FindSearch,
                         replacement: String) throws(FindError) -> String { replacement }

    func replacingAll(of search: FindSearch, in text: String,
                      with replacement: String) throws(FindError) -> (text: String, count: Int) {
        let count = try matches(of: search, in: text).count
        return (text.replacingOccurrences(of: search.query, with: replacement), count)
    }
}

/// Marks every `let` as a keyword.
nonisolated struct LetTokenizer: SyntaxTokenizing {
    func tokens(in code: String, language: String) async -> [SyntaxToken] {
        LiteralMatcher().matchesOfLet(in: code).map { SyntaxToken(range: $0, kind: .keyword) }
    }
}

nonisolated extension LiteralMatcher {
    func matchesOfLet(in code: String) -> [NSRange] {
        (try? matches(of: FindSearch(query: "let", isRegex: false, matchCase: true, mode: .contains), in: code)) ?? []
    }
}

@MainActor
struct SourceEditorTests {
    func editor(_ text: String, language: String? = nil, onTextChange: @escaping @MainActor (String) -> Void = { _ in })
        -> any SourceEditorControlling {
        SourcePaneUnit.makeSourceEditor(
            text: text, settings: SourcePaneSettings(syntaxLanguage: language, background: .plain),
            dependencies: SourcePaneDependencies(textMatcher: LiteralMatcher(), tokenizer: LetTokenizer()),
            onTextChange: onTextChange)
    }

    @Test func minimalReplacement() {
        func r(_ a: String, _ b: String) -> [Int]? {
            SourcePaneUnit.minimalReplacement(from: a, to: b).map {
                [$0.range.location, $0.range.length, $0.replacementRange.location, $0.replacementRange.length]
            }
        }
        #expect(r("Hello world", "Hello, world") == [5, 0, 5, 1])
        #expect(r("aaa", "aa") == [2, 1, 2, 0])
        #expect(r("abc", "abc") == nil)
        #expect(r("", "x") == [0, 0, 0, 1])
        #expect(r("a😀b", "a😁b") == [2, 1, 2, 1])
    }

    @Test func lines() {
        #expect(SourcePaneUnit.lineStarts(in: "a\nbc\n") == [0, 2, 5])
        #expect(SourcePaneUnit.lineStarts(in: "") == [0])
        #expect(SourcePaneUnit.lineStarts(in: "a\r\nb") == [0, 3])
        #expect(SourcePaneUnit.lineStarts(in: "a\rb") == [0])
        #expect([0, 1, 2, 5, 99, -1].map { SourcePaneUnit.line(atCharacter: $0, lineStarts: [0, 2, 5]) } == [0, 0, 1, 2, 2, 0])
    }

    @Test func changesFromElsewhere() {
        var reported: [String] = []
        let editor = editor("Hello world, more") { reported.append($0) }
        editor.textView.setSelectedRange(NSRange(location: 13, length: 4))
        editor.update(text: "Hi world, more", settings: SourcePaneSettings(background: .plain))
        #expect(editor.text == "Hi world, more")
        #expect(editor.textView.selectedRange() == NSRange(location: 10, length: 4))
        #expect(reported.isEmpty)

        editor.update(text: "a😀b", settings: SourcePaneSettings(background: .plain))
        editor.update(text: "a😁b", settings: SourcePaneSettings(background: .plain))
        #expect(editor.text == "a😁b")
    }

    @Test func colouring() async {
        let editor = editor("a let", language: "swift")
        await editor.colouringSettled()
        #expect(editor.syntaxColour(atCharacter: 2) == SyntaxColourTable.colours[.keyword])
        #expect(editor.syntaxColour(atCharacter: 0) == nil)
        #expect(editor.textView.undoManager?.canUndo != true)

        editor.update(text: "let a", settings: SourcePaneSettings(syntaxLanguage: "swift", background: .plain))
        await editor.colouringSettled()
        #expect(editor.syntaxColour(atCharacter: 0) == SyntaxColourTable.colours[.keyword])

        editor.update(text: "let a", settings: SourcePaneSettings(syntaxLanguage: nil, background: .plain))
        await editor.colouringSettled()
        #expect(editor.syntaxColour(atCharacter: 0) == nil)
    }

    @Test func findAndReplace() async {
        var reported = ""
        let editor = editor("cat dog cat dog cat") { reported = $0 }
        editor.textView.setSelectedRange(NSRange(location: 5, length: 0))
        let search = FindSearch(query: "cat", isRegex: false, matchCase: true, mode: .contains)
        #expect(await editor.find(search) == FindResult(count: 3, current: 1))
        #expect(await editor.replaceAll(with: "x") == FindResult(count: 0, current: -1, replaced: 3))
        #expect(reported == "x dog x dog x")
        #expect(await editor.find(nil) == FindResult())
    }

    @Test func scrolling() async {
        let editor = editor((0..<300).map { "line \($0)" }.joined(separator: "\n"))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 300), styleMask: [.titled],
                              backing: .buffered, defer: false)
        window.contentView = editor.scrollView
        editor.scrollView.frame = window.contentView!.bounds
        editor.textView.layoutManager?.ensureLayout(for: editor.textView.textContainer!)
        editor.scroll(toLine: 12.5)
        #expect(abs(await editor.currentLine() - 12.5) < 0.01)
        editor.scroll(toLine: -3)
        #expect(await editor.currentLine() == 0)
    }
}
