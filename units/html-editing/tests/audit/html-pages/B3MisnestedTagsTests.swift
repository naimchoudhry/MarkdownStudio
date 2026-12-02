import Foundation
import Testing
import HTMLEditingContract
import HTMLEditing

// Requirement 2.10 (delta REV-2): editing a page whose source has misnested tags changes only the edited part and
// keeps every untouched byte, with no duplicated text and no lost end tags. Text nodes are found by their content
// (not by index) so the tests do not depend on how the browser repairs the overlap.

private enum B3Mis {
    /// Types `text` at the end of the text node whose trimmed data is `word`.
    static func typeAfter(_ page: B3Page, word: String, text: String) async throws {
        _ = try await page.run(B3JS.prelude + """
        const n = B3textNodes().find(t => t.data.trim() === word);
        if (!n) throw new Error('no text node ' + word);
        B3caret(n, n.data.trim().length + n.data.indexOf(word));
        document.execCommand('insertText', false, text);
        """, ["word": word, "text": text])
    }

    /// Empties the text node whose trimmed data is `word`.
    static func delete(_ page: B3Page, word: String) async throws {
        _ = try await page.run(B3JS.prelude + """
        const n = B3textNodes().find(t => t.data.trim() === word);
        if (!n) throw new Error('no text node ' + word);
        n.data = ''; B3changed();
        """, ["word": word])
    }

    static func select(_ page: B3Page, word: String) async throws {
        _ = try await page.run(B3JS.prelude + """
        const n = B3textNodes().find(t => t.data.trim() === word);
        if (!n) throw new Error('no text node ' + word);
        const i = n.data.indexOf(word); B3select(n, i, i + word.length);
        """, ["word": word])
    }

    /// `source` with `word` (as text between tags, never as a tag name) followed by `insert`.
    static func typed(_ insert: String, after word: String, in source: String) -> String? {
        guard let r = source.range(of: ">" + word + "(?=<|\\n|$)", options: .regularExpression)
                ?? source.range(of: "^" + word + "(?=<|\\n|$)", options: .regularExpression) else { return nil }
        return source.replacingCharacters(in: r, with: String(source[r]) + insert)
    }

    static func count(_ needle: String, in text: String) -> Int {
        text.components(separatedBy: needle).count - 1
    }
}

@MainActor
@Suite("HTMLEditingAudit html-pages Requirement 2.10 misnested tags")
struct B3MisnestedTagsTests {

    private let doctype = "<!DOCTYPE html>\n"

    // MARK: Examples

    // clear-clause: html-pages#2.10, html-pages#2.2
    @Test("html-pages#2.10: typing '!' after 'y' in <b><p>x</b>y</p> changes only 'y'")
    func typeAfterY() async throws {
        let source = doctype + "<b><p>x</b>y</p>\n"
        let result = try await b3Edit(source) { try await B3Mis.typeAfter($0, word: "y", text: "!") }
        let expected = doctype + "<b><p>x</b>y!</p>\n"
        #expect(result == expected, "clause 2.10: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.10
    @Test("html-pages#2.10: typing '!' after 'x' in <b><p>x</b>y</p> changes only 'x'")
    func typeAfterX() async throws {
        let source = doctype + "<b><p>x</b>y</p>\n"
        let result = try await b3Edit(source) { try await B3Mis.typeAfter($0, word: "x", text: "!") }
        let expected = doctype + "<b><p>x!</b>y</p>\n"
        #expect(result == expected, "clause 2.10: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.10
    @Test("html-pages#2.10: deleting 'y' in <b><p>x</b>y</p> keeps the end tags")
    func deleteY() async throws {
        let source = doctype + "<b><p>x</b>y</p>\n"
        let result = try await b3Edit(source) { try await B3Mis.delete($0, word: "y") }
        let expected = doctype + "<b><p>x</b></p>\n"
        #expect(result == expected, "clause 2.10: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.10
    @Test("html-pages#2.10: typing '!' after 'c' in <p><b>a<i>b</b>c</i></p>")
    func nestedInlineOverlap() async throws {
        let source = "<p><b>a<i>b</b>c</i></p>"
        let result = try await b3Edit(source) { try await B3Mis.typeAfter($0, word: "c", text: "!") }
        let expected = "<p><b>a<i>b</b>c!</i></p>"
        #expect(result == expected, "clause 2.10: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.10
    @Test("html-pages#2.10: typing '!' after 'z' in a later paragraph leaves the misnested part alone")
    func editAfterMisnestedPart() async throws {
        let source = "<b><p>x</b>y</p>\n<p>z</p>"
        let result = try await b3Edit(source) { try await B3Mis.typeAfter($0, word: "z", text: "!") }
        let expected = "<b><p>x</b>y</p>\n<p>z!</p>"
        #expect(result == expected, "clause 2.10: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // MARK: Must not

    private let misnestedSources = [
        "<!DOCTYPE html>\n<b><p>x</b>y</p>\n",
        "<p><b>a<i>b</b>c</i></p>",
        "<b><p>x</b>y</p>\n<p>z</p>",
        "<p>one<b>two</p>three</b>",
        "<i><b>one</i>two</b>\n<p>three</p>",
        "<div><b>one</div>two</b>",
    ]

    // clear-clause: html-pages#2.10
    @Test("html-pages#2.10: no edit duplicates text or loses an end tag, whichever text is edited")
    func noDuplicationNoLostEndTags() async throws {
        for source in misnestedSources {
            let words = source.replacingOccurrences(of: "<[^>]*>", with: " ", options: .regularExpression)
                .split(whereSeparator: { $0 == " " || $0 == "\n" }).map(String.init).filter { $0 != "DOCTYPE" && $0 != "html" }
            for word in words {
                let result = try await b3Edit(source) { try await B3Mis.typeAfter($0, word: word, text: "!") }
                guard let result else {
                    Issue.record("clause 2.10: expected a write for \(source.debugDescription) editing \(word), got nothing")
                    continue
                }
                for tag in ["</b>", "</i>", "</p>", "</div>"] {
                    let want = B3Mis.count(tag, in: source), got = B3Mis.count(tag, in: result)
                    #expect(got == want, "clause 2.10: expected \(want) of \(tag) after editing \(word) in \(source.debugDescription), got \(got): \(b3Show(result))")
                }
                for other in words {
                    let want = B3Mis.count(other, in: source), got = B3Mis.count(other, in: result)
                    #expect(got == want, "clause 2.10: expected '\(other)' \(want) time(s) after editing \(word) in \(source.debugDescription), got \(got): \(b3Show(result))")
                }
                #expect(!result.contains("<b></b>") && !result.contains("<i></i>"),
                        "clause 2.10: expected no repaired empty element after editing \(word) in \(source.debugDescription), got \(b3Show(result))")
                let expected = B3Mis.typed("!", after: word, in: source) ?? source
                #expect(result == expected, "clause 2.10: expected \(b3Show(expected)), got \(b3Show(result))")
            }
        }
    }

    // clear-clause: html-pages#2.10
    @Test("html-pages#2.10: the browser's repaired form is never written for untouched parts")
    func repairedFormNotWritten() async throws {
        let source = doctype + "<b><p>x</b>y</p>\n"
        let result = try await b3Edit(source) { try await B3Mis.typeAfter($0, word: "y", text: "!") }
        for repaired in ["<b></b>", "<p><b>x</b>y", "<b>x</b>y"] {
            #expect(result?.contains(repaired) != true, "clause 2.10: expected no repaired \(repaired.debugDescription) in \(b3Show(result))")
        }
        #expect(result.map { B3Mis.count("x", in: $0) } == 1, "clause 2.10: expected 'x' once, got \(b3Show(result))")
        #expect(result?.hasPrefix(doctype + "<b><p>x</b>y") == true, "clause 2.10: expected the untouched start kept, got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.10, html-pages#2.7
    @Test("html-pages#2.10: adding an element after a misnested part keeps that part byte for byte")
    func addedElementKeepsMisnestedPart() async throws {
        let source = "<b><p>x</b>y</p>\n<p>z</p>"
        let result = try await b3Edit(source) { _ = try await $0.run(B3JS.prelude + "const e = document.createElement('hr'); const all = B3elements(); all[all.length - 1].after(e); B3changed();") }
        #expect(result?.hasPrefix("<b><p>x</b>y</p>\n<p>z</p>") == true, "clause 2.10: expected the source kept byte for byte before the new element, got \(b3Show(result))")
        #expect(result.map { B3Mis.count("<p>", in: $0) } == 2, "clause 2.10: expected two <p> as in the source, got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.10
    @Test("html-pages#2.10: a formatting command changes only the formatted word")
    func commandOnMisnestedPage() async throws {
        let source = doctype + "<b><p>x</b>y</p>\n"
        let result = try await b3Edit(source) { page in
            try await B3Mis.select(page, word: "y")
            try await B3JS.command(page, "italic")
        }
        #expect(result?.hasPrefix(doctype + "<b><p>x</b>") == true, "clause 2.10: expected the part before 'y' kept byte for byte, got \(b3Show(result))")
        #expect(result?.hasSuffix("</p>\n") == true, "clause 2.10: expected the end tag and line break kept, got \(b3Show(result))")
        #expect(result.map { B3Mis.count("x", in: $0) } == 1 && result.map { B3Mis.count("y", in: $0) } == 1,
                "clause 2.10: expected 'x' and 'y' once each, got \(b3Show(result))")
        #expect(result.map { B3Mis.count("</b>", in: $0) } == 1, "clause 2.10: expected one </b>, got \(b3Show(result))")
    }
}

// MARK: Property test

/// Generates sources made of misnested and well-formed snippets with unique words, and the position of each word.
private struct B3MisnestedGenerator {
    var rng: B3Rng
    private var counter = 0

    init(rng: B3Rng) { self.rng = rng }

    private mutating func word() -> String { counter += 1; return "k\(counter)z" }

    mutating func page() -> (source: String, words: [String]) {
        var words: [String] = []
        var parts: [String] = []
        for _ in 0..<rng.int(1...4) {
            let w = (0..<3).map { _ in word() }
            switch rng.int(0...7) {
            case 0: parts.append("<b><p>\(w[0])</b>\(w[1])</p>"); words += [w[0], w[1]]
            case 1: parts.append("<p><b>\(w[0])<i>\(w[1])</b>\(w[2])</i></p>"); words += w
            case 2: parts.append("<b>\(w[0])<p>\(w[1])</b>\(w[2])</p>"); words += w
            case 3: parts.append("<i><b>\(w[0])</i>\(w[1])</b>"); words += [w[0], w[1]]
            case 4: parts.append("<p>\(w[0])<b>\(w[1])</p>\(w[2])</b>"); words += w
            case 5: parts.append("<div><b>\(w[0])</div>\(w[1])</b>"); words += [w[0], w[1]]
            case 6: parts.append("<p>\(w[0])</p>"); words += [w[0]]
            default: parts.append("<ul>\n  <li><i>\(w[0])<b>\(w[1])</i>\(w[2])</b></li>\n</ul>"); words += w
            }
        }
        var source = rng.chance(50) ? "<!DOCTYPE html>\n" : ""
        source += parts.joined(separator: rng.chance(50) ? "\n" : "\n\n")
        if rng.chance(50) { source += "\n" }
        return (source, words)
    }
}

@MainActor
@Suite("HTMLEditingAudit html-pages Requirement 2.10 properties")
struct B3MisnestedTagsProperties {

    // clear-clause: html-pages#2.10, html-pages#2.2
    @Test("html-pages#2.10: a small edit on a misnested page changes only the edited text (generated pages)")
    func smallEditKeepsEveryOtherByte() async throws {
        var rng = B3Rng.fromEnvironment(salt: 210)
        let seed = rng.seed
        var generator = B3MisnestedGenerator(rng: rng)
        let page = B3Page()
        defer { page.tearDown() }
        var failures = 0
        let cases = 120
        for caseNumber in 0..<cases {
            let (source, words) = generator.page()
            let word = generator.rng.pick(words)
            let deleting = generator.rng.chance(30)
            try await page.load(source)
            if deleting { try await B3Mis.delete(page, word: word) } else { try await B3Mis.typeAfter(page, word: word, text: "!") }
            let result = await page.nextSource()
            let expected = source.replacingOccurrences(of: word, with: deleting ? "" : word + "!")
            guard let result else {
                failures += 1
                if failures <= 3 { Issue.record("clause 2.10: seed \(seed) case \(caseNumber): expected a write, got nothing; source \(source.debugDescription)") }
                continue
            }
            // Bytes outside the edited text: everything before the word and everything after it.
            let range = source.range(of: word)!
            let before = String(source[..<range.lowerBound]), after = String(source[range.upperBound...])
            let ok = result == expected && result.hasPrefix(before) && result.hasSuffix(after)
                && B3Mis.count(word, in: result) == (deleting ? 0 : 1) && B3Mis.count("!", in: result) == B3Mis.count("!", in: source) + (deleting ? 0 : 1)
            if !ok {
                failures += 1
                if failures <= 3 {
                    Issue.record("clause 2.10: seed \(seed) case \(caseNumber) \(deleting ? "deleting" : "typing after") \(word): expected \(b3Show(expected)), got \(b3Show(result)); source \(source.debugDescription)")
                }
            }
        }
        #expect(failures == 0, "clause 2.10: \(failures) of \(cases) cases failed (seed \(seed))")
    }
}
