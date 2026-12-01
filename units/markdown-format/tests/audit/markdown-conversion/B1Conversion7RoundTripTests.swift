import Foundation
import Testing
import MarkdownFormatContract
import MarkdownFormat

// markdown-conversion, Requirements 13 and 14: round trip, and running the converter.

@MainActor
struct B1ConversionRoundTripTests {
    // clear-clause: markdown-conversion#13.1
    @Test("markdown-conversion#13.1: documents in the converter's own style come back byte for byte")
    func ownStyleExamples() async throws {
        let h = try await B1Harness.shared()
        let documents = [
            "**b** *i* ~~s~~ `c`\n",
            "```swift\nlet a = 1\n```\n",
            "- [ ] todo\n- [x] done\n",
            "3. a\n4. b\n",
            "1) a\n2) b\n",
            "- a\n\n- b\n",
            "> - a\n> - b\n",
            "1. a\n   - b\n",
            "| a | b |\n| :--- | ---: |\n| 1 | 2 |\n",
            "[x](http://e.com \"T\")\n",
            "![alt](img.png)\n",
            "see https://e.com.\n",
            "[link **bold**](u)\n",
            "\\*not\\*\n",
            "\\# not heading\n",
            "1\\. not list\n",
            "a & b < c\n",
            "a_b_c\n",
            "emoji 😀 and ünïcode\n",
            "````\n```\n````\n",
            "a\\\nb\n",
            "# Title\n\nparagraph\n\n---\n\n> quote\n>\n> more\n",
            "* a\n* b\n",
            "+ a\n  + b\n",
            "<div>\nhi\n</div>\n",
            "| a | b |\n| --- | :---: |\n| 1 | 2 |\n| 3 | 4 |\n",
            "9. a\n10. b\n",
            "- a\n  - b\n    - c\n",
            "***bi***\n",
            "# ~~alpha 2 beta~~\n\n```js\n  indented\n```\n\n##### [alpha é 😀](docs/page.md)\n",
        ]
        for doc in documents { await h.rt(doc, doc, "13.1") }
        await h.rt("", "", "13.1")
    }

    // clear-clause: markdown-conversion#13.2
    @Test("markdown-conversion#13.2: the clause's own example")
    func generatedExample() async throws {
        let h = try await B1Harness.shared()
        let doc = "# ~~alpha 2 beta~~\n\n```js\n  indented\n```\n\n##### [alpha é 😀](docs/page.md)\n"
        await h.rt(doc, doc, "13.2")
    }

    // clear-clause: markdown-conversion#13.1, markdown-conversion#13.2
    @Test("markdown-conversion#13.2: property: random documents in the converter's own style come back unchanged", .timeLimit(.minutes(5)))
    func roundTripProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var generator = B1DocGenerator(seed: seed)
        let documents = (0..<300).map { _ in generator.document().text }
        let outputs = try await h.roundTrips(documents)
        var failures = 0
        for i in documents.indices where outputs[i] != documents[i] {
            failures += 1
            if failures <= 3 {
                Issue.record("clause 13.2 (seed \(seed), document \(i)): roundTrip changed the document.\nbefore: \(documents[i].debugDescription)\nafter:  \(outputs[i].debugDescription)")
            }
        }
        #expect(failures == 0, "clause 13.2 (seed \(seed)): \(failures) of \(documents.count) documents changed")
        // the generator must reach every form 13.1 lists, or the property says little
        let all = documents.joined(separator: "\n")
        let forms: [(String, String)] = [("heading", "# "), ("strong", "**"), ("emphasis", " *"), ("strikethrough", "~~"), ("code span", "`"), ("link", "]("), ("image", "!["),
                                         ("hard break", "\\\n"), ("fence", "```"), ("rule", "\n---\n"), ("quote", "> "), ("bullet -", "\n- "), ("bullet *", "\n* "),
                                         ("bullet +", "\n+ "), ("ordered .", ". "), ("ordered )", ") "), ("task", "[ ] "), ("table", "| --- |"),
                                         ("table align", ":---:"), ("raw block", "<div"), ("bare url", "https://e.com")]
        for (name, marker) in forms {
            #expect(all.contains(marker), "clause 13.2 (seed \(seed)): the generator never produced \(name)")
        }
    }

    // clear-clause: markdown-conversion#13.2
    @Test("markdown-conversion#13.2: a second seed family: documents with deeper lists and quotes", .timeLimit(.minutes(5)))
    func roundTripPropertySecondRun() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed() &+ 0x1234_5678
        var generator = B1DocGenerator(seed: seed)
        var documents: [String] = []
        for _ in 0..<150 {
            let lines = generator.list(depth: 0) + [""] + generator.paragraphLines() + [""] + generator.quote(depth: 0)
            documents.append(lines.joined(separator: "\n") + "\n")
        }
        let outputs = try await h.roundTrips(documents)
        var failures = 0
        for i in documents.indices where outputs[i] != documents[i] {
            failures += 1
            if failures <= 3 {
                Issue.record("clause 13.2 (seed \(seed), document \(i)): roundTrip changed the document.\nbefore: \(documents[i].debugDescription)\nafter:  \(outputs[i].debugDescription)")
            }
        }
        #expect(failures == 0, "clause 13.2 (seed \(seed)): \(failures) of \(documents.count) documents changed")
    }

    static let rewrites: [(String, String)] = [
        ("Title\n=====\n", "# Title\n"),
        ("## Closing ##\n", "## Closing\n"),
        ("__b__ _i_ ***bi***\n", "**b** *i* ***bi***\n"),
        ("**a****b**\n", "**ab**\n"),
        ("~~~\nx\n~~~\n", "```\nx\n```\n"),
        ("    code\n    more\n", "```\ncode\nmore\n```\n"),
        ("***\n", "---\n"),
        ("a  \nb\n", "a\\\nb\n"),
        ("trailing  \n", "trailing\n"),
        ("[r][id]\n\n[id]: http://e.com\n", "[r](http://e.com)\n"),
        ("<https://e.com>\n", "https://e.com\n"),
        ("www.e.com\n", "[www.e.com](http://www.e.com)\n"),
        ("[a](<my url>)\n", "[a](my%20url)\n"),
        ("&copy;\n", "©\n"),
        ("Tab\there\n", "Tab here\n"),
        ("a  b\n", "a b\n"),
        ("text\n\n\n\nmore\n", "text\n\nmore\n"),
        ("  indented para\n", "indented para\n"),
        ("|a|b|\n|-|-|\n|1|2|\n", "| a | b |\n| --- | --- |\n| 1 | 2 |\n"),
        ("1. a\n1. b\n", "1. a\n2. b\n"),
        ("> # h\n> para\n", "> # h\n>\n> para\n"),
        ("`` a`b ``\n", "``a`b``\n"),
        ("[ ] not task\n", "\\[ \\] not task\n"),
    ]

    // clear-clause: markdown-conversion#13.3
    @Test("markdown-conversion#13.3: other forms are rewritten in the converter's style")
    func rewrittenExamples() async throws {
        let h = try await B1Harness.shared()
        for (input, expected) in Self.rewrites { await h.rt(input, expected, "13.3") }
    }

    // clear-clause: markdown-conversion#13.3
    @Test("markdown-conversion#13.3: the rewritten document renders like the original")
    func rewriteKeepsRendering() async throws {
        let h = try await B1Harness.shared()
        for (input, _) in Self.rewrites {
            let before = try await h.signature(try await h.toHTML(input))
            let rewritten = try await h.roundTrip(input)
            let after = try await h.signature(try await h.toHTML(rewritten))
            #expect(before == after, "clause 13.3: \(input.debugDescription) rewritten as \(rewritten.debugDescription) renders differently.\nbefore: \(before)\nafter:  \(after)")
        }
    }

    // clear-clause: markdown-conversion#14.1
    @Test("markdown-conversion#14.1: the converter host gives what the harness page gives", .timeLimit(.minutes(3)))
    func converterHost() async throws {
        let h = try await B1Harness.shared()
        let converter = try await MarkdownFormatUnit.makeConverter()
        #expect(try await converter.html(for: "# T") == #"<h1 data-line="0">T</h1>"#, "clause 14.1: html(for: \"# T\")")
        #expect(try await converter.roundTrip("__b__\n") == "**b**\n", "clause 14.1: roundTrip(\"__b__\\n\")")

        let seed = b1Seed()
        var generator = B1DocGenerator(seed: seed)
        var markdowns = ["", "x", "- [ ] a\n", "a\r\nb", "```\nunterminated"]
        for _ in 0..<40 { markdowns.append(generator.document().text) }
        for markdown in markdowns {
            let expectedHTML = try await h.toHTML(markdown)
            let expectedRoundTrip = try await h.roundTrip(markdown)
            let html = try await converter.html(for: markdown)
            let trip = try await converter.roundTrip(markdown)
            #expect(html == expectedHTML, "clause 14.1 (seed \(seed)): html(for: \(markdown.debugDescription)) expected \(expectedHTML.debugDescription), got \(html.debugDescription)")
            #expect(trip == expectedRoundTrip, "clause 14.1 (seed \(seed)): roundTrip(\(markdown.debugDescription)) expected \(expectedRoundTrip.debugDescription), got \(trip.debugDescription)")
            let fromHTML = try await converter.markdown(fromHTML: expectedHTML)
            let expectedFromHTML = try await h.fromHTML(expectedHTML)
            #expect(fromHTML == expectedFromHTML, "clause 14.1 (seed \(seed)): markdown(fromHTML: \(expectedHTML.debugDescription)) expected \(expectedFromHTML.debugDescription), got \(fromHTML.debugDescription)")
        }
        for html in ["<p>a</p>", "<ul><li>x</li></ul>", "<pre><code>c</code></pre>", "<p>a*b</p>", ""] {
            let expected = try await h.fromHTML(html)
            let actual = try await converter.markdown(fromHTML: html)
            #expect(actual == expected, "clause 14.1: markdown(fromHTML: \(html.debugDescription)) expected \(expected.debugDescription), got \(actual.debugDescription)")
        }
    }

    // clear-clause: markdown-conversion#14.1
    @Test("markdown-conversion#14.1: a script exception is reported as scriptFailed with its message", .disabled("CONTRACT GAP: no input to html(for:), markdown(fromHTML:) or roundTrip(_:) makes the script throw, and the converter's page cannot be replaced"))
    func scriptFailure() async throws {
        // Needs a way to make Markdown.toHTML throw (an injected script or a failing page) through the contract.
    }
}
