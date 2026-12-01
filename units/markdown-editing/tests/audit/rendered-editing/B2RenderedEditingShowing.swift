import Foundation
import Testing
import MarkdownEditingContract
import MarkdownEditing

// rendered-editing, Requirement 1 (the editor page's part) and Requirement 2.

@Suite("rendered-editing: showing the document (editor page)")
@MainActor
struct B2ShowingTests {
    // clear-clause: rendered-editing#1.1
    @Test("rendered-editing#1.1: a document is shown converted, editable (Title 1 and bold)")
    func showsConverted() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("# Hello\n\nSome **bold** text.")
        let h1 = try await page.string("return document.querySelector('#editor h1')?.textContent ?? ''")
        let strong = try await page.string("return document.querySelector('#editor p strong, #editor p b')?.textContent ?? ''")
        let editable = try await page.string("return String(document.getElementById('editor').isContentEditable)")
        #expect(h1 == "Hello", "clause 1.1: expected the Title 1 'Hello', got \(h1.debugDescription)")
        #expect(strong == "bold", "clause 1.1: expected 'bold' in bold, got \(strong.debugDescription)")
        #expect(editable == "true", "clause 1.1: the editor must be editable, got isContentEditable=\(editable)")
    }

    // clear-clause: rendered-editing#1.1
    @Test("rendered-editing#1.1: the shown blocks are the ones Markdown.toHTML gives (same tags and text)")
    func matchesConverter() async throws {
        let page = try await B2EditorPage.make()
        let md = "# T\n\n- a\n- b\n\n1. x\n\n> q\n\n```swift\nlet a = 1\n```\n\nend\n"
        try await page.setMarkdown(md)
        let shown = try await page.string("""
            return JSON.stringify([...document.getElementById('editor').children].map(e => e.tagName + ':' + e.textContent.replace(/\\s+/g, ' ').trim()));
            """)
        let expected = try await page.string("""
            const d = document.createElement('div'); d.innerHTML = Markdown.toHTML(md);
            return JSON.stringify([...d.children].map(e => e.tagName + ':' + e.textContent.replace(/\\s+/g, ' ').trim()));
            """, ["md": md])
        #expect(shown == expected, "clause 1.1: expected the blocks of Markdown.toHTML \(expected), got \(shown)")
    }

    // clear-clause: rendered-editing#1.2
    @Test("rendered-editing#1.2: an empty document is one empty paragraph and writes nothing; typing x writes \"x\\n\"")
    func emptyDocument() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("")
        let html = try await page.editorHTML()
        #expect(html == "<p><br></p>", "clause 1.2: expected <p><br></p>, got \(html.debugDescription)")
        await b2Sleep(350)
        #expect(page.sink.markdown.isEmpty, "clause 1.2: nothing may be written before the user types, got \(page.sink.markdown)")
        try await page.select(.start)
        let mark = page.sink.markdown.count
        try await page.type("x")
        let written = await page.nextWrite(after: mark)
        #expect(written == "x\n", "clause 1.2: expected \"x\\n\", got \(String(describing: written))")
    }

    // clear-clause: rendered-editing#1.6
    @Test("rendered-editing#1.6: setMarkdown records the line count in data-lines")
    func dataLines() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("a\nb\nc")
        let v = try await page.string("return document.getElementById('editor').getAttribute('data-lines') ?? 'none'")
        #expect(v == "3", "clause 1.6: expected data-lines=3, got \(v)")
        try await page.setMarkdown("a")
        let w = try await page.string("return document.getElementById('editor').getAttribute('data-lines') ?? 'none'")
        #expect(w == "1", "clause 1.6: expected data-lines=1 after showing 'a', got \(w)")
    }

    // clear-clause: rendered-editing#1.6
    @Test("rendered-editing#1.6: new text drops the old colouring and find highlights and gets new ones")
    func reappliesColouringAndFind() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("```swift\nlet x = 1\n```\n\nfoo foo\n")
        try await page.frame()
        let first = try await page.string("return JSON.stringify(__b2.highlights())")
        #expect(first.contains("keyword"), "clause 1.6: expected the code block coloured, got \(first)")
        let found = try await page.string("return findSearch({query:'foo', isRegex:false, matchCase:true, mode:'contains'})")
        #expect(found.contains("\"count\":2") || found.contains("\"count\": 2"), "clause 1.6: expected 2 matches for foo, got \(found)")
        try await page.setMarkdown("plain text with no code and one foo\n")
        try await page.frame()
        let after = try await page.string("return JSON.stringify(__b2.highlights())")
        #expect(after == "[]", "clause 1.6: colours of the previous text must be gone, got \(after)")
        let findHits = await b2Wait { page.sink.finds.contains { $0.contains("\"count\":1") || $0.contains("\"count\": 1") } }
        #expect(findHits, "clause 1.6: the active search must run again on the new text (expected a find update with count 1), got \(page.sink.finds)")
        try await page.setMarkdown("```swift\nvar y = 2\n```\n")
        try await page.frame()
        let again = try await page.string("return JSON.stringify(__b2.highlights().map(h => h.kind + ':' + h.text))")
        #expect(again.contains("keyword:var"), "clause 1.6: expected 'var' coloured in the new text, got \(again)")
    }

    // clear-clause: rendered-editing#1.7
    @Test("rendered-editing#1.7: column, font, line height, spell checking and light colours")
    func lightStyle() async throws {
        let page = try await B2EditorPage.make(dark: false, size: CGSize(width: 1400, height: 700))
        try await page.setMarkdown("hello [link](https://example.com)\n\n- [ ] task\n")
        let s = try await page.string("""
            const e = document.getElementById('editor'), cs = getComputedStyle(e), a = e.querySelector('a'), box = e.querySelector('input[type=checkbox]');
            const r = e.getBoundingClientRect();
            return JSON.stringify({ width: r.width, left: r.left, right: innerWidth - r.right, font: cs.fontSize, lh: cs.lineHeight,
              bodyBg: getComputedStyle(document.body).backgroundColor, color: cs.color, link: getComputedStyle(a).color,
              spell: e.spellcheck, accent: box ? getComputedStyle(box).accentColor : 'nobox', family: cs.fontFamily });
            """)
        let o = try JSONSerialization.jsonObject(with: Data(s.utf8)) as! [String: Any]
        #expect((o["width"] as! Double) <= 880.5, "clause 1.7: the column must be at most 880 points wide, got \(o["width"]!)")
        #expect(abs((o["left"] as! Double) - (o["right"] as! Double)) <= 20, "clause 1.7: the column must be centred, margins \(o["left"]!) / \(o["right"]!)")
        #expect(o["font"] as? String == "15px", "clause 1.7: expected font size 15px, got \(o["font"]!)")
        let lh = o["lh"] as? String ?? ""
        #expect(lh == "24px" || lh == "1.6", "clause 1.7: expected line height 1.6 (24px), got \(lh)")
        #expect(o["spell"] as? Bool == true, "clause 1.7: spell checking must be on, got \(o["spell"]!)")
        #expect(o["bodyBg"] as? String == "rgb(255, 255, 255)", "clause 1.7: expected background #ffffff, got \(o["bodyBg"]!)")
        #expect(o["color"] as? String == "rgb(31, 35, 40)", "clause 1.7: expected text #1f2328, got \(o["color"]!)")
        #expect(o["link"] as? String == "rgb(9, 105, 218)", "clause 1.7: expected links #0969da, got \(o["link"]!)")
        #expect(o["accent"] as? String == "rgb(217, 119, 87)", "clause 1.7: expected check boxes #D97757, got \(o["accent"]!)")
    }

    // clear-clause: rendered-editing#1.7
    @Test("rendered-editing#1.7: in Dark Mode the page is dark (background #1e1e1e, text #e6edf3, links #4493f8)")
    func darkStyle() async throws {
        let page = try await B2EditorPage.make(dark: true)
        try await page.setMarkdown("hello [link](https://example.com)\n")
        let s = try await page.string("""
            const e = document.getElementById('editor');
            return JSON.stringify({ bg: getComputedStyle(document.body).backgroundColor, color: getComputedStyle(e).color, link: getComputedStyle(e.querySelector('a')).color });
            """)
        let o = try JSONSerialization.jsonObject(with: Data(s.utf8)) as! [String: String]
        #expect(o["bg"] == "rgb(30, 30, 30)", "clause 1.7: expected background #1e1e1e in Dark Mode, got \(o["bg"] ?? "nil")")
        #expect(o["color"] == "rgb(230, 237, 243)", "clause 1.7: expected text #e6edf3, got \(o["color"] ?? "nil")")
        #expect(o["link"] == "rgb(68, 147, 248)", "clause 1.7: expected links #4493f8, got \(o["link"] ?? "nil")")
    }

    // clear-clause: rendered-editing#1.8
    @Test("rendered-editing#1.8: raw HTML blocks are not editable and keep their source")
    func rawHTML() async throws {
        let page = try await B2EditorPage.make()
        let md = "<div>\nhi\n</div>\n\npara\n"
        try await page.setMarkdown(md)
        let ce = try await page.string("return document.querySelector('#editor .md-raw')?.getAttribute('contenteditable') ?? 'none'")
        #expect(ce == "false", "clause 1.8: the raw block must have contenteditable=false, got \(ce)")
        try await page.select(.caret("para|"))
        let mark = page.sink.markdown.count
        try await page.type("!")
        let got = await page.nextWrite(after: mark)
        #expect(got == "<div>\nhi\n</div>\n\npara!\n", "clause 1.8: expected the raw block unchanged, got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#1.8
    @Test("rendered-editing#1.8: typing with the insertion point next to a raw block never changes its source")
    func rawHTMLUntouched() async throws {
        let page = try await B2EditorPage.make()
        let md = "<div>\nhi\n</div>\n\npara\n"
        try await page.setMarkdown(md)
        try await page.select(.caret("|para"))
        try await page.key("Backspace")
        try await page.type("Z")
        let out = try await page.result(after: page.sink.markdown.count)
        #expect(out.hasPrefix("<div>\nhi\n</div>\n"), "clause 1.8: the raw block's source must stay unchanged, got \(out.debugDescription)")
    }
}

@Suite("rendered-editing: writing edits back (editor page)")
@MainActor
struct B2WritingTests {
    // clear-clause: rendered-editing#2.1
    @Test("rendered-editing#2.1: typing abc quickly writes once, \"xabc\\n\", 120 ms after the last change")
    func debounceExample() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("x")
        try await page.select(.caret("x|"))
        let mark = page.sink.markdown.count
        let clock = ContinuousClock()
        for ch in "abc" { try await page.type(String(ch)); await b2Sleep(10) }
        let lastChange = clock.now
        let got = await page.nextWrite(after: mark, wait: 1500)
        let elapsed = lastChange.duration(to: clock.now)
        #expect(got == "xabc\n", "clause 2.1: expected \"xabc\\n\", got \(String(describing: got))")
        // The write comes at least ~120 ms after the last change (allow for the script round trip).
        #expect(elapsed >= .milliseconds(100), "clause 2.1: written \(elapsed) after the last change, expected about 120 ms")
        await b2Sleep(300)
        #expect(page.sink.markdown.count == mark + 1, "clause 2.1: expected exactly one write, got \(page.sink.markdown.suffix(from: mark))")
    }

    // clear-clause: rendered-editing#2.1
    @Test("rendered-editing#2.1: no write while changes keep coming less than 120 ms apart")
    func noWriteWhileTyping() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("x")
        try await page.select(.caret("x|"))
        let mark = page.sink.markdown.count
        for ch in "abcdefgh" { try await page.type(String(ch)); await b2Sleep(60) }
        let during = page.sink.markdown.count - mark
        #expect(during == 0, "clause 2.1: expected no write while typing every 60 ms, got \(page.sink.markdown.suffix(from: mark))")
        let got = await page.nextWrite(after: mark, wait: 1000)
        #expect(got == "xabcdefgh\n", "clause 2.1: expected \"xabcdefgh\\n\", got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#2.1
    @Test("rendered-editing#2.1: deleting, formatting and ticking a check box write too")
    func otherChangesWrite() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("hello world\n\n- [ ] t\n")
        try await page.select(.select("world"))
        var mark = page.sink.markdown.count
        try await page.key("Backspace")
        var got = await page.nextWrite(after: mark)
        #expect(got?.hasPrefix("hello \n") == true || got?.hasPrefix("hello\n") == true, "clause 2.1: deleting must write, got \(String(describing: got))")
        try await page.select(.select("hello"))
        mark = page.sink.markdown.count
        try await page.command(.bold)
        got = await page.nextWrite(after: mark)
        #expect(got?.contains("**hello**") == true, "clause 2.1: formatting must write, got \(String(describing: got))")
        mark = page.sink.markdown.count
        try await page.js("document.querySelector('#editor input[type=checkbox]').click();")
        got = await page.nextWrite(after: mark)
        #expect(got?.contains("- [x] t") == true, "clause 2.1: ticking a check box must write, got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#2.3
    @Test("rendered-editing#2.3: after Return and typing c, the paragraph b has data-line=4")
    func lineNumbers() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("a\n\nb\n")
        try await page.select(.caret("a|"))
        let mark = page.sink.markdown.count
        try await page.key("Enter")
        try await page.type("c")
        let got = await page.nextWrite(after: mark)
        #expect(got == "a\n\nc\n\nb\n", "clause 2.3: expected \"a\\n\\nc\\n\\nb\\n\", got \(String(describing: got))")
        let line = try await page.string("return [...document.querySelectorAll('#editor > p')].find(p => p.textContent === 'b')?.getAttribute('data-line') ?? 'none'")
        #expect(line == "4", "clause 2.3: expected data-line=4 on 'b', got \(line)")
        let lines = try await page.string("return document.getElementById('editor').getAttribute('data-lines') ?? 'none'")
        #expect(lines == "6", "clause 2.3: expected data-lines=6 (\"a\\n\\nc\\n\\nb\\n\" has 6 lines), got \(lines)")
    }

    // clear-clause: rendered-editing#2.3
    @Test("rendered-editing#2.3: every block's data-line matches its line in the Markdown written (generated edits)")
    func lineNumbersProperty() async throws {
        let seed = b2Seed()
        var rng = B2SplitMix64(seed: seed)
        let page = try await B2EditorPage.make()
        for round in 0..<100 {
            let n = Int.random(in: 1...5, using: &rng)
            var parts: [String] = []
            for i in 0..<n {
                switch Int.random(in: 0..<4, using: &rng) {
                case 0: parts.append("# H\(i)")
                case 1: parts.append("para \(i)")
                case 2: parts.append("- i\(i)\n- j\(i)")
                default: parts.append("> q\(i)")
                }
            }
            try await page.setMarkdown(parts.joined(separator: "\n\n") + "\n")
            try await page.select(.caret("|" + (parts.last!.hasPrefix("# ") ? "H\(n - 1)" : parts.last!.hasPrefix("para") ? "para \(n - 1)" : parts.last!.hasPrefix("- ") ? "i\(n - 1)" : "q\(n - 1)")))
            let mark = page.sink.markdown.count
            try await page.type("Z")
            guard let written = await page.nextWrite(after: mark) else {
                Issue.record("clause 2.3: no write (seed \(seed), round \(round))"); continue
            }
            let mismatch = try await page.string("""
                const lines = md.split('\\n'); const bad = [];
                for (const b of document.getElementById('editor').children) {
                  const l = parseInt(b.getAttribute('data-line')); const f = b.querySelector('li, p') || b; const first = f.textContent.trim().split('\\n')[0];
                  if (isNaN(l) || lines[l] === undefined || !lines[l].includes(first)) bad.push(b.tagName + '@' + b.getAttribute('data-line') + ' ' + first);
                }
                return bad.join('; ');
                """, ["md": written])
            #expect(mismatch.isEmpty, "clause 2.3: block line numbers don't match the written Markdown \(written.debugDescription): \(mismatch) (seed \(seed), round \(round))")
            let dl = try await page.string("return document.getElementById('editor').getAttribute('data-lines')")
            #expect(dl == String(written.split(separator: "\n", omittingEmptySubsequences: false).count), "clause 2.3: data-lines \(dl) doesn't match \(written.debugDescription) (seed \(seed))")
        }
    }

    // clear-clause: rendered-editing#2.4
    @Test("rendered-editing#2.4: a setext title is written in the converter's style")
    func converterStyle() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("Title\n=====\n\nx\n")
        try await page.select(.caret("x|"))
        let mark = page.sink.markdown.count
        try await page.type("y")
        let got = await page.nextWrite(after: mark)
        #expect(got == "# Title\n\nxy\n", "clause 2.4: expected \"# Title\\n\\nxy\\n\", got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#2.4
    @Test("rendered-editing#2.4: whatever is written is exactly Markdown.fromDOM of the editor element")
    func writeIsFromDOM() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("* a\n* b\n\n1) x\n\n__s__ and _e_\n")
        try await page.select(.caret("b|"))
        let mark = page.sink.markdown.count
        try await page.type("!")
        let got = await page.nextWrite(after: mark) ?? "<none>"
        let dom = try await page.fromDOM()
        #expect(got == dom, "clause 2.4: expected the write to equal Markdown.fromDOM \(dom.debugDescription), got \(got.debugDescription)")
    }
}
