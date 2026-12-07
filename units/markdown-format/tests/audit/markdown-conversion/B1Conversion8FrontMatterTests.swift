import Foundation
import Testing
import MarkdownFormatContract
import MarkdownFormat

// markdown-conversion, Requirement 15: front matter.

@MainActor
struct B1ConversionFrontMatterTests {
    /// `<div data-line="0" class="md-raw md-front-matter" contenteditable="false" data-raw="SOURCE">` (SOURCE has nothing to escape).
    private func opening(_ source: String) -> String {
        "<div data-line=\"0\" class=\"md-raw md-front-matter\" contenteditable=\"false\" data-raw=\"\(source)\">"
    }

    /// Expects `toHTML(markdown)` to start a front matter block whose source is `source`.
    private func expectFrontMatter(_ h: B1Harness, _ markdown: String, source: String, _ clause: String, sourceLocation: SourceLocation = #_sourceLocation) async {
        do {
            let block = try await h.frontMatter(markdown)
            #expect(block != nil, "clause \(clause): toHTML(\(markdown.debugDescription)) expected a front matter block, got none", sourceLocation: sourceLocation)
            #expect(block?.source == source, "clause \(clause): toHTML(\(markdown.debugDescription)) expected data-raw \(source.debugDescription), got \(String(describing: block?.source).debugDescription)", sourceLocation: sourceLocation)
            #expect(block?.isFirstChild == true, "clause \(clause): toHTML(\(markdown.debugDescription)) expected the front matter block to come first", sourceLocation: sourceLocation)
        } catch {
            Issue.record("clause \(clause): toHTML(\(markdown.debugDescription)) threw \(error)", sourceLocation: sourceLocation)
        }
    }

    private func expectNoFrontMatter(_ h: B1Harness, _ markdown: String, _ clause: String, sourceLocation: SourceLocation = #_sourceLocation) async {
        do {
            let block = try await h.frontMatter(markdown)
            #expect(block == nil, "clause \(clause): toHTML(\(markdown.debugDescription)) expected no front matter block, got source \(String(describing: block?.source).debugDescription)", sourceLocation: sourceLocation)
        } catch {
            Issue.record("clause \(clause): toHTML(\(markdown.debugDescription)) threw \(error)", sourceLocation: sourceLocation)
        }
    }

    // MARK: 15.1

    // clear-clause: markdown-conversion#15.1
    @Test("markdown-conversion#15.1: the clause's first example: the whole output")
    func blockExample() async throws {
        let h = try await B1Harness.shared()
        await h.html("---\nkind: add\n---\nWhy",
                     opening("---\nkind: add\n---") + "<dl><dt>kind</dt><dd>add</dd></dl></div><p data-line=\"3\">Why</p>", "15.1")
    }

    // clear-clause: markdown-conversion#15.1
    @Test("markdown-conversion#15.1: fence lines with trailing spaces and tabs, closed by ...")
    func trailingBlanksAndDots() async throws {
        let h = try await B1Harness.shared()
        await h.html("--- \na: 1\n...\t\n\n# T",
                     opening("--- \na: 1\n...\t") + "<dl><dt>a</dt><dd>1</dd></dl></div><h1 data-line=\"4\">T</h1>", "15.1")
        await expectFrontMatter(h, "--- \na: 1\n...\t\n\n# T", source: "--- \na: 1\n...\t", "15.1")
    }

    // clear-clause: markdown-conversion#15.1
    @Test("markdown-conversion#15.1: no front matter without a closing line, a first line, or at the start of a line")
    func noFrontMatterExamples() async throws {
        let h = try await B1Harness.shared()
        await h.html("---\nno end", "<hr data-line=\"0\"><p data-line=\"1\">no end</p>", "15.1")
        await h.html(" ---\na: 1\n---", "<hr data-line=\"0\"><h2 data-line=\"1\">a: 1</h2>", "15.1")
        await h.html("x\n\n---\na: 1\n---", "<p data-line=\"0\">x</p><hr data-line=\"2\"><h2 data-line=\"3\">a: 1</h2>", "15.1")
    }

    // clear-clause: markdown-conversion#15.1
    @Test("markdown-conversion#15.1: a reference definition in the front matter is not read")
    func referenceDefinitionExample() async throws {
        let h = try await B1Harness.shared()
        let markdown = "---\n[id]: http://e.com\n---\n[r][id]"
        await expectFrontMatter(h, markdown, source: "---\n[id]: http://e.com\n---", "15.1")
        await h.htmlContains(markdown, ["<p data-line=\"3\">[r][id]</p>"], "15.1")
    }

    // clear-clause: markdown-conversion#15.1
    @Test("markdown-conversion#15.1: a tab-indented line, and an empty front matter")
    func tabAndEmptyExamples() async throws {
        let h = try await B1Harness.shared()
        await expectFrontMatter(h, "---\n\tkey: a\n---", source: "---\n\tkey: a\n---", "15.1")
        await h.html("---\n---", opening("---\n---") + "<dl></dl></div>", "15.1")
    }

    // clear-clause: markdown-conversion#15.1
    @Test("markdown-conversion#15.1: the block is a raw block that is not editable")
    func blockAttributes() async throws {
        let h = try await B1Harness.shared()
        let block = try await h.frontMatter("---\na: 1\n---\n\ntext")
        #expect(block?.className == "md-raw md-front-matter", "clause 15.1: expected class \"md-raw md-front-matter\", got \(String(describing: block?.className))")
        #expect(block?.contenteditable == "false", "clause 15.1: expected contenteditable=\"false\", got \(String(describing: block?.contenteditable))")
        #expect(block?.dataLine == "0", "clause 15.1: expected data-line=\"0\", got \(String(describing: block?.dataLine))")
        #expect(block?.count == 1, "clause 15.1: expected one front matter block, got \(String(describing: block?.count))")
        #expect(MarkdownHTMLClass.frontMatter.rawValue == "md-front-matter", "clause 15.1: the contract's class is md-front-matter")
    }

    // clear-clause: markdown-conversion#15.1
    @Test("markdown-conversion#15.1: the front matter ends at the first closing line; the lines after it keep their line numbers")
    func closingLineAndLineNumbers() async throws {
        let h = try await B1Harness.shared()
        await expectFrontMatter(h, "---\na: 1\n---\nb: 2\n---", source: "---\na: 1\n---", "15.1")
        await h.htmlContains("---\na: 1\n---\nb: 2\n---", ["<h2 data-line=\"3\">b: 2</h2>"], "15.1")
        await expectFrontMatter(h, "---\na: 1\n...\nb: 2\n---", source: "---\na: 1\n...", "15.1")
        await h.htmlContains("---\na: 1\nb: 2\n---\n\n# T\n\npara\n\n- x", ["<h1 data-line=\"5\">T</h1>", "<p data-line=\"7\">para</p>", "<ul data-line=\"9\" data-marker=\"-\"><li data-line=\"9\">x</li></ul>"], "15.1")
        // a closing line must stand alone: text after it does not close the front matter
        await expectFrontMatter(h, "---\na: 1\n--- x\n...\ntext", source: "---\na: 1\n--- x\n...", "15.1")
        await expectFrontMatter(h, "---\na: 1\n---x\n---\ntext", source: "---\na: 1\n---x\n---", "15.1")
    }

    // clear-clause: markdown-conversion#15.1
    @Test("markdown-conversion#15.1: must not change SOURCE: tabs, trailing spaces, markup characters and quotes stay as written")
    func sourceUnchanged() async throws {
        let h = try await B1Harness.shared()
        let sources = [
            "---\n\tkey: a \t\n  indented  \n---",
            "---\ntitle: a & b < c > d \"q\" 'r'\n---",
            "---\nt: &amp; &lt;b&gt; &quot;\n---",
            "---\n# c\n- x\n```\n| a | b |\n> q\n---",
            "---\n<script>bad()</script>\nurl: [l](http://e.com)\n---",
            "---\nemoji: 😀 ünï\n---\t ",
            "---  \t\n\n\n\na: 1\n\n...",
            "---\na: \\\\ \\n \\\" x\n---",
        ]
        for source in sources {
            await expectFrontMatter(h, source + "\n\nText", source: source, "15.1")
        }
    }

    // clear-clause: markdown-conversion#15.1
    @Test("markdown-conversion#15.1: must not start front matter at a --- that isn't the first line, or after spaces")
    func notAtStart() async throws {
        let h = try await B1Harness.shared()
        for markdown in ["\n---\na: 1\n---", "text\n---\na: 1\n---", "# T\n---\na: 1\n---", "  ---\na: 1\n---", "\t---\na: 1\n---", " ---\na: 1\n---",
                         "--- x\na: 1\n---", "----\na: 1\n---", "-- -\na: 1\n---", "***\na: 1\n---", "- - -\na: 1\n---", "---x\na: 1\n---", "…\na: 1\n---",
                         "> ---\n> a: 1\n> ---", "- ---\n  a: 1\n  ---", "```\n---\na: 1\n---\n```"] {
            await expectNoFrontMatter(h, markdown, "15.1")
        }
    }

    // clear-clause: markdown-conversion#15.1
    @Test("markdown-conversion#15.1: must not take a reference definition from the front matter, or from a later fence")
    func referenceDefinitionNotTaken() async throws {
        let h = try await B1Harness.shared()
        await h.htmlContains("---\n[id]: http://e.com \"T\"\n---\n[r][id] and [id]", ["<p data-line=\"3\">[r][id] and [id]</p>"], "15.1")
        // a definition after the front matter is still read (the lines after it are converted as the rest of the document)
        await h.htmlContains("---\na: 1\n---\n[r][id]\n\n[id]: http://e.com", ["<a href=\"http://e.com\">r</a>"], "15.1")
    }

    // clear-clause: markdown-conversion#15.1
    @Test("markdown-conversion#15.1: property: front matter starts only at a first line --- and ends at the first later --- or ...", .timeLimit(.minutes(5)))
    func detectionProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let pieces = ["---", "...", "--- ", "---\t", "...  ", " ---", "--- x", "----", "a: 1", "\tx: y", "", "# h", "text", "- item", "[id]: http://e.com", "  ", "…", "---\t "]
        var documents: [String] = []
        for _ in 0..<300 {
            var lines: [String] = rng.b1Chance(75) ? [rng.b1Chance(60) ? "---" : rng.b1Pick(pieces)] : []
            for _ in 0..<rng.b1Int(0...8) { lines.append(rng.b1Pick(pieces)) }
            documents.append(lines.joined(separator: "\n") + (rng.b1Chance(50) ? "\n" : ""))
        }
        let blocks = try await h.frontMatters(documents)
        let trips = try await h.roundTrips(documents)
        var failures = 0
        var sawFrontMatter = 0, sawNone = 0
        for i in documents.indices {
            let expected = B1FrontMatterOracle.source(of: documents[i])
            if expected == nil { sawNone += 1 } else { sawFrontMatter += 1 }
            var problem: String?
            if blocks[i]?.source != expected { problem = "front matter source expected \(String(describing: expected).debugDescription), got \(String(describing: blocks[i]?.source).debugDescription)" }
            else if expected != nil, blocks[i]?.isFirstChild != true { problem = "front matter block is not the first block" }
            else if let expected, !trips[i].hasPrefix(expected) { problem = "roundTrip does not start with the front matter \(expected.debugDescription): \(trips[i].debugDescription)" }
            if let problem {
                failures += 1
                if failures <= 3 { Issue.record("clause 15.1 (seed \(seed), document \(i)): \(documents[i].debugDescription): \(problem)") }
            }
        }
        #expect(failures == 0, "clause 15.1 (seed \(seed)): \(failures) of \(documents.count) documents were read wrongly")
        #expect(sawFrontMatter >= 20 && sawNone >= 20, "clause 15.1 (seed \(seed)): the generator gave \(sawFrontMatter) documents with front matter and \(sawNone) without")
    }

    // MARK: 15.2

    private func fieldsExample(_ markdown: String, _ list: String, sourceLocation: SourceLocation = #_sourceLocation) async {
        do {
            let h = try await B1Harness.shared()
            await h.htmlContains(markdown, ["\">" + list + "</div>"], "15.2", sourceLocation: sourceLocation)
        } catch {
            Issue.record("clause 15.2: \(error)", sourceLocation: sourceLocation)
        }
    }

    // clear-clause: markdown-conversion#15.2
    @Test("markdown-conversion#15.2: nested lines and a flow list under their entries")
    func nestedExample() async throws {
        await fieldsExample("---\nclear: 0.3\nowners:\n  spec: \"@a\"\n  product: \"@b\"\nunits: [x, y]\n---",
                            "<dl><dt>clear</dt><dd>0.3</dd><dt>owners</dt><dd>spec: \"@a\"\nproduct: \"@b\"</dd><dt>units</dt><dd>[x, y]</dd></dl>")
    }

    // clear-clause: markdown-conversion#15.2
    @Test("markdown-conversion#15.2: comments and quotes stay as written, text is escaped")
    func commentsAndQuotesExample() async throws {
        await fieldsExample("---\nvisible: true  # docs\nrun: \"cd u && swift test\"\n---",
                            "<dl><dt>visible</dt><dd>true  # docs</dd><dt>run</dt><dd>\"cd u &amp;&amp; swift test\"</dd></dl>")
    }

    // clear-clause: markdown-conversion#15.2
    @Test("markdown-conversion#15.2: comment lines, - lines, blank lines, text-only and colon-without-space lines")
    func mixedLinesExample() async throws {
        await fieldsExample("---\n# note\ntags:\n- a\n-   b\n\ntext only\nurl: http://e.com/x\nkey:value\n---",
                            "<dl><dt></dt><dd># note</dd><dt>tags</dt><dd>- a\n-   b</dd><dt></dt><dd>text only</dd><dt>url</dt><dd>http://e.com/x</dd><dt></dt><dd>key:value</dd></dl>")
    }

    // clear-clause: markdown-conversion#15.2
    @Test("markdown-conversion#15.2: common indentation is removed; an indented first line and an empty value")
    func indentationExamples() async throws {
        await fieldsExample("---\ndescription: >\n  first\n    second\n---", "<dl><dt>description</dt><dd>&gt;\nfirst\n  second</dd></dl>")
        await fieldsExample("---\n  indented: x\nkey:\n---", "<dl><dt></dt><dd>indented: x</dd><dt>key</dt><dd></dd></dl>")
    }

    // clear-clause: markdown-conversion#15.2
    @Test("markdown-conversion#15.2: comment and continuation lines after an entry")
    func commentContinuationExample() async throws {
        await fieldsExample("---\nowners:\n  # who signs\n  spec: a\n# end\n  more\n---",
                            "<dl><dt>owners</dt><dd># who signs\nspec: a</dd><dt></dt><dd># end\nmore</dd></dl>")
    }

    // clear-clause: markdown-conversion#15.2
    @Test("markdown-conversion#15.2: markup and entities in a value are shown as written")
    func markupExample() async throws {
        await fieldsExample("---\ntitle: <b>*x*</b> &amp; y\n---", "<dl><dt>title</dt><dd>&lt;b&gt;*x*&lt;/b&gt; &amp;amp; y</dd></dl>")
    }

    // clear-clause: markdown-conversion#15.2
    @Test("markdown-conversion#15.2: must not drop or format text, list a blank line, or read YAML values")
    func fieldsMustNot() async throws {
        let h = try await B1Harness.shared()
        // text is not formatted: no link, emphasis, code or entity is made, and nothing is dropped
        let formatted = try await h.frontMatter("---\nk: **b** [l](http://e.com) `c` &copy; ![i](p.png) https://e.com ~~s~~\n---")
        #expect(formatted?.fields == [["k", "**b** [l](http://e.com) `c` &copy; ![i](p.png) https://e.com ~~s~~"]], "clause 15.2: expected the value as written, got \(String(describing: formatted?.fields))")
        #expect(formatted?.childTags == ["dl"], "clause 15.2: expected only a <dl> in the block, got \(String(describing: formatted?.childTags))")
        #expect(formatted?.inner.contains("<strong>") == false && formatted?.inner.contains("<a ") == false && formatted?.inner.contains("<code>") == false && formatted?.inner.contains("<img") == false,
                "clause 15.2: the value must not be formatted, got \(String(describing: formatted?.inner))")
        // an HTML tag in a value is text, not an element
        let script = try await h.frontMatter("---\nk: <script>bad()</script><img src=x onerror=bad()>\n---")
        #expect(script?.fields == [["k", "<script>bad()</script><img src=x onerror=bad()>"]], "clause 15.2: expected tags as text, got \(String(describing: script?.fields))")
        // blank lines are not listed, even between two continuation lines
        let blank = try await h.frontMatter("---\na: 1\n\n\nb:\n  x\n\n  y\n\n---")
        #expect(blank?.fields == [["a", "1"], ["b", "x\ny"]], "clause 15.2: expected two fields, got \(String(describing: blank?.fields))")
        // YAML is not read: quotes, comments, brackets, anchors, block markers stay
        let yaml = try await h.frontMatter("---\na: \"q\" # c\nb: 'x'\nc: [1, 2]\nd: &anchor {x: 1}\ne: !!str 5\nf: |\n  line\n---")
        #expect(yaml?.fields == [["a", "\"q\" # c"], ["b", "'x'"], ["c", "[1, 2]"], ["d", "&anchor {x: 1}"], ["e", "!!str 5"], ["f", "|\nline"]], "clause 15.2: expected YAML values as written, got \(String(describing: yaml?.fields))")
        // the name is the text before the first colon that is followed by a space, a tab or the line's end
        let colon = try await h.frontMatter("---\nurl: http://e.com: x\nt:\tv\na:b: c\nk:\n---")
        #expect(colon?.fields == [["url", "http://e.com: x"], ["t", "v"], ["a:b", "c"], ["k", ""]], "clause 15.2: expected the first such colon to split, got \(String(describing: colon?.fields))")
    }

    // clear-clause: markdown-conversion#15.2
    @Test("markdown-conversion#15.2: a front matter with no lines between its fences lists nothing, and keeps the order of fields")
    func emptyAndOrder() async throws {
        let h = try await B1Harness.shared()
        let empty = try await h.frontMatter("---\n---\ntext")
        #expect(empty?.inner == "<dl></dl>", "clause 15.2: expected an empty <dl>, got \(String(describing: empty?.inner))")
        let ordered = try await h.frontMatter("---\nz: 1\na: 2\nz: 3\n---")
        #expect(ordered?.fields == [["z", "1"], ["a", "2"], ["z", "3"]], "clause 15.2: expected the fields in order, got \(String(describing: ordered?.fields))")
    }

    // clear-clause: markdown-conversion#15.2
    @Test("markdown-conversion#15.2: property: the <dl> agrees with an oracle over random front matter, plain and wild", .timeLimit(.minutes(5)))
    func fieldsProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        for plain in [true, false] {
            let mode = plain ? "plain" : "wild"
            var generator = B1FrontMatterGenerator(seed: seed &+ (plain ? 0 : 0x77), plain: plain)
            let sources = (0..<300).map { _ in generator.lines() }
            let documents = sources.map { $0.joined(separator: "\n") + "\n\nbody\n" }
            let blocks = try await h.frontMatters(documents)
            var failures = 0
            var withFields = 0, withAdded = 0, withOtherSpace = 0
            for i in documents.indices {
                let expected = B1FrontMatterOracle.fields(ofFrontMatterLines: sources[i])
                if !expected.isEmpty { withFields += 1 }
                if expected.contains(where: { $0.value.contains("\n") }) { withAdded += 1 }
                if expected.contains(where: { $0.value.contains("\u{A0}") || $0.value.contains("\u{2003}") }) { withOtherSpace += 1 }
                // the DOM serialises a no-break space as an entity
                let expectedHTML = B1FrontMatterOracle.listHTML(expected).replacingOccurrences(of: "\u{A0}", with: "&nbsp;")
                let actual = blocks[i]
                var problem: String?
                if actual == nil { problem = "no front matter block" }
                else if actual!.source != sources[i].joined(separator: "\n") { problem = "source \(actual!.source.debugDescription)" }
                else if actual!.fields != expected.map({ [$0.name, $0.value] }) { problem = "expected fields \(expected), got \(actual!.fields)" }
                else if actual!.inner != expectedHTML { problem = "expected \(expectedHTML.debugDescription), got \(actual!.inner.debugDescription)" }
                if let problem {
                    failures += 1
                    if failures <= 3 { Issue.record("clause 15.2 (seed \(seed), \(mode), document \(i)): \(documents[i].debugDescription): \(problem)") }
                }
            }
            #expect(failures == 0, "clause 15.2 (seed \(seed), \(mode)): \(failures) of \(documents.count) front matters were listed wrongly")
            #expect(withFields >= 100 && withAdded >= 30, "clause 15.2 (seed \(seed), \(mode)): the generator gave \(withFields) front matters with fields and \(withAdded) with added lines")
            if !plain { #expect(withOtherSpace >= 10, "clause 15.2 (seed \(seed), wild): the generator gave \(withOtherSpace) front matters with other white space in a value") }
        }
    }

    // clear-clause: markdown-conversion#15.2
    @Test("markdown-conversion#15.2: trimming removes spaces and tabs only: a no-break space or other Unicode white space at a value's ends stays")
    func trimmingSpacesAndTabsOnly() async throws {
        let h = try await B1Harness.shared()
        let spaces = ["\u{A0}", "\u{2003}", "\u{3000}", "\u{2009}", "\u{200A}", "\u{FEFF}", "\u{0B}", "\u{0C}", "\u{1680}", "\u{202F}"]
        for space in spaces {
            let name = String(format: "U+%04X", space.unicodeScalars.first!.value)
            let value = "\(space)v\(space)"
            let both = try await h.frontMatter("---\nk: \(value)\n---")
            #expect(both?.fields == [["k", value]], "clause 15.2: \(name) at both ends of a value: expected \(value.debugDescription) kept, got \(String(describing: both?.fields))")
            // mixed with spaces and tabs, which are removed
            let mixed = try await h.frontMatter("---\nk: \t \(value) \t\n---")
            #expect(mixed?.fields == [["k", value]], "clause 15.2: \(name) between spaces and tabs: expected \(value.debugDescription), got \(String(describing: mixed?.fields))")
            // a text-only entry is trimmed the same way
            let text = try await h.frontMatter("---\n\(value)\n---")
            #expect(text?.fields == [["", value]], "clause 15.2: \(name) around a text-only line: expected \(value.debugDescription), got \(String(describing: text?.fields))")
            // it is not a space: a line of only it is not blank, and a colon before it does not start a field
            let alone = try await h.frontMatter("---\n\(space)\n---")
            #expect(alone?.fields == [["", space]], "clause 15.2: a line of only \(name) isn't blank: expected one entry, got \(String(describing: alone?.fields))")
            let colon = try await h.frontMatter("---\nk:\(space)v\n---")
            #expect(colon?.fields == [["", "k:\(space)v"]], "clause 15.2: a colon followed by \(name) isn't a field colon: got \(String(describing: colon?.fields))")
        }
    }

    // clear-clause: markdown-conversion#15.2
    @Test("markdown-conversion#15.2: must not list a blank line: lines of only spaces and tabs add nothing, alone or after a field")
    func whitespaceOnlyLines() async throws {
        let h = try await B1Harness.shared()
        let alone = try await h.frontMatter("---\n \n\t\n  \t \n---")
        #expect(alone?.inner == "<dl></dl>", "clause 15.2: expected no field for lines of only spaces and tabs, got \(String(describing: alone?.inner))")
        let between = try await h.frontMatter("---\na: 1\n \t \nb: 2\n\t\n---")
        #expect(between?.fields == [["a", "1"], ["b", "2"]], "clause 15.2: expected two fields, got \(String(describing: between?.fields))")
        // after a field they add nothing to its <dd>, not even a line break
        let after = try await h.frontMatter("---\nk: v\n   \n\t\n---")
        #expect(after?.fields == [["k", "v"]], "clause 15.2: expected the value v alone, got \(String(describing: after?.fields))")
        let empty = try await h.frontMatter("---\nk:\n  \n\t \n---")
        #expect(empty?.fields == [["k", ""]], "clause 15.2: expected an empty value, got \(String(describing: empty?.fields))")
        // between added lines, and not counted in their common indentation
        let inner = try await h.frontMatter("---\nk:\n    x\n \n    y\n\t\n---")
        #expect(inner?.fields == [["k", "x\ny"]], "clause 15.2: expected \"x\\ny\", got \(String(describing: inner?.fields))")
        // after a text-only entry and before the next
        let text = try await h.frontMatter("---\ntext only\n  \nk: v\n---")
        #expect(text?.fields == [["", "text only"], ["k", "v"]], "clause 15.2: expected two entries, got \(String(describing: text?.fields))")
    }

    // clear-clause: markdown-conversion#15.2
    @Test("markdown-conversion#15.2: added lines lose the leading spaces and tabs they all start with, compared character by character")
    func commonIndentationByCharacter() async throws {
        let h = try await B1Harness.shared()
        let cases: [(String, [[String]])] = [
            // a tab and a space differ at the first character: nothing is removed
            ("---\nk:\n\t a\n  b\n---", [["k", "\t a\n  b"]]),
            // one tab in common
            ("---\nk:\n\t\tx\n\ty\n---", [["k", "\tx\ny"]]),
            // one space in common, then a tab against a letter
            ("---\nk:\n \ta\n b\n---", [["k", "\ta\nb"]]),
            // two spaces in common, the rest kept
            ("---\nk:\n    a\n  b\n   c\n---", [["k", "  a\nb\n c"]]),
            // a - line has no indentation, so nothing is removed
            ("---\nk:\n  a\n- b\n---", [["k", "  a\n- b"]]),
            // the same indent in every line is all removed
            ("---\nk:\n\t\ta\n\t\tb\n---", [["k", "a\nb"]]),
            // a single added line loses all its indentation
            ("---\nk: v\n \t  w\n---", [["k", "v\nw"]]),
        ]
        for (markdown, expected) in cases {
            let block = try await h.frontMatter(markdown)
            #expect(block?.fields == expected, "clause 15.2: \(markdown.debugDescription) expected \(expected), got \(String(describing: block?.fields))")
        }
    }

    // MARK: 15.3

    // clear-clause: markdown-conversion#15.3
    @Test("markdown-conversion#15.3: the source is written, not the fields")
    func writesSourceExample() async throws {
        let h = try await B1Harness.shared()
        await h.md("<div class=\"md-raw md-front-matter\" contenteditable=\"false\" data-raw=\"---\na: 1\n---\"><dl><dt>a</dt><dd>2</dd></dl></div><p>x</p>",
                   "---\na: 1\n---\n\nx\n", "15.3")
    }

    // clear-clause: markdown-conversion#15.3
    @Test("markdown-conversion#15.3: text typed above the block is written after the front matter")
    func movedBlockExample() async throws {
        let h = try await B1Harness.shared()
        await h.md("<p>typed</p><div class=\"md-raw md-front-matter\" contenteditable=\"false\" data-raw=\"---\na: 1\n---\"><dl></dl></div><p>x</p>",
                   "---\na: 1\n---\n\ntyped\n\nx\n", "15.3")
    }

    // clear-clause: markdown-conversion#15.3
    @Test("markdown-conversion#15.3: must not write the fields or anything before the front matter, wherever the block is")
    func frontMatterFirstMustNot() async throws {
        let h = try await B1Harness.shared()
        let block = "<div class=\"md-raw md-front-matter\" contenteditable=\"false\" data-raw=\"---\nkey: src\n---\"><dl><dt>other</dt><dd>shown</dd></dl></div>"
        let expected = "---\nkey: src\n---\n\n"
        for (name, html, rest) in [
            ("first", block + "<h1>T</h1><p>x</p>", "# T\n\nx\n"),
            ("last", "<h1>T</h1><p>x</p>" + block, "# T\n\nx\n"),
            ("middle", "<h1>T</h1>" + block + "<p>x</p>", "# T\n\nx\n"),
            ("after a list", "<ul><li>a</li></ul><blockquote><p>q</p></blockquote>" + block, "- a\n\n> q\n"),
            ("after code and a rule", "<pre><code>c</code></pre><hr>" + block + "<p>x</p>", "```\nc\n```\n\n---\n\nx\n"),
        ] {
            await h.md(html, expected + rest, "15.3 (\(name))")
        }
        let output = try await h.fromHTML(block + "<p>x</p>")
        #expect(!output.contains("other") && !output.contains("shown"), "clause 15.3: the fields' text must not be written, got \(output.debugDescription)")
    }

    // clear-clause: markdown-conversion#15.3
    @Test("markdown-conversion#15.3: the source is written exactly: entities in the attribute are decoded, white space kept")
    func sourceExactly() async throws {
        let h = try await B1Harness.shared()
        await h.md("<div class=\"md-raw md-front-matter\" contenteditable=\"false\" data-raw=\"--- \nt: a &amp; b &lt;c&gt; &quot;q&quot; \t\n...\t\"><dl></dl></div><p>x</p>",
                   "--- \nt: a & b <c> \"q\" \t\n...\t\n\nx\n", "15.3")
    }

    // clear-clause: markdown-conversion#15.3
    @Test("markdown-conversion#15.3: a second front matter block is written where it stands")
    func twoBlocksExample() async throws {
        let h = try await B1Harness.shared()
        await h.md("<div class=\"md-raw md-front-matter\" contenteditable=\"false\" data-raw=\"---\na: 1\n---\"><dl></dl></div><p>x</p><div class=\"md-raw md-front-matter\" contenteditable=\"false\" data-raw=\"---\nb: 2\n---\"><dl></dl></div>",
                   "---\na: 1\n---\n\nx\n\n---\nb: 2\n---\n", "15.3")
    }

    // clear-clause: markdown-conversion#15.3
    @Test("markdown-conversion#15.3: must write any other front matter block as a raw block, as its source, where it stands")
    func otherBlocksAsRaw() async throws {
        let h = try await B1Harness.shared()
        func block(_ source: String, _ shown: String = "") -> String {
            "<div class=\"md-raw md-front-matter\" contenteditable=\"false\" data-raw=\"\(source)\"><dl>\(shown)</dl></div>"
        }
        // the first is moved to the front; the others stay between their neighbours, never reordered, never their fields
        await h.md("<p>x</p>" + block("---\nb: 2\n---", "<dt>shown</dt><dd>other</dd>") + "<p>y</p>" + block("---\nc: 3\n---") + block("...\nd: 4\n..."),
                   "---\nb: 2\n---\n\nx\n\ny\n\n---\nc: 3\n---\n\n...\nd: 4\n...\n", "15.3")
        await h.md("<h1>T</h1>" + block("---\na: 1\n---") + "<ul><li>i</li></ul>" + block("--- \nz: \t\n---"),
                   "---\na: 1\n---\n\n# T\n\n- i\n\n--- \nz: \t\n---\n", "15.3")
        let output = try await h.fromHTML(block("---\na: 1\n---") + "<p>x</p>" + block("---\nb: 2\n---", "<dt>shown</dt><dd>other</dd>"))
        #expect(!output.contains("shown") && !output.contains("other"), "clause 15.3: the fields' text must not be written, got \(output.debugDescription)")
    }

    // clear-clause: markdown-conversion#15.3
    @Test("markdown-conversion#15.3: a div.md-front-matter without md-raw is not the front matter")
    func needsBothClasses() async throws {
        let h = try await B1Harness.shared()
        let plainDiv = "<div class=\"md-front-matter\" contenteditable=\"false\" data-raw=\"---\nz: 9\n---\"><dl><dt>z</dt><dd>9</dd></dl></div>"
        let real = "<div class=\"md-raw md-front-matter\" contenteditable=\"false\" data-raw=\"---\na: 1\n---\"><dl></dl></div>"
        let alone = try await h.fromHTML("<p>x</p>" + plainDiv)
        #expect(!alone.hasPrefix("---\nz: 9\n---"), "clause 15.3: a front matter div without md-raw must not be written first as front matter, got \(alone.debugDescription)")
        #expect(alone.hasPrefix("x"), "clause 15.3: expected the paragraph first, got \(alone.debugDescription)")
        let withReal = try await h.fromHTML(plainDiv + "<p>x</p>" + real)
        #expect(withReal.hasPrefix("---\na: 1\n---\n\n"), "clause 15.3: expected the block with both classes written first, got \(withReal.debugDescription)")
        let rawOnly = try await h.fromHTML("<p>x</p><div class=\"md-raw\" contenteditable=\"false\" data-raw=\"---\nz: 9\n---\"></div>")
        #expect(rawOnly.hasPrefix("x"), "clause 15.3: a raw block without md-front-matter must not be moved first, got \(rawOnly.debugDescription)")
    }

    // clear-clause: markdown-conversion#15.3
    @Test("markdown-conversion#15.3: only the first front matter block is moved to the front")
    func firstOfTwo() async throws {
        let h = try await B1Harness.shared()
        let first = "<div class=\"md-raw md-front-matter\" contenteditable=\"false\" data-raw=\"---\na: 1\n---\"><dl></dl></div>"
        let second = "<div class=\"md-raw md-front-matter\" contenteditable=\"false\" data-raw=\"---\nb: 2\n---\"><dl></dl></div>"
        let output = try await h.fromHTML("<p>x</p>" + first + "<p>y</p>" + second)
        #expect(output.hasPrefix("---\na: 1\n---\n\n"), "clause 15.3: expected the first front matter block first, got \(output.debugDescription)")
        #expect(output.contains("x") && output.contains("y"), "clause 15.3: expected the other blocks written, got \(output.debugDescription)")
    }

    // MARK: 15.4

    // clear-clause: markdown-conversion#15.4
    @Test("markdown-conversion#15.4: a document that has its blank line already")
    func roundTripExample1() async throws {
        let h = try await B1Harness.shared()
        await h.rt("---\nclear: 0.3\nspec: x\n---\n\n# T\n", "---\nclear: 0.3\nspec: x\n---\n\n# T\n", "15.4")
    }

    // clear-clause: markdown-conversion#15.4
    @Test("markdown-conversion#15.4: one blank line is put after the front matter")
    func roundTripExample2() async throws {
        let h = try await B1Harness.shared()
        await h.rt("---\nkind: add\n---\nWhy\n", "---\nkind: add\n---\n\nWhy\n", "15.4")
    }

    // clear-clause: markdown-conversion#15.4
    @Test("markdown-conversion#15.4: a comment, a tab, two spaces and a trailing space, closed by ...")
    func roundTripExample3() async throws {
        let h = try await B1Harness.shared()
        await h.rt("---\n# c\n\tx:  y \n...\n", "---\n# c\n\tx:  y \n...\n", "15.4")
    }

    // clear-clause: markdown-conversion#15.4
    @Test("markdown-conversion#15.4: must not change any byte of the front matter")
    func roundTripMustNot() async throws {
        let h = try await B1Harness.shared()
        let sources = [
            "---\n\tkey: a \t\n  indented  \n---",
            "---\ntitle: a & b < c > d \"q\" 'r'\n---",
            "---\nt: &amp; &lt;b&gt; &quot;\n---",
            "---\n# c\n- x\n```\n| a | b |\n> q\n---",
            "---\n<script>bad()</script>\nurl: [l](http://e.com)\n[id]: http://e.com\n---",
            "---\nemoji: 😀 ünï\n---\t ",
            "---  \t\n\n\n\na: 1\n\n...",
            "---\na: \\\\ \\n \\\" x\n---",
            "---\n---",
            "---\n...",
            "---\n\n---",
            "---\ntitle:    spaced    out   \n    ---\n---",
        ]
        for source in sources {
            for rest in ["# T\n", "Why\n", "- a\n- b\n", "```\ncode\n```\n", "| a | b |\n| --- | --- |\n| 1 | 2 |\n", "---\n\ntext\n\n---\n"] {
                let trip = try await h.roundTrip(source + "\n" + rest)
                #expect(trip.hasPrefix(source + "\n"), "clause 15.4: roundTrip(\((source + "\n" + rest).debugDescription)) expected to start with \(source.debugDescription), got \(trip.debugDescription)")
            }
            let withBlank = try await h.roundTrip(source + "\n\n\n\nText\n")
            #expect(withBlank == source + "\n\nText\n", "clause 15.4: roundTrip with several blank lines expected \((source + "\n\nText\n").debugDescription), got \(withBlank.debugDescription)")
        }
    }

    // clear-clause: markdown-conversion#15.4
    @Test("markdown-conversion#15.4: property: random front matter before a document as 13.2 describes", .timeLimit(.minutes(5)))
    func roundTripProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var generator = B1FrontMatterGenerator(seed: seed, plain: false)
        var docs = B1DocGenerator(seed: seed &+ 0x51F1)
        var gaps = B1SplitMix64(seed: seed &+ 0xA11)
        var sources: [String] = []
        var rests: [String] = []
        var documents: [String] = []
        for _ in 0..<300 {
            let source = generator.lines().joined(separator: "\n")
            let rest = docs.document().text
            sources.append(source)
            rests.append(rest)
            documents.append(source + "\n" + String(repeating: "\n", count: gaps.b1Int(0...2)) + rest)
        }
        let outputs = try await h.roundTrips(documents)
        let restOutputs = try await h.roundTrips(rests)
        var failures = 0
        for i in documents.indices {
            let expected = sources[i] + "\n\n" + restOutputs[i]
            if outputs[i] != expected {
                failures += 1
                if failures <= 3 { Issue.record("clause 15.4 (seed \(seed), document \(i)): roundTrip(\(documents[i].debugDescription)) expected \(expected.debugDescription), got \(outputs[i].debugDescription)") }
            }
        }
        #expect(failures == 0, "clause 15.4 (seed \(seed)): \(failures) of \(documents.count) documents changed")
        let all = sources.joined(separator: "\n")
        for (name, marker) in [("a tab", "\t"), ("a trailing space", " \n"), ("a comment", "\n#"), ("a - line", "\n- "), ("an indented line", "\n  "), ("a ... closing line", "\n..."), ("a quote", "\""), ("an empty body", "---\n---")] {
            #expect(all.contains(marker), "clause 15.4 (seed \(seed)): the generator never produced \(name)")
        }
    }
}
