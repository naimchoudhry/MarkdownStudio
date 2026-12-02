import Foundation
import Testing
import MarkdownEditingContract
import MarkdownEditing
import SyntaxColouringContract
import SyntaxColouring

// syntax-colouring, Requirement 4: colouring code blocks in the rendered pane (the editor page's part).
// The page draws each token kind as the CSS custom highlight `syntax-<kind>` (SyntaxScriptAPI.highlightNamePrefix).

private func b2Highlights(_ page: B2EditorPage) async throws -> [String] {
    let s = try await page.string("return JSON.stringify(__b2.highlights().map(h => h.kind + ':' + h.text));")
    return try JSONDecoder().decode([String].self, from: Data(s.utf8))
}

@Suite("syntax-colouring: code blocks in the rendered pane")
@MainActor
struct B2CodeBlockColouringTests {
    // clear-clause: syntax-colouring#4.1
    @Test("syntax-colouring#4.1: a swift block 'let x = 1' colours let as keyword and 1 as number")
    func swiftExample() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("```swift\nlet x = 1\n```\n")
        try await page.frame()
        let h = try await b2Highlights(page)
        #expect(h.contains("keyword:let"), "clause 4.1: expected let in the keyword colour, got \(h)")
        #expect(h.contains("number:1"), "clause 4.1: expected 1 in the number colour, got \(h)")
        #expect(!h.contains { $0.hasSuffix(":x") }, "clause 4.1: x is no token in Swift, got \(h)")
    }

    // clear-clause: syntax-colouring#4.1
    @Test("syntax-colouring#4.1: the language is the first word after the fence, in any case: ```Swift title")
    func firstWordAnyCase() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("```Swift title\nlet x = 1\n```\n")
        try await page.frame()
        let lang = try await page.string("return document.querySelector('#editor pre').getAttribute('data-lang') ?? 'none';")
        #expect(lang == "Swift", "clause 4.1: the block's data-lang must keep the first word, got \(lang)")
        let h = try await b2Highlights(page)
        #expect(h.contains("keyword:let"), "clause 4.1: expected coloured as Swift, got \(h)")
    }

    // clear-clause: syntax-colouring#4.1
    @Test("syntax-colouring#4.1: a block without a language, or with an unknown one, stays uncoloured")
    func noLanguageUncoloured() async throws {
        let page = try await B2EditorPage.make()
        for fence in ["```", "```klingon", "```nosuchlang"] {
            try await page.setMarkdown("\(fence)\nlet x = 1 // c\n```\n")
            try await page.frame()
            let h = try await b2Highlights(page)
            #expect(h.isEmpty, "clause 4.1: \(fence) must stay uncoloured, got \(h)")
        }
    }

    // clear-clause: syntax-colouring#4.1
    @Test("syntax-colouring#4.1: a language-<name> class on the code element names the language", .disabled("BACKLOG: needs a key, visible window (the page recolours after an edit on requestAnimationFrame, which never fires in an occluded window)"))
    func languageClass() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("```\nlet x = 1\n```\n")
        try await page.js("""
            const code = document.querySelector('#editor pre code'); code.classList.add('language-swift');
            document.getElementById('editor').focus();
            const s = getSelection(); s.collapse(code.firstChild, code.firstChild.data.length);
            document.execCommand('insertText', false, ' ');
            await new Promise(r => { setTimeout(r, 100); requestAnimationFrame(() => r()); });
            """)
        let h = try await b2Highlights(page)
        #expect(h.contains("keyword:let"), "clause 4.1: expected let coloured via the language-swift class, got \(h)")
    }

    // clear-clause: syntax-colouring#4.1
    @Test("syntax-colouring#4.1: every known language name and alias colours its keywords, none is guessed for others (generated)")
    func aliasesAndGuessing() async throws {
        let seed = b2Seed()
        var rng = B2SplitMix64(seed: seed)
        let page = try await B2EditorPage.make()
        let known = ["swift", "py", "python3", "js", "ts", "sh", "bash", "html", "css", "c", "cpp", "java", "go", "rust", "ruby", "sql", "yaml", "json", "diff", "SWIFT", "Py"]
        let unknown = ["klingon", "text", "txt", "plain", "markdown", "foo", "swiftt", "pyth"]
        for round in 0..<100 {
            let isKnown = Bool.random(using: &rng)
            let lang = (isKnown ? known : unknown).randomElement(using: &rng)!
            try await page.setMarkdown("```\(lang)\n// c\n\"s\" 12\nlet if\n```\n")
            try await page.frame()
            let h = try await b2Highlights(page)
            let code = "// c\n\"s\" 12\nlet if"
            let tokens = try await page.double("const d = Syntax.language(l); return d ? Syntax.tokenize(code, d).length : -1;", ["l": lang, "code": code])
            if isKnown { #expect(tokens >= 0, "clause 4.1: the tokenizer must know \(lang) (seed \(seed))") }
            else { #expect(tokens < 0, "test set-up: \(lang) is meant to be unknown (seed \(seed))") }
            if tokens > 0 {
                #expect(!h.isEmpty, "clause 4.1: \(lang) is known and its code has \(Int(tokens)) tokens, so it must be coloured (seed \(seed), round \(round))")
            } else {
                #expect(h.isEmpty, "clause 4.1: \(lang) gives no tokens, so nothing may be coloured, got \(h) (seed \(seed), round \(round))")
            }
        }
    }

    // clear-clause: syntax-colouring#4.1
    @Test("syntax-colouring#4.1: the colours drawn are those of SyntaxColourTable, light and dark")
    func coloursMatchTable() async throws {
        let page = try await B2EditorPage.make()
        let s = try await page.string("""
            const out = {};
            const walk = (rules, ctx) => { for (const r of rules) {
              if (r.cssRules && !r.selectorText) walk(r.cssRules, ctx);
              else if (r.selectorText && r.selectorText.includes('::highlight(syntax-')) {
                const kind = r.selectorText.match(/::highlight\\(syntax-([a-z]+)\\)/)[1];
                (out[kind] = out[kind] || []).push(r.cssText);
              } } };
            for (const sheet of document.styleSheets) { try { walk(sheet.cssRules, ''); } catch (e) {} }
            return JSON.stringify(out);
            """)
        let rules = try JSONSerialization.jsonObject(with: Data(s.utf8)) as! [String: [String]]
        func hexes(_ text: String) -> Set<UInt32> {
            var found = Set<UInt32>()
            let rgb = try! NSRegularExpression(pattern: "rgba?\\(\\s*(\\d+)[ ,]+(\\d+)[ ,]+(\\d+)")
            for m in rgb.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                let n = (1...3).map { UInt32((text as NSString).substring(with: m.range(at: $0)))! }
                found.insert(n[0] << 16 | n[1] << 8 | n[2])
            }
            let hex = try! NSRegularExpression(pattern: "#([0-9a-fA-F]{6})\\b")
            for m in hex.matches(in: text, range: NSRange(text.startIndex..., in: text)) {
                found.insert(UInt32((text as NSString).substring(with: m.range(at: 1)), radix: 16)!)
            }
            return found
        }
        for kind in SyntaxTokenKind.allCases {
            let colour = try #require(SyntaxColourTable.colours[kind])
            let drawn = (rules[kind.rawValue] ?? []).reduce(into: Set<UInt32>()) { $0.formUnion(hexes($1)) }
            #expect(drawn.contains(colour.light), "clause 4.1/2.1: \(kind.rawValue) light colour \(String(colour.light, radix: 16)) not found among \(drawn.map { String($0, radix: 16) })")
            #expect(drawn.contains(colour.dark), "clause 4.1/2.1: \(kind.rawValue) dark colour \(String(colour.dark, radix: 16)) not found among \(drawn.map { String($0, radix: 16) })")
        }
    }

    // clear-clause: syntax-colouring#4.2
    @Test("syntax-colouring#4.2: colouring adds no elements or attributes to the code and the Markdown is unchanged")
    func noMarkupAdded() async throws {
        let md = "```swift\nlet x = 1 // note\n```\n"
        let page = try await B2EditorPage.make()
        try await page.setMarkdown(md)
        try await page.frame()
        let h = try await b2Highlights(page)
        #expect(!h.isEmpty, "test set-up: the block must be coloured, got \(h)")
        let shown = try await page.string("return document.querySelector('#editor pre').innerHTML;")
        let plain = try await page.string("const d = document.createElement('div'); d.innerHTML = Markdown.toHTML(md); return d.querySelector('pre').innerHTML;", ["md": md])
        #expect(shown == plain, "clause 4.2: the code's markup must be what the converter wrote: expected \(plain.debugDescription), got \(shown.debugDescription)")
        let out = try await page.fromDOM()
        #expect(out == md, "clause 4.2: the Markdown must be the same as without colouring; expected \(md.debugDescription), got \(out.debugDescription)")
    }

    // clear-clause: syntax-colouring#4.2
    @Test("syntax-colouring#4.2: editing a word in a coloured block changes the Markdown only by that word")
    func editOneWord() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("```swift\nlet value = 1\n```\n")
        try await page.frame()
        try await page.select(.select("value"))
        let mark = page.sink.markdown.count
        try await page.type("other")
        let got = await page.nextWrite(after: mark)
        #expect(got == "```swift\nlet other = 1\n```\n", "clause 4.2: expected only the word to change, got \(String(describing: got))")
    }

    // clear-clause: syntax-colouring#4.3
    @Test("syntax-colouring#4.3: a // comment ends at a line break: '// a' then let b has let as keyword")
    func commentEndsAtLineBreak() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("```swift\n// a\nlet b\n```\n")
        try await page.frame()
        let h = try await b2Highlights(page)
        #expect(h.contains("comment:// a"), "clause 4.3: expected the comment '// a' alone, got \(h)")
        #expect(h.contains("keyword:let"), "clause 4.3: expected let as a keyword after the line break, got \(h)")
    }

    // clear-clause: syntax-colouring#4.3
    @Test("syntax-colouring#4.3: <br> elements inside the code count as line feeds", .disabled("BACKLOG: needs a key, visible window (the page recolours after an edit on requestAnimationFrame, which never fires in an occluded window)"))
    func brIsLineFeed() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("```swift\nx\n```\n")
        try await page.js("""
            const code = document.querySelector('#editor pre code');
            code.innerHTML = '// a<br>let b';
            document.getElementById('editor').focus();
            const s = getSelection(); s.collapse(code.lastChild, code.lastChild.data.length);
            document.execCommand('insertText', false, 'z');
            await new Promise(r => { setTimeout(r, 100); requestAnimationFrame(() => r()); });
            """)
        let h = try await b2Highlights(page)
        #expect(h.contains("comment:// a"), "clause 4.3: the comment must end at the <br>, got \(h)")
        #expect(h.contains("keyword:let"), "clause 4.3: expected let as a keyword after the <br>, got \(h)")
    }

    // clear-clause: syntax-colouring#4.4
    @Test("syntax-colouring#4.4: a rendered page has its code blocks coloured by the next frame")
    func colouredWhenRendered() async throws {
        let page = try await B2EditorPage.make()
        let h = try await page.string("""
            setMarkdown(md);
            await new Promise(r => { setTimeout(r, 100); requestAnimationFrame(() => r()); });
            return JSON.stringify(__b2.highlights().map(h => h.kind + ':' + h.text));
            """, ["md": "```swift\nfunc a() {}\n```\n"])
        #expect(h.contains("keyword:func"), "clause 4.4: expected func coloured by the next frame, got \(h)")
    }

    // clear-clause: syntax-colouring#4.4
    @Test("syntax-colouring#4.4: typing func into a swift block colours it by the next frame drawn", .disabled("BACKLOG: needs a key, visible window (the page recolours after an edit on requestAnimationFrame, which never fires in an occluded window)"))
    func typingFunc() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("```swift\nname\n```\n")
        try await page.frame()
        try await page.select(.caret("|name"))
        let h = try await page.string("""
            document.execCommand('insertText', false, 'func ');
            await new Promise(r => { setTimeout(r, 100); requestAnimationFrame(() => r()); });
            return JSON.stringify(__b2.highlights().map(h => h.kind + ':' + h.text));
            """)
        #expect(h.contains("keyword:func"), "clause 4.4: expected func in the keyword colour at the next frame, got \(h)")
    }

    // clear-clause: syntax-colouring#4.4
    @Test("syntax-colouring#4.4: a page edited while its window is hidden keeps the old colours until the window draws its next frame", .disabled("BACKLOG: needs a key, visible window (hide the window, edit, check the stale colours, show it and check the recolouring on the first frame drawn)"))
    func hiddenWindowRecolouredOnDraw() async throws {
    }

    // clear-clause: syntax-colouring#4.4
    @Test("syntax-colouring#4.4: after random edits every character carries the colour the tokenizer gives it (generated)", .disabled("BACKLOG: needs a key, visible window (the page recolours after an edit on requestAnimationFrame, which never fires in an occluded window)"))
    func colourOnRightCharacters() async throws {
        let seed = b2Seed()
        var rng = B2SplitMix64(seed: seed)
        let page = try await B2EditorPage.make()
        let pieces = ["let ", "var ", "func ", "x", "1", " = ", "\"str\"", "// c\n", "\n", "{ ", "} ", "42", "if ", "return ", "'", "\"", "/* */"]
        for round in 0..<100 {
            var code = ""
            for _ in 0..<Int.random(in: 1...8, using: &rng) { code += pieces.randomElement(using: &rng)! }
            code = code.trimmingCharacters(in: .newlines)
            if code.isEmpty { code = "let a" }
            try await page.setMarkdown("```swift\n\(code)\n```\n")
            try await page.frame()
            // an edit: insert a piece at the start or end of the block
            let piece = pieces.randomElement(using: &rng)!
            let atStart = Bool.random(using: &rng)
            let cov = try await page.string("""
                const code = document.querySelector('#editor pre code');
                document.getElementById('editor').focus();
                const s = getSelection(); const t = code.firstChild;
                s.collapse(t, atStart ? 0 : t.data.length);
                document.execCommand('insertText', false, piece);
                await new Promise(r => { setTimeout(r, 100); requestAnimationFrame(() => r()); });
                return __b2.coverage(document.querySelector('#editor pre'));
                """, ["atStart": atStart, "piece": piece])
            let o = try JSONSerialization.jsonObject(with: Data(cov.utf8)) as! [String: Any]
            let actual = o["actual"] as! [String], expected = o["expected"] as! [String]
            #expect(actual == expected, "clause 4.4: colours on the wrong characters for \(o["text"] ?? "") after inserting \(piece.debugDescription) (seed \(seed), round \(round))\nactual \(actual)\nexpected \(expected)")
        }
    }

    // clear-clause: syntax-colouring#4.4
    @Test("syntax-colouring#4.4: when a page is rendered, every character carries the colour the tokenizer gives it (generated)")
    func colourOnRenderProperty() async throws {
        let seed = b2Seed()
        var rng = B2SplitMix64(seed: seed)
        let page = try await B2EditorPage.make()
        let pieces = ["let ", "var ", "func ", "x", "1", " = ", "\"str\"", "// c\n", "\n", "{ ", "} ", "42", "if ", "return ", "/* */"]
        for round in 0..<100 {
            var code = ""
            for _ in 0..<Int.random(in: 1...8, using: &rng) { code += pieces.randomElement(using: &rng)! }
            code = code.trimmingCharacters(in: .newlines)
            if code.isEmpty { code = "let a" }
            try await page.setMarkdown("```swift\n\(code)\n```\n")
            try await page.frame()
            let cov = try await page.string("return __b2.coverage(document.querySelector('#editor pre'));")
            let o = try JSONSerialization.jsonObject(with: Data(cov.utf8)) as! [String: Any]
            let actual = o["actual"] as! [String], expected = o["expected"] as! [String]
            #expect(actual == expected, "clause 4.4: colours on the wrong characters for \(o["text"] ?? "") (seed \(seed), round \(round))\nactual \(actual)\nexpected \(expected)")
        }
    }

    // clear-clause: syntax-colouring#4.5
    @Test("syntax-colouring#4.5: a read-only page colours its code blocks too")
    func readOnlyColoured() async throws {
        let page = try await B2EditorPage.make(editable: false)
        try await page.setMarkdown("```swift\nlet x = 1\n```\n")
        try await page.frame()
        let h = try await b2Highlights(page)
        #expect(h.contains("keyword:let"), "clause 4.5: a read-only page must colour code, got \(h)")
    }

    // clear-clause: syntax-colouring#4.6
    @Test("syntax-colouring#4.6: searching for let in a coloured block keeps the colours and draws the match above them")
    func findOverColours() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("```swift\nlet x = 1\n```\n")
        try await page.frame()
        let result = try await page.string("return findSearch({query:'let', isRegex:false, matchCase:true, mode:'contains'});")
        #expect(result.contains("\"count\":1") || result.contains("\"count\": 1"), "test set-up: expected one match, got \(result)")
        let s = try await page.string("""
            const syn = [], other = [];
            for (const [name, h] of CSS.highlights) {
              const hit = [...h].some(r => r.toString() === 'let' || r.toString().includes('let'));
              (name.startsWith('syntax-') ? syn : other).push({ name, hit, priority: h.priority || 0, size: h.size });
            }
            return JSON.stringify({ syn, other });
            """)
        let o = try JSONSerialization.jsonObject(with: Data(s.utf8)) as! [String: [[String: Any]]]
        let keyword = o["syn"]!.first { $0["name"] as? String == "syntax-keyword" }
        #expect(keyword != nil && (keyword?["hit"] as? Bool) == true, "clause 4.6: the keyword colour must stay under the find highlight, got \(s)")
        let findHits = o["other"]!.filter { ($0["hit"] as? Bool) == true }
        #expect(!findHits.isEmpty, "clause 4.6: the match must show a find highlight, got \(s)")
        let maxSyntax = o["syn"]!.map { ($0["priority"] as? Double) ?? 0 }.max() ?? 0
        let findPriority = findHits.map { ($0["priority"] as? Double) ?? 0 }.max() ?? 0
        #expect(findPriority > maxSyntax, "clause 4.6: the find highlight (priority \(findPriority)) must be drawn over the code colours (priority \(maxSyntax)), got \(s)")
    }
}
