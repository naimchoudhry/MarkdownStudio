// find-replace#4.4, 9.1-9.9, 9.13, 10.1, 10.2, 10.5, 11.1, 11.8, 12.2: the Markdown page's find API (RenderedFindScriptAPI), in a WKWebView.
import Foundation
import Testing
import FindReplaceContract

@Suite("find-replace Markdown page: matching rules and API")
struct DMarkdownPageFindTests {
    typealias H = DMarkdownPage

    /// A caret inside the first paragraph's text at `offset`.
    private func caret(_ h: H, _ offset: Int) async {
        await h.page.call("""
            const t = document.querySelector('p').firstChild; const r = document.createRange();
            r.setStart(t, o); r.collapse(true); const s = getSelection(); s.removeAllRanges(); s.addRange(r); return null
            """, ["o": offset])
    }

    private func count(_ h: H, _ search: FindSearch) async -> Int {
        await h.page.findSearch(search)?.count ?? -1
    }

    // MARK: matching rules

    // clear-clause: find-replace#9.1
    @Test("find-replace#9.1: literal query matches characters as themselves (Markdown page)")
    func literal() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["a.b axb"])
        let n = await count(h, dSearch("a.b"))
        #expect(n == 1, "clause 9.1: `a.b` in \"a.b axb\" expected 1 match, got \(n)")
        let specials = h.isMarkdown ? [".", "?", "(", ")", "{", "}", "|", "^", "$", "+"] : [".", "*", "+", "?", "(", ")", "[", "]", "{", "}", "|", "^", "$", "\\"]
        for ch in specials {
            let text = "x\(ch)y xy x\(ch)y"
            await h.show([text])
            let expected = DMatchOracle.literal(dSearch(ch), in: text).count
            let got = await count(h, dSearch(ch))
            #expect(got == expected, "clause 9.1: query \(ch.debugDescription) in \(text.debugDescription) expected \(expected) matches, got \(got)")
        }
    }

    // clear-clause: find-replace#9.2
    @Test("find-replace#9.2: Match Case off ignores case, on is exact (Markdown page)")
    func caseRules() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["cat CAT Cat"])
        let off = await count(h, dSearch("Cat", matchCase: false))
        let on = await count(h, dSearch("Cat", matchCase: true))
        #expect(off == 3 && on == 1, "clause 9.2: expected 3 matches off and 1 on, got \(off) and \(on)")
        await h.show(["ÉCOLE école"])
        let uni = await count(h, dSearch("école"))
        #expect(uni == 2, "clause 9.2: Unicode case folding expected 2 matches, got \(uni)")
    }

    // clear-clause: find-replace#9.3
    @Test("find-replace#9.3: Contains, Starts With, Ends With and Whole Word (Markdown page)")
    func modes() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["cat concat catalog"])
        let expected: [(FindMode, Int)] = [(.contains, 3), (.startsWith, 2), (.endsWith, 2), (.wholeWord, 1)]
        for (mode, n) in expected {
            let got = await count(h, dSearch("cat", mode: mode))
            #expect(got == n, "clause 9.3: mode \(mode) expected \(n) matches, got \(got)")
        }
        await h.show(["Café cafés _café café2 (café)"])
        let cafe = await count(h, dSearch("café", mode: .wholeWord))
        #expect(cafe == 2, "clause 9.3: whole word café expected 2 matches (offsets 0 and 24), got \(cafe)")
        for (text, query, mode, n) in [("_cat", "cat", FindMode.wholeWord, 0), ("cat1", "cat", .wholeWord, 0), ("écat", "cat", .startsWith, 0), ("日cat", "cat", .startsWith, 0), ("(cat)", "cat", .wholeWord, 1)] {
            await h.show([text])
            let got = await count(h, dSearch(query, mode: mode))
            #expect(got == n, "clause 9.3: \(query) in \(text.debugDescription) mode \(mode) expected \(n), got \(got)")
        }
    }

    // clear-clause: find-replace#9.4
    @Test("find-replace#9.4: no empty matches, no overlap (Markdown page)")
    func emptyAndOverlap() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["baa"])
        var n = await count(h, dSearch("a*", regex: true))
        #expect(n == 1, "clause 9.4: `a*` in baa expected 1 match, got \(n)")
        await h.show(["abc"])
        n = await count(h, dSearch("x?", regex: true))
        #expect(n == 0, "clause 9.4: `x?` in abc expected \"No matches\", got \(n)")
        await h.show(["aaaa"])
        n = await count(h, dSearch("aa"))
        #expect(n == 2, "clause 9.4: aa in aaaa expected 2 matches, got \(n)")
    }

    // clear-clause: find-replace#9.13
    @Test("find-replace#9.13: ^ and $ are line anchors across blocks, . stops at a line break (Markdown page)")
    func anchors() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["a", "b"])
        for (pattern, expected) in [("^b", 1), ("a$", 1), ("^a$", 1), ("^a", 1), ("b$", 1), ("^b$", 1), ("a.b", 0), ("a$\\nb", 1), ("a\\n^b", 1), ("^$", 0)] {
            let n = await count(h, dSearch(pattern, regex: true))
            #expect(n == expected, "clause 9.13: `\(pattern)` over paragraphs a, b expected \(expected) matches, got \(n)")
        }
        await h.show(["b", "a"])
        var n = await count(h, dSearch("b$", regex: true))
        #expect(n == 1, "clause 9.13: `b$` over paragraphs b, a expected 1 match, got \(n)")
        n = await count(h, dSearch("^a", regex: true))
        #expect(n == 1, "clause 9.13: `^a` over paragraphs b, a expected 1 match, got \(n)")
        await h.show(["b"])
        n = await count(h, dSearch("b$", regex: true))
        #expect(n == 1, "clause 9.13: `b$` in b expected 1 match, got \(n)")
        n = await count(h, dSearch("^b", regex: true))
        #expect(n == 1, "clause 9.13: `^b` in b expected 1 match, got \(n)")
        await h.show(["ab"])
        n = await count(h, dSearch("a$", regex: true))
        #expect(n == 0, "clause 9.13: `a$` in ab expected no matches, got \(n)")
        n = await count(h, dSearch("^b", regex: true))
        #expect(n == 0, "clause 9.13: `^b` in ab expected no matches, got \(n)")
    }

    // clear-clause: find-replace#9.13
    @Test("find-replace#9.13: . does not match the line break between blocks, but \\n does (Markdown page)")
    func dotStopsAtBlockBreak() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["ab", "cd"])
        var n = await count(h, dSearch("b.c", regex: true))
        #expect(n == 0, "clause 9.13: `b.c` must not cross the line break between blocks, got \(n)")
        n = await count(h, dSearch("a.*", regex: true))
        #expect(n == 1, "clause 9.13: `a.*` expected 1 match (stops at the line break), got \(n)")
        n = await count(h, dSearch("^.*$", regex: true))
        #expect(n == 2, "clause 9.13: `^.*$` over two paragraphs expected 2 matches (one per line), got \(n)")
        n = await count(h, dSearch("b\\ncd", regex: true))
        #expect(n == 1, "clause 9.13: `b\\ncd` expected 1 match, got \(n)")
    }

    // clear-clause: find-replace#9.13
    @Test("find-replace#9.13: property, line-anchor matches agree with the oracle over 100 generated pages (Markdown page)")
    func anchorsProperty() async {
        let h = await H.make(); defer { h.page.close() }
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        for i in 0..<100 {
            let paragraphs = (0..<g.int(1...3)).map { _ in g.string(from: ["a", "b"], length: 1...3) }
            let items = DLineAnchorOracle.randomItems(&g, allowNewline: false)
            let pattern = DLineAnchorOracle.pattern(items)
            await h.show(paragraphs)
            let got = await count(h, dSearch(pattern, regex: true, matchCase: true))
            let expected = DLineAnchorOracle.matches(items, in: paragraphs.joined(separator: "\n")).count
            #expect(got == expected, "clause 9.13 (seed \(seed), case \(i)): `\(pattern)` over paragraphs \(paragraphs) expected \(expected) matches, got \(got)")
        }
    }

    // clear-clause: find-replace#9.6
    @Test("find-replace#9.6: JavaScript syntax with the Unicode flag (Markdown page)")
    func javascriptSyntax() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["a_b a"])
        let escaped = await h.page.findSearch(dSearch("a\\_b", regex: true))
        #expect(escaped?.error == "Invalid regular expression: invalid escaped character for Unicode pattern" && escaped?.count == 0 && escaped?.current == -1,
                "clause 9.6: `a\\_b` expected the Unicode-pattern error with count 0 and current -1, got \(String(describing: escaped))")
        let inline = await h.page.findSearch(dSearch("(?i)A", regex: true))
        #expect(inline?.error?.hasPrefix("Invalid regular expression") == true, "clause 9.6: `(?i)A` expected invalid, got \(String(describing: inline))")
        let braces = await h.page.findSearch(dSearch("\\u{61}", regex: true))
        #expect(braces?.error == nil && braces?.count == 2, "clause 9.6: `\\u{61}` is valid with the Unicode flag, expected 2 matches, got \(String(describing: braces))")
    }

    // clear-clause: find-replace#4.6
    @Test("find-replace#4.6: the page's own message for an invalid pattern (Markdown page)")
    func invalidMessage() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["a( b"])
        _ = await h.page.findSearch(dSearch("a"))
        let r = await h.page.findSearch(dSearch("a(", regex: true))
        #expect(r?.error == "Invalid regular expression: missing )" && r?.count == 0 && r?.current == -1,
                "clause 4.6: expected \"Invalid regular expression: missing )\" with count 0, current -1, got \(String(describing: r))")
    }

    // clear-clause: find-replace#9.1, find-replace#9.2, find-replace#9.3, find-replace#9.4
    @Test("find-replace#9.3: property, match counts agree with the oracle over 120 generated pages (Markdown page)")
    func countsProperty() async {
        let h = await H.make(); defer { h.page.close() }
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        let alphabet = h.isMarkdown ? dPageMarkdownAlphabet : dPageAlphabet
        for i in 0..<120 {
            let words = (0..<g.int(1...4)).map { _ in g.string(from: alphabet, length: 1...5) }
            let text = words.joined(separator: " ")
            let query = g.string(from: alphabet + [" "], length: 1...3)
            let search = dSearch(query, matchCase: g.bool(), mode: g.pick(FindMode.allCases))
            await h.show([text])
            let got = await count(h, search)
            let a = DMatchOracle.literal(search, in: text, reading: .rejectedDoesNotConsume).count
            let b = DMatchOracle.literal(search, in: text, reading: .filterAfterScan).count
            #expect(got == a || got == b, "clause 9.x (seed \(seed), case \(i)): \(search) in \(text.debugDescription) expected \(a) (or \(b)), got \(got)")
        }
    }

    // clear-clause: find-replace#9.4, find-replace#9.6, find-replace#11.8
    @Test("find-replace#11.8: fuzz, any query returns a FindResult and never throws (Markdown page)")
    func apiFuzz() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["cat dog (x) [y] a.b", "second é paragraph"])
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        let atoms = ["a", "(", ")", "[", "]", "*", "+", "?", "|", "\\", ".", "^", "$", "{", "}", "\\u", "é", "😀", "\\p{L}", "(?<", " "]
        for i in 0..<80 {
            let search = dSearch(g.string(from: atoms, length: 0...4), regex: g.bool(), matchCase: g.bool(), mode: g.pick(FindMode.allCases))
            let r = await h.page.findSearch(search)
            #expect(r != nil, "clause 11.8 (seed \(seed), case \(i)): \(search) did not return a FindResult")
            if let r {
                #expect(r.count >= 0 && r.current >= -1 && r.current < max(r.count, 1) && (r.error == nil || (r.count == 0 && r.current == -1)),
                        "clause 11.8/4.6 (seed \(seed), case \(i)): \(search) gave inconsistent \(r)")
            }
        }
    }

    // MARK: replacement

    private func replaceAllResult(_ h: H, pattern: String, regex: Bool, text: String, replacement: String) async -> (FindResult?, String) {
        await h.show([text])
        _ = await h.page.findSearch(dSearch(pattern, regex: regex, matchCase: true))
        let r = await h.page.findReplaceAll(replacement)
        return (r, await h.documentText())
    }

    // clear-clause: find-replace#9.7
    @Test("find-replace#9.7: a literal replacement is inserted as typed (Markdown page)")
    func literalReplacement() async {
        let h = await H.make(); defer { h.page.close() }
        let replacement = "$1 \\n $$ $& \\\\"
        let (r, text) = await replaceAllResult(h, pattern: "cat", regex: false, text: "a cat b", replacement: replacement)
        #expect(text == "a \(replacement) b" && r?.replaced == 1, "clause 9.7: expected the replacement verbatim, got \(text.debugDescription) \(String(describing: r))")
    }

    // clear-clause: find-replace#9.9
    @Test("find-replace#9.9: regular-expression replacement expansion examples (Markdown page)")
    func expansionExamples() async {
        let h = await H.make(); defer { h.page.close() }
        let table: [(String, String)] = [("$2$1", "ba"), ("$12", ""), ("$3", ""), ("$&!", "ab!"), ("$$", "$"), ("$x", "$x"), ("\\n", "\\n"), ("$01", "a"), ("$0", "ab"), ("x\\", "x\\"), ("$", "$")]
        for (replacement, expected) in table {
            let (_, text) = await replaceAllResult(h, pattern: "(a)(b)", regex: true, text: "ab", replacement: replacement)
            #expect(text == expected, "clause 9.9: replacement \(replacement.debugDescription) expected \(expected.debugDescription), got \(text.debugDescription)")
        }
    }

    // clear-clause: find-replace#9.9
    @Test("find-replace#9.9: property, expansion agrees with the oracle over 100 generated replacements (Markdown page)")
    func expansionProperty() async {
        let h = await H.make(); defer { h.page.close() }
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        let pieces = ["$", "&", "\\", "0", "1", "2", "3", "x", "$$", "$&", "$1", "$2", "é"]
        for i in 0..<100 {
            let replacement = g.string(from: pieces, length: 0...5)
            let expected = DMatchOracle.expandRendered(replacement, groups: ["ab", "a", "b"])
            let (_, text) = await replaceAllResult(h, pattern: "(a)(b)", regex: true, text: "ab", replacement: replacement)
            #expect(text == expected, "clause 9.9 (seed \(seed), case \(i)): replacement \(replacement.debugDescription) expected \(expected.debugDescription), got \(text.debugDescription)")
        }
    }

    // MARK: 4.4 and 11.1

    // clear-clause: find-replace#4.4
    @Test("find-replace#4.4: the current match is the first at or after the last selection, or the first when none (Markdown page)")
    func insertionPoint() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["cat dog cat dog cat"])
        let fresh = await h.page.findSearch(dSearch("cat"))
        #expect(fresh?.current == 0 && fresh?.count == 3, "clause 4.4: with no selection ever made expected \"1 of 3\", got \(String(describing: fresh))")
        for (offset, expected) in [(5, 1), (8, 1), (9, 2), (19, 0), (0, 0)] {
            await caret(h, offset)
            let r = await h.page.findSearch(dSearch("cat"))
            #expect(r?.current == expected && r?.count == 3, "clause 4.4: caret at \(offset) expected current \(expected), got \(String(describing: r))")
        }
    }

    // clear-clause: find-replace#11.1
    @Test("find-replace#11.1: blocks are separated by a line break, inline formatting is not (Markdown page)")
    func blockSeparation() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["end", "start"])
        var r = await h.page.findSearch(dSearch("end start"))
        #expect(r?.count == 0, "clause 11.1: a literal query must not match across two blocks, got \(String(describing: r))")
        r = await h.page.findSearch(dSearch("end\\nstart", regex: true))
        #expect(r?.count == 1, "clause 11.1: `end\\nstart` expected 1 match, got \(String(describing: r))")
        await h.showRich(markdown: "some **bold** text", html: "<!DOCTYPE html><html><body><p>some <b>bold</b> text</p></body></html>")
        r = await h.page.findSearch(dSearch("bold text"))
        #expect(r?.count == 1, "clause 11.1: `bold text` across a formatting boundary expected 1 match, got \(String(describing: r))")
    }

    // MARK: 11.8 the API

    // clear-clause: find-replace#11.8
    @Test("find-replace#11.8: no search, empty query and invalid pattern results (Markdown page)")
    func apiResults() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["cat dog cat"])
        let none = await h.page.findSearch(nil)
        #expect(none == FindResult(count: 0, current: -1, error: nil, replaced: nil), "clause 11.8: findSearch(null) expected count 0, current -1, got \(String(describing: none))")
        let empty = await h.page.findSearch(dSearch(""))
        #expect(empty?.count == 0 && empty?.current == -1 && empty?.error == nil, "clause 11.8: an empty query ends the search, got \(String(describing: empty))")
        let bad = await h.page.findSearch(dSearch("(", regex: true))
        #expect(bad?.count == 0 && bad?.current == -1 && bad?.error != nil, "clause 11.8: an invalid pattern expected count 0, current -1 and an error, got \(String(describing: bad))")
        let ok = await h.page.findSearch(dSearch("cat"))
        #expect(ok?.count == 2 && ok?.current == 0 && ok?.error == nil && ok?.replaced == nil, "clause 11.8: expected {count 2, current 0}, got \(String(describing: ok))")
        let raw = await h.page.string("return typeof findSearch(null) + ',' + typeof findSelect(0) + ',' + typeof findReplace(99, 'x') + ',' + typeof selectedText()")
        #expect(raw == "string,string,string,string", "clause 11.8: every find function returns a string, got \(String(describing: raw))")
    }

    // clear-clause: find-replace#11.8
    @Test("find-replace#11.8: findSelect moves the current match and ignores an index out of range (Markdown page)")
    func selectAPI() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["cat dog cat dog cat"])
        _ = await h.page.findSearch(dSearch("cat"))
        let two = await h.page.findSelect(2)
        #expect(two?.current == 2 && two?.count == 3, "clause 11.8: findSelect(2) expected current 2, got \(String(describing: two))")
        for bad in [3, 99, -1] {
            let r = await h.page.findSelect(bad)
            #expect(r?.current == 2 && r?.count == 3, "clause 11.8: findSelect(\(bad)) is out of range, expected nothing to change, got \(String(describing: r))")
        }
    }

    // clear-clause: find-replace#11.8
    @Test("find-replace#11.8: selectedText returns the page's selection (Markdown page)")
    func selectedTextAPI() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["cat dog cat"])
        let empty = await h.page.selectedText()
        #expect(empty == "", "clause 11.8: with no selection expected \"\", got \(String(describing: empty))")
        await h.page.call("""
            const t = document.querySelector('p').firstChild; const r = document.createRange();
            r.setStart(t, 4); r.setEnd(t, 7); const s = getSelection(); s.removeAllRanges(); s.addRange(r); return null
            """)
        let sel = await h.page.selectedText()
        #expect(sel == "dog", "clause 11.8: expected \"dog\", got \(String(describing: sel))")
    }

    // MARK: 10 highlights

    private struct Highlights: Decodable {
        var find: Int, current: Int, findPriority: Int, currentPriority: Int
        var currentStart: Int?
        var findBackground: String?, currentBackground: String?, currentColor: String?
        var body: String
    }

    private func highlights(_ h: H) async -> Highlights? {
        let text = await h.page.string("""
            const f = CSS.highlights.get('find'), c = CSS.highlights.get('find-current');
            const rules = [];
            const sheets = Array.from(document.styleSheets).concat(Array.from(document.adoptedStyleSheets || []));
            for (const sh of sheets) { let list; try { list = sh.cssRules } catch (e) { continue } for (const r of list) rules.push(r) }
            const rule = (name) => rules.find(r => r.selectorText === '::highlight(' + name + ')');
            const fr = rule('find'), cr = rule('find-current');
            const cur = c ? Array.from(c) : [];
            return JSON.stringify({ find: f ? f.size : 0, current: c ? c.size : 0, findPriority: f ? f.priority : 0, currentPriority: c ? c.priority : 0,
                currentStart: cur.length ? cur[0].startOffset : null,
                findBackground: fr ? fr.style.backgroundColor : null, currentBackground: cr ? cr.style.backgroundColor : null,
                currentColor: cr ? cr.style.color : null, body: document.body.innerHTML })
            """)
        guard let data = text?.data(using: .utf8), let value = try? JSONDecoder().decode(Highlights.self, from: data) else {
            Issue.record("highlight probe failed: \(String(describing: text))")
            return nil
        }
        return value
    }

    // clear-clause: find-replace#10.1
    @Test("find-replace#10.1: every match is highlighted pale, the current one strong, without touching the markup (Markdown page)")
    func highlightsExample() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["cat dog cat dog cat"])
        let before = await highlights(h)
        _ = await h.page.findSearch(dSearch("cat"))
        _ = await h.page.findSelect(1)
        guard let after = await highlights(h) else { return }
        #expect(after.current == 1, "clause 10.1: expected one strong highlight, got \(after.current)")
        #expect(after.find == 3 || after.find == 2, "clause 10.1: expected the pale highlight on every match (3, or 2 besides the current), got \(after.find)")
        if after.find == 3 { #expect(after.currentPriority > after.findPriority, "clause 10.1: the strong highlight must paint over the pale one") }
        #expect(after.findBackground == "rgba(255, 200, 0, 0.35)", "clause 10.1: pale colour expected rgba(255, 200, 0, 0.35), got \(String(describing: after.findBackground))")
        #expect(after.currentBackground == "rgb(255, 200, 0)" && after.currentColor == "rgb(31, 35, 40)",
                "clause 10.1: strong colour expected #FFC800 on #1F2328, got \(String(describing: after.currentBackground)) / \(String(describing: after.currentColor))")
        #expect(after.body == before?.body, "clause 10.1: highlighting must not change the page's markup")
    }

    // clear-clause: find-replace#10.2
    @Test("find-replace#10.2: the strong highlight moves with the current match and is never doubled (Markdown page)")
    func highlightMoves() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["cat dog cat dog cat"])
        _ = await h.page.findSearch(dSearch("cat"))
        var starts: [Int?] = []
        for i in [0, 1, 2, 0] {
            _ = await h.page.findSelect(i)
            let s = await highlights(h)
            #expect(s?.current == 1, "clause 10.2: expected exactly one strong highlight after findSelect(\(i)), got \(String(describing: s?.current))")
            starts.append(s?.currentStart)
        }
        #expect(starts == [0, 8, 16, 0], "clause 10.2: expected the strong highlight at offsets [0, 8, 16, 0], got \(starts)")
    }

    // clear-clause: find-replace#10.5
    @Test("find-replace#10.5: ending the search removes every highlight (Markdown page)")
    func highlightsRemoved() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["cat dog cat"])
        _ = await h.page.findSearch(dSearch("cat"))
        _ = await h.page.findSearch(nil)
        var s = await highlights(h)
        #expect(s?.find == 0 && s?.current == 0, "clause 10.5: findSearch(null) expected no highlights, got \(String(describing: s))")
        _ = await h.page.findSearch(dSearch("cat"))
        _ = await h.page.findSearch(dSearch(""))
        s = await highlights(h)
        #expect(s?.find == 0 && s?.current == 0, "clause 10.5: an empty query expected no highlights, got \(String(describing: s))")
        _ = await h.page.findSearch(dSearch("cat"))
        _ = await h.page.findSearch(dSearch("(", regex: true))
        s = await highlights(h)
        #expect(s?.find == 0 && s?.current == 0, "clause 4.6/10.5: an invalid pattern expected no highlights, got \(String(describing: s))")
    }

    // MARK: 12.2

    // clear-clause: find-replace#12.2
    @Test("find-replace#12.2: new source re-runs the search at once, keeping the index, and posts it (Markdown page)")
    func newSourceRerunsSearch() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["cat dog cat dog cat"])
        _ = await h.page.findSearch(dSearch("cat"))
        _ = await h.page.findSelect(1)
        h.page.clearMessages()
        await h.show(["cat cat cat cat dog"])
        let body = await h.page.waitForMessage(RenderedFindScriptAPI.updateMessage)
        let r = DWebPage.decode(body as? String, "find message")
        #expect(r?.count == 4 && r?.current == 1, "clause 12.2: expected {\"count\":4,\"current\":1}, got \(String(describing: r))")
        h.page.clearMessages()
        await h.show(["dog cat"])
        let body2 = await h.page.waitForMessage(RenderedFindScriptAPI.updateMessage)
        let r2 = DWebPage.decode(body2 as? String, "find message")
        #expect(r2?.count == 1 && r2?.current == 0, "clause 12.2: fewer matches than the index expected the last one {count 1, current 0}, got \(String(describing: r2))")
    }

    // clear-clause: find-replace#12.2
    @Test("find-replace#12.2: nothing is posted when the pattern no longer compiles or no search is active (Markdown page)")
    func noPostWithoutSearch() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["cat dog"])
        h.page.clearMessages()
        await h.show(["cat cat"])
        await h.page.wait(ms: 400)
        #expect(h.page.messages(named: RenderedFindScriptAPI.updateMessage).isEmpty, "clause 12.2: no search is active, expected no find message, got \(h.page.messages(named: RenderedFindScriptAPI.updateMessage))")
        _ = await h.page.findSearch(dSearch("(", regex: true))
        h.page.clearMessages()
        await h.show(["cat dog cat"])
        await h.page.wait(ms: 400)
        #expect(h.page.messages(named: RenderedFindScriptAPI.updateMessage).isEmpty, "clause 12.2: an uncompilable pattern expected no find message, got \(h.page.messages(named: RenderedFindScriptAPI.updateMessage))")
    }

    // clear-clause: find-replace#12.2
    @Test("find-replace#12.2: typing re-runs the search once, after the typing pauses (Markdown page)")
    func typingDebounced() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(["cat dog"])
        _ = await h.page.findSearch(dSearch("cat"))
        h.page.window.makeKeyAndOrderFront(nil)
        h.page.window.makeFirstResponder(h.page.webView)
        await h.page.call("""
            const t = document.querySelector('p').firstChild; const r = document.createRange();
            r.setStart(t, t.length); r.collapse(true); const s = getSelection(); s.removeAllRanges(); s.addRange(r); return null
            """)
        h.page.clearMessages()
        for ch in [" ", "c", "a", "t"] {
            await h.page.call("document.execCommand('insertText', false, ch); return null", ["ch": ch])
            await h.page.wait(ms: 40)
        }
        let early = h.page.messages(named: RenderedFindScriptAPI.updateMessage).count
        #expect(early == 0, "clause 12.2: no search may run while typing continues (40 ms between keys), got \(early) messages")
        let body = await h.page.waitForMessage(RenderedFindScriptAPI.updateMessage)
        let r = DWebPage.decode(body as? String, "find message")
        #expect(r?.count == 2, "clause 12.2: after the pause expected 2 matches, got \(String(describing: r))")
        await h.page.wait(ms: 400)
        #expect(h.page.messages(named: RenderedFindScriptAPI.updateMessage).count == 1,
                "clause 12.2: expected exactly one posted result, got \(h.page.messages(named: RenderedFindScriptAPI.updateMessage).count)")
    }

    // MARK: 10.4 revealing

    private func tallParagraphs() -> [String] { (0..<120).map { "Paragraph \($0) with zq\($0)x and some other words to fill the line." } }

    private func matchTop(_ h: H) async -> Double? {
        await h.page.number("const c = CSS.highlights.get('find-current'); return c ? Array.from(c)[0].getBoundingClientRect().top : null")
    }

    // clear-clause: find-replace#10.4
    @Test("find-replace#10.4: a match outside the view is scrolled to a third of the way down (Markdown page)")
    func revealOutsideView() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(tallParagraphs())
        await h.page.wait(ms: 100)
        _ = await h.page.findSearch(dSearch("zq70x"))
        let top = await matchTop(h)
        let inner = await h.page.number("return window.innerHeight") ?? 0
        #expect(top != nil && abs(top! - inner / 3) < 3, "clause 10.4: expected the match top at \(inner / 3), got \(String(describing: top))")
    }

    // clear-clause: find-replace#10.4
    @Test("find-replace#10.4: a match comfortably in view does not scroll, and nothing is selected in the page (Markdown page)")
    func revealComfortable() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(tallParagraphs())
        await h.page.wait(ms: 100)
        _ = await h.page.findSearch(dSearch("zq70x"))
        await caret(h, 3)
        let selectionBefore = await h.page.string("return getSelection().toString() + '|' + getSelection().rangeCount")
        let y0 = await h.page.number("return window.scrollY")
        let next = await h.page.findSearch(dSearch("zq71x"))
        let y1 = await h.page.number("return window.scrollY")
        #expect(next?.count == 1 && y0 == y1, "clause 10.4: a match already in view expected no scroll, got \(String(describing: y0)) -> \(String(describing: y1))")
        let selectionAfter = await h.page.string("return getSelection().toString() + '|' + getSelection().rangeCount")
        #expect(selectionBefore == selectionAfter, "clause 10.4: the match must not be selected in the page, selection \(String(describing: selectionBefore)) -> \(String(describing: selectionAfter))")
    }

    // clear-clause: find-replace#10.4
    @Test("find-replace#10.4: a match less than 40 points from the top or bottom edge is scrolled (Markdown page)")
    func revealNearEdge() async {
        let h = await H.make(); defer { h.page.close() }
        await h.show(tallParagraphs())
        await h.page.wait(ms: 100)
        _ = await h.page.findSearch(dSearch("zq70x"))
        let inner = await h.page.number("return window.innerHeight") ?? 0
        let top0 = await matchTop(h) ?? 0
        await h.page.call("window.scrollBy(0, d); return null", ["d": top0 - 20])           // match 20 points from the top
        _ = await h.page.findSelect(0)
        var top = await matchTop(h)
        #expect(top != nil && abs(top! - inner / 3) < 3, "clause 10.4: 20 points from the top expected a scroll to \(inner / 3), got \(String(describing: top))")
        let now = await matchTop(h) ?? 0
        await h.page.call("window.scrollBy(0, d); return null", ["d": now - (inner - 20)])  // match 20 points from the bottom
        _ = await h.page.findSelect(0)
        top = await matchTop(h)
        #expect(top != nil && abs(top! - inner / 3) < 3, "clause 10.4: 20 points from the bottom expected a scroll to \(inner / 3), got \(String(describing: top))")
    }
}
