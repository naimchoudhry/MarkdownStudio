// Builder tests: a check while building, never evidence.
import Foundation
import Testing
import FindReplaceContract
import FindReplace

@MainActor
struct TextMatcherTests {
    let matcher = FindReplaceUnit.makeTextMatcher()

    func search(_ query: String, regex: Bool = false, matchCase: Bool = false, mode: FindMode = .contains) -> FindSearch {
        FindSearch(query: query, isRegex: regex, matchCase: matchCase, mode: mode)
    }

    func locations(_ search: FindSearch, _ text: String) throws -> [Int] {
        try matcher.matches(of: search, in: text).map(\.location)
    }

    func replaced(_ pattern: String, _ text: String, _ replacement: String) throws -> String {
        let search = search(pattern, regex: true, matchCase: true)
        let range = try #require(try matcher.matches(of: search, in: text).first)
        return try matcher.replacementText(forMatchAt: range, in: text, search: search, replacement: replacement)
    }

    @Test func literalAndCase() throws {
        #expect(try matcher.matches(of: search("a.b"), in: "a.b axb") == [NSRange(location: 0, length: 3)])
        #expect(try locations(search("Cat"), "cat CAT Cat").count == 3)
        #expect(try locations(search("Cat", matchCase: true), "cat CAT Cat") == [8])
        #expect(try locations(search("("), "f(x)") == [1])
    }

    @Test func modes() throws {
        let text = "cat concat catalog"
        #expect(try locations(search("cat"), text) == [0, 7, 11])
        #expect(try locations(search("cat", mode: .startsWith), text) == [0, 11])
        #expect(try locations(search("cat", mode: .endsWith), text) == [0, 7])
        #expect(try locations(search("cat", mode: .wholeWord), text) == [0])
        #expect(try locations(search("café", mode: .wholeWord), "Café cafés _café café2 (café)") == [0, 24])
    }

    @Test func emptyAndOverlapping() throws {
        #expect(try matcher.matches(of: search("a*", regex: true), in: "baa") == [NSRange(location: 1, length: 2)])
        #expect(try locations(search("x?", regex: true), "abc").isEmpty)
        #expect(try locations(search("aa"), "aaaa") == [0, 2])
    }

    @Test func anchors() throws {
        // Line anchors (9.13); `.` doesn't cross a line break.
        #expect(try matcher.matches(of: search("^b", regex: true), in: "a\nb") == [NSRange(location: 2, length: 1)])
        #expect(try matcher.matches(of: search("a$", regex: true), in: "a\nb") == [NSRange(location: 0, length: 1)])
        #expect(try locations(search("a.b", regex: true), "a\nb").isEmpty)
        #expect(try locations(search("^#{3} ", regex: true), "# A\n### B\n### C") == [4, 10])
        #expect(try matcher.replacingAll(of: search(" +$", regex: true), in: "a  \nb \n", with: "") == ("a\nb\n", 2))
        #expect(try locations(search("b$", regex: true), "b\n").count == 1)
        #expect(try locations(search(#"a\_b"#, regex: true), "a_b").count == 1)
        #expect(try locations(search("(?i)A", regex: true), "a_b a").count == 2)
    }

    @Test func regexReplacement() throws {
        #expect(try replaced("(a)(b)", "ab", "$2$1") == "ba")
        #expect(try replaced("(a)(b)", "ab", "$12") == "a2")
        #expect(try replaced("(a)(b)", "ab", "$3") == "")
        #expect(try replaced("(a)(b)", "ab", "$&!") == "ab!")
        #expect(try replaced("(a)(b)", "ab", "$$") == "$$")
        #expect(try replaced("(a)(b)", "ab", "$x") == "$x")
        #expect(try replaced("(a)(b)", "ab", #"\$1\\"#) == #"$1\"#)
        #expect(try replaced("(a)(b)", "ab", #"a\nb"#) == "anb")
        #expect(try replaced("(a)(b)", "ab", #"\$&"#) == "$&")
        #expect(try replaced("(a)(b)", "ab", "$$&") == "$ab")
        #expect(try replaced("(a)|(b)", "b", "[$1][$2]") == "[][b]")
        #expect(try replaced("a", "a", "$01") == "a1")
        #expect(try replaced("a(?=b)", "ab", "<$0>") == "<a>")
    }

    @Test func replacementWithoutMatchInRange() throws {
        // No match inside the range: the replacement as typed (9.14).
        let none = search("(a)", regex: true, matchCase: true)
        #expect(try matcher.replacementText(forMatchAt: NSRange(location: 0, length: 1), in: "xyz", search: none,
                                            replacement: #"[$1]\n"#) == #"[$1]\n"#)
        let cat = search("(c)at", regex: true, matchCase: true)
        #expect(try matcher.replacementText(forMatchAt: NSRange(location: 4, length: 3), in: "cat dog", search: cat,
                                            replacement: "<$1>") == "<$1>")
        #expect(try matcher.replacementText(forMatchAt: NSRange(location: 0, length: 3), in: "cat dog", search: cat,
                                            replacement: "<$1>") == "<c>")
    }

    @Test func literalReplacement() throws {
        let result = try matcher.replacingAll(of: search("cat"), in: "cat cat", with: #"$1 \n $$"#)
        #expect(result.text == #"$1 \n $$ $1 \n $$"#)
        #expect(result.count == 2)
        #expect(try matcher.replacingAll(of: search("cat"), in: "cat cat", with: "dog") == ("dog dog", 2))
        #expect(try matcher.matches(of: search("cat"), in: "😀 cat") == [NSRange(location: 3, length: 3)])
    }

    @Test func invalidPattern() {
        #expect(throws: FindError.invalidPattern) { try matcher.matches(of: search("(", regex: true), in: "a") }
        #expect(throws: FindError.invalidPattern) { try matcher.replacingAll(of: search("(", regex: true), in: "a", with: "") }
    }
}

/// An engine over plain text, using the unit's own matcher.
@MainActor
final class FakeEngine: FindEngine {
    var text: String
    var caret = 0
    var selection = ""
    var focused = 0
    private var search: FindSearch?
    private var matches: [NSRange] = []
    private var current = -1
    private let matcher = FindReplaceUnit.makeTextMatcher()

    init(_ text: String) { self.text = text }

    private func run(keeping index: Int? = nil) -> FindResult {
        guard let search else { matches = []; current = -1; return FindResult() }
        do { matches = try matcher.matches(of: search, in: text) } catch {
            matches = []; current = -1
            return FindResult(error: "Invalid regular expression")
        }
        if matches.isEmpty { current = -1 }
        else if let index { current = min(index, matches.count - 1) }
        else { current = matches.firstIndex { $0.location >= caret } ?? 0 }
        return FindResult(count: matches.count, current: current)
    }

    func find(_ search: FindSearch?) async -> FindResult { self.search = search; return run() }
    func selectMatch(at index: Int) async { current = index }
    func replaceMatch(at index: Int, with replacement: String) async -> FindResult {
        guard let search else { return FindResult() }
        let range = matches[index]
        let new = try! matcher.replacementText(forMatchAt: range, in: text, search: search, replacement: replacement)
        text = (text as NSString).replacingCharacters(in: range, with: new)
        return run(keeping: index)
    }
    func replaceAll(with replacement: String) async -> FindResult {
        guard let search else { return FindResult(replaced: 0) }
        let (new, count) = try! matcher.replacingAll(of: search, in: text, with: replacement)
        text = new
        var result = run()
        result.replaced = count
        return result
    }
    func selectedText() async -> String { selection }
    func focusPane() { focused += 1 }
}

@MainActor
struct FindControllerTests {
    @Test func showSearchesAndCounts() async {
        var beeped = 0
        let find = FindReplaceUnit.makeFindController { beeped += 1 }
        let engine = FakeEngine("cat dog cat dog cat")
        engine.caret = 5
        find.register(engine, for: .source)
        find.query = "cat"
        find.toggle()
        await find.settle()
        #expect(find.isVisible)
        #expect(find.matchDescription == "2 of 3")
        find.findNext(); find.findNext()
        #expect(find.matchDescription == "1 of 3")
        find.wrapsAround = false
        find.findPrevious()
        #expect(beeped == 1)
        #expect(find.matchDescription == "1 of 3")
        find.close()
        #expect(!find.isVisible)
        #expect(find.matchCount == 0)
        #expect(engine.focused == 1)
    }

    @Test func toggleReplace() {
        let find = FindReplaceUnit.makeFindController {}
        find.toggleReplace()
        #expect(find.isVisible && find.showsReplace)
        find.toggleReplace()
        #expect(!find.isVisible && find.showsReplace)
        find.showsReplace = false
        find.toggle()
        find.toggleReplace()
        #expect(find.isVisible && find.showsReplace)
    }

    @Test func replaceAndReplaceAll() async {
        let find = FindReplaceUnit.makeFindController {}
        let engine = FakeEngine("a-b-a")
        find.register(engine, for: .source)
        find.show(replace: true)
        find.query = "a"
        find.replacement = "x"
        await find.settle()
        find.replaceCurrent()
        await find.settle()
        #expect(engine.text == "x-b-a")
        #expect(find.matchDescription == "1 of 1")
        find.replaceAll()
        await find.settle()
        #expect(engine.text == "x-b-x")
        #expect(find.statusMessage == "Replaced 1 match")
        #expect(find.matchDescription == "No matches")
        find.query = "x"
        await find.settle()
        #expect(find.statusMessage == nil)
    }

    @Test func useSelectionForFind() async {
        var beeped = 0
        let find = FindReplaceUnit.makeFindController { beeped += 1 }
        let engine = FakeEngine("cat dog")
        find.register(engine, for: .source)
        find.useSelectionForFind()
        await find.settle()
        #expect(beeped == 1)
        engine.selection = "dog"
        find.useSelectionForFind()
        await find.settle()
        #expect(find.isVisible)
        #expect(find.query == "dog")
        #expect(find.matchDescription == "1 of 1")
    }

    @Test func menu() {
        #expect(FindReplaceUnit.findMenu.count == 10)
        #expect(FindReplaceUnit.findMenu[1] == .item(command: .findAndReplace, title: "Find and Replace…",
                                                     shortcut: FindShortcut(key: "f", modifiers: [.command, .option])))
        #expect(FindReplaceUnit.findMenu[5] == .divider)
    }
}
