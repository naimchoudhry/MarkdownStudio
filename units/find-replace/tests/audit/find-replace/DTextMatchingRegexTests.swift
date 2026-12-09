// find-replace#9.6, 9.8, 9.10, 9.11, 9.12, 9.13, 9.14, 9.15: regular-expression rules of the source pane's TextMatching.
import Foundation
import Testing
import FindReplace
import FindReplaceContract

@Suite("find-replace TextMatching, regular expressions")
struct DTextMatchingRegexTests {
    let matcher = FindReplaceUnit.makeTextMatcher()

    private func expand(_ pattern: String, on text: String, replacement: String, matchIndex: Int = 0) -> String? {
        let search = dSearch(pattern, regex: true, matchCase: true)
        let ranges = dMatches(matcher, search, text, "9.8")
        guard matchIndex < ranges.count else { Issue.record("clause 9.8: no match for \(pattern) in \(text)"); return nil }
        do { return try matcher.replacementText(forMatchAt: ranges[matchIndex], in: text, search: search, replacement: replacement) }
        catch { Issue.record("clause 9.8: replacementText threw \(error)"); return nil }
    }

    // clear-clause: find-replace#9.13
    @Test("find-replace#9.13: ^ and $ are line anchors")
    func anchors() {
        let table: [(String, String, [NSRange])] = [
            ("^b", "a\nb", [NSRange(location: 2, length: 1)]),
            ("a$", "a\nb", [NSRange(location: 0, length: 1)]),
            ("b$", "b\na", [NSRange(location: 0, length: 1)]),
            ("b$", "b\n", [NSRange(location: 0, length: 1)]),
            ("^a", "a\na", [NSRange(location: 0, length: 1), NSRange(location: 2, length: 1)]),
            ("^#{3} ", "# A\n### B\n### C", [NSRange(location: 4, length: 4), NSRange(location: 10, length: 4)]),
            ("^b", "ab", []),
            ("a$", "ab", []),
            ("^a$", "b\na\nb", [NSRange(location: 2, length: 1)]),
            ("^.*$", "ab\ncd", [NSRange(location: 0, length: 2), NSRange(location: 3, length: 2)]),
        ]
        for (pattern, text, expected) in table {
            let got = dMatches(matcher, dSearch(pattern, regex: true), text, "9.13")
            #expect(got == expected, "clause 9.13: `\(pattern)` in \(text.debugDescription) expected \(expected), got \(got)")
        }
    }

    // clear-clause: find-replace#9.13
    @Test("find-replace#9.13: other line breaks the ICU multi-line option recognises anchor too (CR, U+2028)")
    func anchorsOtherLineBreaks() {
        for lineBreak in ["\r", "\u{2028}"] {
            let text = "a\(lineBreak)b"
            let first = dMatches(matcher, dSearch("^b", regex: true), text, "9.13")
            #expect(first == [NSRange(location: 2, length: 1)], "clause 9.13: `^b` after \(lineBreak.debugDescription) expected {2, 1}, got \(first)")
            let second = dMatches(matcher, dSearch("a$", regex: true), text, "9.13")
            #expect(second == [NSRange(location: 0, length: 1)], "clause 9.13: `a$` before \(lineBreak.debugDescription) expected {0, 1}, got \(second)")
        }
    }

    // clear-clause: find-replace#9.13
    @Test("find-replace#9.13: the end of a text that ends with a line break is not the start of another line: `b\\n^` in \"ab\\n\" → no matches; `^` in \"a\\n\" → {0, 0}")
    func noLineStartAfterFinalBreak() {
        let a = dMatches(matcher, dSearch("b\n^", regex: true), "ab\n", "9.13")
        #expect(a.isEmpty, "clause 9.13: `b\\n^` in \"ab\\n\" expected no matches, got \(a)")
        let b = dMatches(matcher, dSearch("\n^^", regex: true), "bb\n\n", "9.13")
        #expect(b == [NSRange(location: 2, length: 1)], "clause 9.13: `\\n^^` in \"bb\\n\\n\" expected only {2, 1}, got \(b)")
        // The Example's `^` in "a\n" → {0, 0} is an empty match, which 9.4 forbids: not asserted (open question).
        let d = dMatches(matcher, dSearch("^\\n", regex: true), "a\n\n", "9.13")
        #expect(d == [NSRange(location: 2, length: 1)], "clause 9.13: `^\\n` in \"a\\n\\n\" expected {2, 1}, got \(d)")
    }

    // clear-clause: find-replace#9.13
    @Test("find-replace#9.13: . does not match a line break")
    func dotAndNewline() {
        let a = dMatches(matcher, dSearch("a.b", regex: true), "a\nb", "9.13")
        #expect(a.isEmpty, "clause 9.13: `a.b` in \"a\\nb\" expected no matches, got \(a)")
        let b = dMatches(matcher, dSearch("a.*", regex: true), "ab\ncd", "9.13")
        #expect(b == [NSRange(location: 0, length: 2)], "clause 9.13: `a.*` expected {0, 2}, got \(b)")
    }

    // clear-clause: find-replace#9.13
    @Test("find-replace#9.13: Replace All with a line anchor, ` +$` → \"\" in \"a  \\nb \\n\"")
    func anchorsReplaceAll() throws {
        let r = try matcher.replacingAll(of: dSearch(" +$", regex: true), in: "a  \nb \n", with: "")
        #expect(r.text == "a\nb\n" && r.count == 2, "clause 9.13: expected (\"a\\nb\\n\", 2), got \(r)")
        let h = try matcher.replacingAll(of: dSearch("^#{3} ", regex: true), in: "# A\n### B\n### C", with: "## ")
        #expect(h.text == "# A\n## B\n## C" && h.count == 2, "clause 9.13: expected (\"# A\\n## B\\n## C\", 2), got \(h)")
    }

    // clear-clause: find-replace#9.13
    @Test("find-replace#9.13: property, matches agree with a line-based oracle over 300 generated texts")
    func anchorsProperty() {
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        for i in 0..<300 {
            let text = g.string(from: ["a", "b", "\n", "a", "b"], length: 0...10)
            let items = DLineAnchorOracle.randomItems(&g, allowNewline: true)
            let pattern = DLineAnchorOracle.pattern(items)
            let got = dMatches(matcher, dSearch(pattern, regex: true, matchCase: true), text, "9.13")
            let expected = DLineAnchorOracle.matches(items, in: text)
            #expect(got == expected, "clause 9.13 (seed \(seed), case \(i)): `\(pattern)` in \(text.debugDescription) expected \(expected), got \(got)")
        }
    }

    // clear-clause: find-replace#9.14
    @Test("find-replace#9.14: no match inside the range gives the replacement exactly as typed")
    func noMatchInRange() throws {
        let typed = "[$1]\\n"   // $1 and backslash-n, as typed
        let a = try matcher.replacementText(forMatchAt: NSRange(location: 0, length: 1), in: "xyz",
                                            search: dSearch("(a)", regex: true), replacement: typed)
        #expect(a == typed, "clause 9.14: pattern (a) in xyz, range {0, 1} expected \(typed.debugDescription), got \(a.debugDescription)")
        let search = dSearch("(c)at", regex: true, matchCase: true)
        let outside = try matcher.replacementText(forMatchAt: NSRange(location: 4, length: 3), in: "cat dog", search: search, replacement: "<$1>")
        #expect(outside == "<$1>", "clause 9.14: range {4, 3} in \"cat dog\" expected \"<$1>\", got \(outside.debugDescription)")
        let inside = try matcher.replacementText(forMatchAt: NSRange(location: 0, length: 3), in: "cat dog", search: search, replacement: "<$1>")
        #expect(inside == "<c>", "clause 9.14/9.8: range {0, 3} in \"cat dog\" expected \"<c>\", got \(inside.debugDescription)")
    }

    // clear-clause: find-replace#9.14
    @Test("find-replace#9.14: never throws, empty or expands against a match outside the range")
    func noMatchMustNot() {
        // The only match, {0, 3}, lies outside every one of these ranges, or only partly inside.
        let search = dSearch("(c)at", regex: true, matchCase: true)
        for range in [NSRange(location: 3, length: 4), NSRange(location: 1, length: 2), NSRange(location: 0, length: 2), NSRange(location: 7, length: 0), NSRange(location: 1, length: 6)] {
            for replacement in ["$1", "$0|$&", "\\$1", "", "x\\"] {
                do {
                    let got = try matcher.replacementText(forMatchAt: range, in: "cat dog", search: search, replacement: replacement)
                    #expect(got == replacement, "clause 9.14: range \(range), replacement \(replacement.debugDescription) expected as typed, got \(got.debugDescription)")
                } catch { Issue.record("clause 9.14: range \(range) threw \(error)") }
            }
        }
    }

    // clear-clause: find-replace#9.14
    @Test("find-replace#9.14: the pattern sees the text around the range (lookarounds and line anchors)")
    func noMatchSeesAround() throws {
        func text(_ pattern: String, _ text: String, _ range: NSRange) throws -> String {
            try matcher.replacementText(forMatchAt: range, in: text, search: dSearch(pattern, regex: true, matchCase: true), replacement: "[$1]")
        }
        #expect(try text("(?<=c)(a)", "cat", NSRange(location: 1, length: 1)) == "[a]", "clause 9.14: lookbehind sees the text before the range")
        #expect(try text("(?<=x)(a)", "xa ca", NSRange(location: 4, length: 1)) == "[$1]", "clause 9.14: lookbehind failing outside the range expected as typed")
        #expect(try text("(a)(?=t)", "cat", NSRange(location: 1, length: 1)) == "[a]", "clause 9.14: lookahead sees the text after the range")
        #expect(try text("^(b)", "a\nb", NSRange(location: 2, length: 1)) == "[b]", "clause 9.14/9.13: line anchor at the range start")
        #expect(try text("^(b)", "ab", NSRange(location: 1, length: 1)) == "[$1]", "clause 9.14/9.13: `^` is not satisfied inside a line")
        #expect(try text("(a)$", "a\nb", NSRange(location: 0, length: 1)) == "[a]", "clause 9.14/9.13: `$` before a line break outside the range")
    }

    // clear-clause: find-replace#9.14
    @Test("find-replace#9.14: property, replacementText for any range agrees with an oracle over 300 generated ranges")
    func noMatchProperty() {
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        let patterns = ["(a)", "(c)at", "(?<=c)(a)", "^(b)", "(b)$", "(a)(b)?", "x(y)", "(a)(?=t)", "b(?!c)"]
        let pieces = ["a", "b", "c", "t", "x", "y", "\n", " ", "a", "b"]
        let replacements = ["$1", "$0", "<$&>", "[$1][$2]", "\\$1", "x", ""]
        for i in 0..<300 {
            let pattern = g.pick(patterns)
            let text = g.string(from: pieces, length: 0...10)
            let length = (text as NSString).length
            let location = g.int(0...length)
            let range = NSRange(location: location, length: g.int(0...(length - location)))
            let replacement = g.pick(replacements)
            let search = dSearch(pattern, regex: true, matchCase: true)
            let expected = DMatchOracle.groupsOfFirstMatch(of: search, inside: range, in: text)
                .map { DMatchOracle.expandSource(replacement, groups: $0) } ?? replacement
            do {
                let got = try matcher.replacementText(forMatchAt: range, in: text, search: search, replacement: replacement)
                #expect(got == expected, "clause 9.14 (seed \(seed), case \(i)): `\(pattern)` in \(text.debugDescription), range \(range), replacement \(replacement.debugDescription) expected \(expected.debugDescription), got \(got.debugDescription)")
            } catch { Issue.record("clause 9.14 (seed \(seed), case \(i)): replacementText threw \(error)") }
        }
    }

    // clear-clause: find-replace#9.6
    @Test("find-replace#9.6: ICU syntax is accepted")
    func icuSyntax() {
        let a = dMatches(matcher, dSearch("a\\_b", regex: true), "a_b", "9.6")
        #expect(a.count == 1, "clause 9.6: `a\\_b` in a_b expected 1 match, got \(a)")
        let b = dMatches(matcher, dSearch("(?i)A", regex: true, matchCase: true), "a_b a", "9.6")
        #expect(b.count == 2, "clause 9.6: `(?i)A` in \"a_b a\" expected 2 matches, got \(b)")
        for pattern in ["\\p{L}+", "(?<n>a)\\k<n>", "a++", "(?<=a)b", "\\h", "[[:alpha:]]", "(?x) a b"] {
            #expect(DMatchOracle.isValidICU(pattern), "test premise: \(pattern) is ICU")
            do { _ = try matcher.matches(of: dSearch(pattern, regex: true), in: "ab aab") }
            catch { Issue.record("clause 9.6: valid ICU pattern \(pattern) reported invalid") }
        }
    }

    // clear-clause: find-replace#9.8
    @Test("find-replace#9.8: expansion examples for (a)(b) on ab")
    func expansionExamples() {
        let table: [(String, String)] = [("$2$1", "ba"), ("$12", "a2"), ("$3", ""), ("$&!", "ab!"), ("$$", "$$"), ("$x", "$x"),
                                         ("\\$1\\\\", "$1\\"), ("a\\nb", "anb"), ("$0", "ab"), ("$1", "a"), ("x\\", "x"), ("$", "$")]
        for (replacement, expected) in table {
            let got = expand("(a)(b)", on: "ab", replacement: replacement)
            #expect(got == expected, "clause 9.8: replacement \(replacement.debugDescription) expected \(expected.debugDescription), got \(String(describing: got))")
        }
    }

    // clear-clause: find-replace#9.8
    @Test("find-replace#9.8: a group that did not take part inserts nothing; $01 with no groups")
    func expansionOptionalGroups() {
        let a = expand("(a)|(b)", on: "b", replacement: "[$1][$2]")
        #expect(a == "[][b]", "clause 9.8: `[$1][$2]` for (a)|(b) on b expected \"[][b]\", got \(String(describing: a))")
        let b = expand("a", on: "a", replacement: "$01")
        #expect(b == "a1", "clause 9.8: `$01` for pattern a expected \"a1\", got \(String(describing: b))")
    }

    // clear-clause: find-replace#9.8
    @Test("find-replace#9.8: digits read as many as the group count has")
    func expansionManyGroups() {
        let pattern = "(a)(b)(c)(d)(e)(f)(g)(h)(i)(j)"   // ten groups: two digits
        let got = expand(pattern, on: "abcdefghij", replacement: "$10|$1|$11|$0")
        #expect(got == "j|a||abcdefghij", "clause 9.8: ten groups expected `$10`→j, `$1`→a, `$11`→\"\", got \(String(describing: got))")
    }

    // clear-clause: find-replace#9.8
    @Test("find-replace#9.8: property, expansion agrees with the oracle over 300 generated replacements")
    func expansionProperty() {
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        let cases: [(String, String)] = [("(a)(b)", "ab"), ("(a)|(b)", "b"), ("a", "a"), ("(a)(b)?(c)?", "ac xab"), ("(?:a)(b)", "ab"), ("(a)(a)?", "aa")]
        let pieces = ["$", "&", "\\", "0", "1", "2", "3", "a", "$$", "$&", "$1", " ", "😀", "\\$"]
        for i in 0..<300 {
            let (pattern, text) = g.pick(cases)
            let replacement = g.string(from: pieces, length: 0...5)
            let search = dSearch(pattern, regex: true, matchCase: true)
            let ranges = dMatches(matcher, search, text, "9.8")
            for range in ranges {
                guard let groups = DMatchOracle.groups(of: search, at: range, in: text) else { continue }
                let expected = DMatchOracle.expandSource(replacement, groups: groups)
                do {
                    let got = try matcher.replacementText(forMatchAt: range, in: text, search: search, replacement: replacement)
                    #expect(got == expected, "clause 9.8 (seed \(seed), case \(i)): \(pattern) on \(text.debugDescription), replacement \(replacement.debugDescription) expected \(expected.debugDescription), got \(got.debugDescription)")
                } catch { Issue.record("clause 9.8 (seed \(seed)): replacementText threw \(error)") }
            }
            if let all = try? matcher.replacingAll(of: search, in: text, with: replacement) {
                let parts = ranges.compactMap { r in DMatchOracle.groups(of: search, at: r, in: text).map { (r, DMatchOracle.expandSource(replacement, groups: $0)) } }
                #expect(all.text == DMatchOracle.apply(parts, to: text) && all.count == ranges.count,
                        "clause 9.8/9.10 (seed \(seed), case \(i)): replacingAll of \(pattern) with \(replacement.debugDescription) on \(text.debugDescription), got \(all)")
            }
        }
    }

    // clear-clause: find-replace#9.10
    @Test("find-replace#9.10: replacingAll expands regular-expression replacements per match")
    func replacingAllRegex() throws {
        let r = try matcher.replacingAll(of: dSearch("(\\w)(\\d)", regex: true), in: "a1 b2", with: "$2$1")
        #expect(r.text == "1a 2b" && r.count == 2, "clause 9.10: expected (\"1a 2b\", 2), got \(r)")
    }

    // clear-clause: find-replace#9.11
    @Test("find-replace#9.11: an invalid regular expression throws invalidPattern from every function")
    func invalidThrows() {
        for pattern in ["(", "[", "a(", "*a", "(?<", "a{2,1}", "\\"] {
            let search = dSearch(pattern, regex: true)
            #expect(throws: FindError.invalidPattern, "clause 9.11: matches(of:) for \(pattern.debugDescription)") {
                _ = try matcher.matches(of: search, in: "a")
            }
            #expect(throws: FindError.invalidPattern, "clause 9.11: replacementText for \(pattern.debugDescription)") {
                _ = try matcher.replacementText(forMatchAt: NSRange(location: 0, length: 1), in: "a", search: search, replacement: "x")
            }
            #expect(throws: FindError.invalidPattern, "clause 9.11: replacingAll for \(pattern.debugDescription)") {
                _ = try matcher.replacingAll(of: search, in: "a", with: "x")
            }
        }
    }

    // clear-clause: find-replace#9.11
    @Test("find-replace#9.11: an invalid pattern throws even when the text is empty or the mode is not contains")
    func invalidThrowsEverywhere() {
        for mode in FindMode.allCases {
            #expect(throws: FindError.invalidPattern, "clause 9.11: mode \(mode)") {
                _ = try matcher.matches(of: dSearch("(", regex: true, mode: mode), in: "")
            }
        }
    }

    // clear-clause: find-replace#9.11, find-replace#9.15, find-replace#9.12
    @Test("find-replace#9.11: fuzz, random regular expressions either match validly, throw invalidPattern, or (valid patterns only) throw tooSlow")
    func regexFuzz() {
        let seed = DSeed.current()
        var g = DSeededGenerator(seed: seed)
        let atoms = ["a", "b", "(", ")", "[", "]", "*", "+", "?", "|", "\\", ".", "^", "$", "{", "}", "1", ",", "(?", "\\d", "é", "😀"]
        var tooSlowCount = 0
        for i in 0..<300 {
            let text = g.string(from: dTextAlphabet, length: 0...20)
            let pattern = g.string(from: atoms, length: 1...5)
            let search = dSearch(pattern, regex: true, matchCase: g.bool(), mode: g.pick(FindMode.allCases))
            // 9.12: the same characters as literal text never throw, never run away.
            do { _ = try matcher.matches(of: FindSearch(query: pattern, isRegex: false, matchCase: search.matchCase, mode: search.mode), in: text) }
            catch { Issue.record("clause 9.12 (seed \(seed), case \(i)): literal \(pattern.debugDescription) threw \(error)") }
            do {
                let r = try matcher.matches(of: search, in: text)
                // The oracle runs only after the matcher returned: ICU can go on for ever on some patterns (9.15).
                #expect(DMatchOracle.isValidICU(pattern) || search.mode != .contains,
                        "clause 9.11 (seed \(seed), case \(i)): \(pattern.debugDescription) is invalid ICU but did not throw")
                let length = (text as NSString).length
                #expect(r.allSatisfy { $0.length > 0 && NSMaxRange($0) <= length }, "clause 9.4 (seed \(seed), case \(i)): bad ranges \(r)")
                if search.mode == .contains, let expected = DMatchOracle.regex(search, in: text) {
                    #expect(r == expected, "clause 9.13 (seed \(seed), case \(i)): \(pattern.debugDescription) over \(text.debugDescription) expected \(expected), got \(r)")
                }
            } catch {
                if (error as? FindError) == .tooSlow {
                    // 9.15: only a valid pattern, with Regular Expression on (it is), may be stopped. Each costs 5 s: stop after 3.
                    #expect(DMatchOracle.isValidICU(pattern), "clause 9.15/9.11 (seed \(seed), case \(i)): invalid pattern \(pattern.debugDescription) threw tooSlow, expected invalidPattern")
                    tooSlowCount += 1
                    if tooSlowCount >= 3 { break }
                } else {
                    #expect(!DMatchOracle.isValidICU(pattern) || search.mode != .contains,
                            "clause 9.6 (seed \(seed), case \(i)): valid ICU pattern \(pattern.debugDescription) threw \(error)")
                }
            }
        }
    }
}
