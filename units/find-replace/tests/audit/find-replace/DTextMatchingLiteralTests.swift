// find-replace#9.1-9.4, 9.7, 9.10, 9.12: the source pane's matching rules over plain text (TextMatching).
import Foundation
import Testing
import FindReplace
import FindReplaceContract

func dSearch(_ query: String, regex: Bool = false, matchCase: Bool = false, mode: FindMode = .contains) -> FindSearch {
    FindSearch(query: query, isRegex: regex, matchCase: matchCase, mode: mode)
}

func dMatches(_ matcher: any TextMatching, _ search: FindSearch, _ text: String, _ clause: String) -> [NSRange] {
    do { return try matcher.matches(of: search, in: text) } catch {
        Issue.record("clause \(clause): matches(of: \(search.query.debugDescription)) threw \(error) for text \(text.debugDescription)")
        return []
    }
}

func dOffsets(_ ranges: [NSRange]) -> [Int] { ranges.map(\.location) }

let dTextAlphabet = ["a", "b", "c", "A", "B", "C", "é", "É", "_", "1", " ", ".", "-", "(", "\n", "😀", "日", "٣", "$"]
let dQueryAlphabet = ["a", "b", "c", "A", "é", "É", "_", "1", " ", ".", "(", "日", "٣", "$", "*", "\\", "["]

@Suite("find-replace TextMatching, literal rules")
struct DTextMatchingLiteralTests {
    let matcher = FindReplaceUnit.makeTextMatcher()

    // clear-clause: find-replace#9.1
    @Test("find-replace#9.1: literal query matches characters as themselves")
    func literalExample() {
        let r = dMatches(matcher, dSearch("a.b"), "a.b axb", "9.1")
        #expect(r == [NSRange(location: 0, length: 3)], "clause 9.1: expected [{0, 3}], got \(r)")
    }

    // clear-clause: find-replace#9.1
    @Test("find-replace#9.1: pattern syntax characters are not special in literal mode")
    func literalSpecials() {
        for ch in [".", "*", "+", "?", "(", ")", "[", "]", "{", "}", "|", "^", "$", "\\"] {
            let text = "x\(ch)y xy x\(ch)y"
            let r = dMatches(matcher, dSearch(ch), text, "9.1")
            let expected = DMatchOracle.literal(dSearch(ch), in: text)
            #expect(r == expected, "clause 9.1: query \(ch.debugDescription) expected \(expected), got \(r)")
            let two = dMatches(matcher, dSearch("\(ch)y"), text, "9.1")
            #expect(two == DMatchOracle.literal(dSearch("\(ch)y"), in: text),
                    "clause 9.1: query \(ch)y expected \(DMatchOracle.literal(dSearch("\(ch)y"), in: text)), got \(two)")
        }
    }

    // clear-clause: find-replace#9.2
    @Test("find-replace#9.2: match case off ignores case, on is exact")
    func caseExample() {
        let off = dMatches(matcher, dSearch("Cat", matchCase: false), "cat CAT Cat", "9.2")
        #expect(off.count == 3, "clause 9.2: expected 3 matches with Match Case off, got \(off)")
        let on = dMatches(matcher, dSearch("Cat", matchCase: true), "cat CAT Cat", "9.2")
        #expect(on == [NSRange(location: 8, length: 3)], "clause 9.2: expected [{8, 3}] with Match Case on, got \(on)")
    }

    // clear-clause: find-replace#9.2
    @Test("find-replace#9.2: case folding is Unicode, and Match Case on never folds")
    func caseUnicode() {
        let off = dMatches(matcher, dSearch("école"), "ÉCOLE école", "9.2")
        #expect(dOffsets(off) == [0, 6], "clause 9.2: expected offsets [0, 6], got \(dOffsets(off))")
        let on = dMatches(matcher, dSearch("école", matchCase: true), "ÉCOLE école", "9.2")
        #expect(dOffsets(on) == [6], "clause 9.2: expected offsets [6] with Match Case on, got \(dOffsets(on))")
    }

    // clear-clause: find-replace#9.3
    @Test("find-replace#9.3: cat/concat/catalog example for every mode")
    func modesExample() {
        let text = "cat concat catalog"
        let expected: [(FindMode, [Int])] = [(.contains, [0, 7, 11]), (.startsWith, [0, 11]), (.endsWith, [0, 7]), (.wholeWord, [0])]
        for (mode, offsets) in expected {
            let r = dMatches(matcher, dSearch("cat", mode: mode), text, "9.3")
            #expect(dOffsets(r) == offsets, "clause 9.3: mode \(mode) expected \(offsets), got \(dOffsets(r))")
        }
    }

    // clear-clause: find-replace#9.3
    @Test("find-replace#9.3: accented letters, underscore and digits are word characters")
    func wordCharacters() {
        let text = "Café cafés _café café2 (café)"
        let r = dMatches(matcher, dSearch("café", mode: .wholeWord), text, "9.3")
        #expect(dOffsets(r) == [0, 24], "clause 9.3: expected whole-word offsets [0, 24], got \(dOffsets(r))")
        let cases: [(String, String, FindMode, Int)] = [
            ("_cat", "cat", .wholeWord, 0), ("cat1", "cat", .wholeWord, 0), ("1cat", "cat", .startsWith, 0),
            ("écat", "cat", .startsWith, 0), ("caté", "cat", .endsWith, 0), ("٣cat", "cat", .startsWith, 0),
            ("日cat", "cat", .startsWith, 0), ("cat日", "cat", .wholeWord, 0), ("-cat-", "cat", .wholeWord, 1),
            ("(cat)", "cat", .wholeWord, 1),
        ]
        for (text, query, mode, count) in cases {
            let r = dMatches(matcher, dSearch(query, mode: mode), text, "9.3")
            #expect(r.count == count, "clause 9.3: \(query) in \(text.debugDescription) mode \(mode) expected \(count) matches, got \(r)")
        }
    }

    // clear-clause: find-replace#9.3
    @Test("find-replace#9.3: the mode applies around a whole regular expression")
    func modeAroundRegex() {
        let r = dMatches(matcher, dSearch("ab|cd", regex: true, mode: .wholeWord), "ab xab cd", "9.3")
        #expect(dOffsets(r) == [0, 7], "clause 9.3: expected whole-word regex matches at [0, 7], got \(dOffsets(r))")
        let s = dMatches(matcher, dSearch("c.t", regex: true, mode: .startsWith), "cat xcat", "9.3")
        #expect(dOffsets(s) == [0], "clause 9.3: expected Starts With regex matches at [0], got \(dOffsets(s))")
    }

    // clear-clause: find-replace#9.1, find-replace#9.2, find-replace#9.3, find-replace#9.4
    @Test("find-replace#9.3: property, literal matching agrees with the oracle over 300 generated inputs")
    func literalProperty() {
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        for i in 0..<300 {
            let text = g.string(from: dTextAlphabet, length: 0...24)
            let query = g.string(from: dQueryAlphabet, length: 1...3)
            let search = dSearch(query, matchCase: g.bool(), mode: g.pick(FindMode.allCases))
            let got = dMatches(matcher, search, text, "9.3")
            let a = DMatchOracle.literal(search, in: text, reading: .rejectedDoesNotConsume)
            let b = DMatchOracle.literal(search, in: text, reading: .filterAfterScan)
            #expect(got == a || got == b,
                    "clause 9.3/9.4 (seed \(seed), case \(i)): \(search) in \(text.debugDescription) expected \(a) (or \(b)), got \(got)")
        }
    }

    // clear-clause: find-replace#9.4
    @Test("find-replace#9.4: empty matches are never reported, matches don't overlap")
    func noEmptyNoOverlap() {
        let a = dMatches(matcher, dSearch("a*", regex: true), "baa", "9.4")
        #expect(a == [NSRange(location: 1, length: 2)], "clause 9.4: `a*` in baa expected [{1, 2}], got \(a)")
        let x = dMatches(matcher, dSearch("x?", regex: true), "abc", "9.4")
        #expect(x.isEmpty, "clause 9.4: `x?` in abc expected no matches, got \(x)")
        let aa = dMatches(matcher, dSearch("aa"), "aaaa", "9.4")
        #expect(dOffsets(aa) == [0, 2], "clause 9.4: aa in aaaa expected offsets [0, 2], got \(dOffsets(aa))")
        let empty = dMatches(matcher, dSearch(""), "abc", "9.4")
        #expect(empty.isEmpty, "clause 9.4: an empty query expected no matches, got \(empty)")
    }

    // clear-clause: find-replace#9.4, find-replace#9.10
    @Test("find-replace#9.4: fuzz, matches are non-empty, ascending, disjoint and inside the text")
    func matchInvariantsFuzz() {
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        let patterns = ["a+", "[ab]c?", "b.", "a|c", "(a)(b)?", "x*", "^a", "c$", ".*", "a{2}", "(?:ab)+", "\\s", "$", "\\b"]
        for i in 0..<200 {
            let text = g.string(from: dTextAlphabet + ["\r\n", "e\u{301}"], length: 0...30)
            let isRegex = g.bool()
            let query = isRegex ? g.pick(patterns) : g.string(from: dQueryAlphabet, length: 1...4)
            let search = dSearch(query, regex: isRegex, matchCase: g.bool(), mode: g.pick(FindMode.allCases))
            let r = dMatches(matcher, search, text, "9.4")
            let length = (text as NSString).length
            var end = 0
            for m in r {
                #expect(m.length > 0 && m.location >= end && NSMaxRange(m) <= length,
                        "clause 9.4 (seed \(seed), case \(i)): bad range \(m) after end \(end) in \(search) over \(text.debugDescription)")
                end = NSMaxRange(m)
            }
        }
    }

    // clear-clause: find-replace#9.7
    @Test("find-replace#9.7: a literal replacement is inserted exactly as typed")
    func literalReplacement() throws {
        let search = dSearch("cat")
        let replacement = "$1 \\n $$"
        let text = "a cat b cat"
        for range in dMatches(matcher, search, text, "9.7") {
            let r = try matcher.replacementText(forMatchAt: range, in: text, search: search, replacement: replacement)
            #expect(r == replacement, "clause 9.7: expected \(replacement.debugDescription), got \(r.debugDescription)")
        }
        let all = try matcher.replacingAll(of: search, in: text, with: replacement)
        #expect(all.text == "a \(replacement) b \(replacement)" && all.count == 2,
                "clause 9.7: replacingAll expected 2 verbatim replacements, got \(all)")
        let amp = try matcher.replacingAll(of: dSearch("a"), in: "a", with: "$& \\\\ $0")
        #expect(amp.text == "$& \\\\ $0", "clause 9.7: literal `$&`/`$0`/`\\\\` must stay as typed, got \(amp.text.debugDescription)")
    }

    // clear-clause: find-replace#9.10
    @Test("find-replace#9.10: ranges are UTF-16 offsets")
    func utf16Offsets() {
        let r = dMatches(matcher, dSearch("cat"), "😀 cat", "9.10")
        #expect(r == [NSRange(location: 3, length: 3)], "clause 9.10: expected [{3, 3}], got \(r)")
        let e = dMatches(matcher, dSearch("b"), "e\u{301}e\u{301}b", "9.10")
        #expect(e == [NSRange(location: 4, length: 1)], "clause 9.10: expected [{4, 1}] after combining marks, got \(e)")
    }

    // clear-clause: find-replace#9.10
    @Test("find-replace#9.10: replacingAll replaces every match once and counts them")
    func replacingAllExample() throws {
        let r = try matcher.replacingAll(of: dSearch("cat"), in: "cat cat", with: "dog")
        #expect(r.text == "dog dog" && r.count == 2, "clause 9.10: expected (\"dog dog\", 2), got \(r)")
        let twice = try matcher.replacingAll(of: dSearch("a"), in: "aaa", with: "aa")
        #expect(twice.text == "aaaaaa" && twice.count == 3, "clause 9.10: a match must not be replaced twice, got \(twice)")
        let none = try matcher.replacingAll(of: dSearch("zzz"), in: "abc", with: "x")
        #expect(none.text == "abc" && none.count == 0, "clause 9.10: no matches expected unchanged text and 0, got \(none)")
        let emoji = try matcher.replacingAll(of: dSearch("cat"), in: "😀 cat 😀 cat", with: "🐶")
        #expect(emoji.text == "😀 🐶 😀 🐶" && emoji.count == 2, "clause 9.10: expected emoji text intact, got \(emoji)")
    }

    // clear-clause: find-replace#9.10
    @Test("find-replace#9.10: property, replacingAll equals replacing each match, over 200 generated inputs")
    func replacingAllProperty() throws {
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        for i in 0..<200 {
            let text = g.string(from: dTextAlphabet, length: 0...24)
            let search = dSearch(g.string(from: dQueryAlphabet, length: 1...2), matchCase: g.bool(), mode: .contains)
            let replacement = g.string(from: ["x", "$1", "\\", "$", "😀", ""], length: 0...3)
            let ranges = dMatches(matcher, search, text, "9.10")
            let all = try matcher.replacingAll(of: search, in: text, with: replacement)
            let expected = DMatchOracle.apply(ranges.map { ($0, replacement) }, to: text)
            #expect(all.text == expected && all.count == ranges.count,
                    "clause 9.10 (seed \(seed), case \(i)): \(search) replacing with \(replacement.debugDescription) in \(text.debugDescription) expected (\(expected.debugDescription), \(ranges.count)), got \(all)")
        }
    }

    // clear-clause: find-replace#9.12
    @Test("find-replace#9.12: a literal query never throws")
    func literalNeverThrows() {
        let text = "f(x) [y] \\ $ * ? + {1} | ^"
        for query in ["(", "[", "\\", "*", "?", "+", "{", "(?", "(?<", "[a-", "$", "^", "a{2,1}", "(*)", "\\k<x>", "(?i)"] {
            do {
                _ = try matcher.matches(of: dSearch(query), in: text)
                _ = try matcher.replacementText(forMatchAt: NSRange(location: 0, length: 1), in: text, search: dSearch(query), replacement: "x")
                _ = try matcher.replacingAll(of: dSearch(query), in: text, with: "x")
            } catch {
                Issue.record("clause 9.12: literal query \(query.debugDescription) threw \(error)")
            }
        }
        let r = dMatches(matcher, dSearch("("), "f(x)", "9.12")
        #expect(r == [NSRange(location: 1, length: 1)], "clause 9.12: expected [{1, 1}], got \(r)")
    }

    // clear-clause: find-replace#9.12
    @Test("find-replace#9.12: fuzz, random literal queries and texts never throw or crash")
    func literalFuzz() {
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        let noisy = dQueryAlphabet + ["\n", "😀", "{", "}", "|", "?", "+", "^", "e\u{301}", "\u{0}"]
        for i in 0..<300 {
            let text = g.string(from: dTextAlphabet + noisy, length: 0...40)
            let query = g.string(from: noisy, length: 0...6)
            let search = dSearch(query, matchCase: g.bool(), mode: g.pick(FindMode.allCases))
            do {
                let r = try matcher.matches(of: search, in: text)
                _ = try matcher.replacingAll(of: search, in: text, with: g.string(from: noisy, length: 0...3))
                let length = (text as NSString).length
                #expect(r.allSatisfy { $0.length > 0 && NSMaxRange($0) <= length }, "clause 9.12 (seed \(seed), case \(i)): bad ranges \(r)")
            } catch {
                Issue.record("clause 9.12 (seed \(seed), case \(i)): literal \(search) threw \(error) over \(text.debugDescription)")
            }
        }
    }
}
