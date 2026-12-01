import Foundation
import Testing
import MarkdownFormatContract
import MarkdownFormat

// markdown-conversion, Requirements 5 to 7: lists, tables, raw HTML.

@MainActor
struct B1ConversionListsTablesRawTests {
    // clear-clause: markdown-conversion#5.1
    @Test("markdown-conversion#5.1: list items and their markers")
    func listItems() async throws {
        let h = try await B1Harness.shared()
        await h.html("* a\n* b", #"<ul data-line="0" data-marker="*"><li data-line="0">a</li><li data-line="1">b</li></ul>"#, "5.1")
        await h.html("3. a\n4. b", #"<ol data-line="0" data-marker="." start="3"><li data-line="0">a</li><li data-line="1">b</li></ol>"#, "5.1")
        await h.html("1) a", #"<ol data-line="0" data-marker=")"><li data-line="0">a</li></ol>"#, "5.1")
        await h.html("-a", #"<p data-line="0">-a</p>"#, "5.1")
        await h.html("1.a", #"<p data-line="0">1.a</p>"#, "5.1")
        await h.html("+ x", #"<ul data-line="0" data-marker="+"><li data-line="0">x</li></ul>"#, "5.1")
        await h.html("123456789. a", #"<ol data-line="0" data-marker="." start="123456789"><li data-line="0">a</li></ol>"#, "5.1")
        await h.html("1234567890. a", #"<p data-line="0">1234567890. a</p>"#, "5.1")
        await h.html("   - a", #"<ul data-line="0" data-marker="-"><li data-line="0">a</li></ul>"#, "5.1")
    }

    // clear-clause: markdown-conversion#5.2
    @Test("markdown-conversion#5.2: lists end where the marker changes")
    func listEnds() async throws {
        let h = try await B1Harness.shared()
        await h.html("- a\n* b", #"<ul data-line="0" data-marker="-"><li data-line="0">a</li></ul><ul data-line="1" data-marker="*"><li data-line="1">b</li></ul>"#, "5.2")
        await h.html("- a\n1. b", #"<ul data-line="0" data-marker="-"><li data-line="0">a</li></ul><ol data-line="1" data-marker="."><li data-line="1">b</li></ol>"#, "5.2")
        await h.html("1. a\n2) b", #"<ol data-line="0" data-marker="."><li data-line="0">a</li></ol><ol data-line="1" data-marker=")" start="2"><li data-line="1">b</li></ol>"#, "5.2")
        await h.html("- a\n***\n- b", #"<ul data-line="0" data-marker="-"><li data-line="0">a</li></ul><hr data-line="1"><ul data-line="2" data-marker="-"><li data-line="2">b</li></ul>"#, "5.2")
    }

    // clear-clause: markdown-conversion#5.3
    @Test("markdown-conversion#5.3: item content, lazy lines and nesting")
    func itemContent() async throws {
        let h = try await B1Harness.shared()
        await h.html("- a\n  - b", #"<ul data-line="0" data-marker="-"><li data-line="0">a<ul data-line="1" data-marker="-"><li data-line="1">b</li></ul></li></ul>"#, "5.3")
        await h.htmlContains("1. a\n  - b", [#"<li data-line="0">a<ul data-line="1" data-marker="-"><li data-line="1">b</li></ul></li>"#], "5.3")
        await h.html("- a\n - b", #"<ul data-line="0" data-marker="-"><li data-line="0">a</li><li data-line="1">b</li></ul>"#, "5.3")
        await h.html("- a\n  b", #"<ul data-line="0" data-marker="-"><li data-line="0">a\#nb</li></ul>"#, "5.3")
        await h.html("- a\nb", #"<ul data-line="0" data-marker="-"><li data-line="0">a\#nb</li></ul>"#, "5.3")
        await h.htmlContains("- a\n\nb", [#"<ul data-line="0" data-marker="-"><li data-line="0">a</li></ul>"#, #"<p data-line="2">b</p>"#], "5.3")
        await h.htmlContains("10. a\n    - b", [#"<li data-line="0">a<ul data-line="1" data-marker="-"><li data-line="1">b</li></ul></li>"#], "5.3")
    }

    // clear-clause: markdown-conversion#5.4
    @Test("markdown-conversion#5.4: tight and loose lists")
    func looseLists() async throws {
        let h = try await B1Harness.shared()
        await h.html("- a\n\n- b", #"<ul data-line="0" data-marker="-"><li data-line="0"><p data-line="0">a</p></li><li data-line="2"><p data-line="2">b</p></li></ul>"#, "5.4")
        await h.html("- a\n\n  b", #"<ul data-line="0" data-marker="-"><li data-line="0"><p data-line="0">a</p><p data-line="2">b</p></li></ul>"#, "5.4")
        await h.html("- a\n- b", #"<ul data-line="0" data-marker="-"><li data-line="0">a</li><li data-line="1">b</li></ul>"#, "5.4")
    }

    // clear-clause: markdown-conversion#5.5
    @Test("markdown-conversion#5.5: task items")
    func taskItems() async throws {
        let h = try await B1Harness.shared()
        await h.html("- [ ] todo\n- [x] done", #"<ul data-line="0" data-marker="-"><li class="task" data-line="0"><input type="checkbox" contenteditable="false">todo</li><li class="task" data-line="1"><input type="checkbox" contenteditable="false" checked>done</li></ul>"#, "5.5")
        await h.htmlContains("1. [x] done", [#"<ol data-line="0" data-marker=".">"#, #"<li class="task" data-line="0"><input type="checkbox" contenteditable="false" checked>done</li>"#], "5.5")
        await h.htmlContains("- [X] big", [#"<input type="checkbox" contenteditable="false" checked>big"#], "5.5")
        await h.html("[ ] x", #"<p data-line="0">[ ] x</p>"#, "5.5")
        await h.html("- [x]a", #"<ul data-line="0" data-marker="-"><li data-line="0">[x]a</li></ul>"#, "5.5")
    }

    // clear-clause: markdown-conversion#6.1
    @Test("markdown-conversion#6.1: tables")
    func tables() async throws {
        let h = try await B1Harness.shared()
        await h.html("a | b\n--|--\n1 | 2", #"<table data-line="0"><thead><tr data-line="0"><th>a</th><th>b</th></tr></thead><tbody><tr data-line="2"><td>1</td><td>2</td></tr></tbody></table>"#, "6.1")
        await h.htmlContains("| a | b |\n|---|---|\n| x \\| y | z |", ["<td>x | y</td><td>z</td>"], "6.1")
        await h.html("| a | b |\nnot sep", #"<p data-line="0">| a | b |\#nnot sep</p>"#, "6.1")
        await h.html("| a |\n|---|", #"<table data-line="0"><thead><tr data-line="0"><th>a</th></tr></thead></table>"#, "6.1")
        await h.htmlContains("| **a** |\n|--|\n| `x` |", ["<th><strong>a</strong></th>", "<td><code>x</code></td>"], "6.1")
        await h.htmlContains("a | b\n--|--\n1 | 2\nplain", [#"<p data-line="3">plain</p>"#, "</table>"], "6.1")
    }

    // clear-clause: markdown-conversion#6.2
    @Test("markdown-conversion#6.2: alignment and cell counts")
    func tableAlignment() async throws {
        let h = try await B1Harness.shared()
        await h.html("| a | b |\n| :-- | --: |\n| 1 | 2 |", #"<table data-line="0"><thead><tr data-line="0"><th style="text-align: left">a</th><th style="text-align: right">b</th></tr></thead><tbody><tr data-line="2"><td style="text-align: left">1</td><td style="text-align: right">2</td></tr></tbody></table>"#, "6.2")
        await h.htmlContains("| a | b |\n|---|---|\n| 1 |", ["<td>1</td><td></td>"], "6.2")
        await h.htmlContains("| a |\n|---|\n| 1 | 2 |", ["<td>1</td>"], "6.2")
        let out = try await h.toHTML("| a |\n|---|\n| 1 | 2 |")
        #expect(!out.contains("<td>2</td>"), "clause 6.2: an extra cell was kept: \(out.debugDescription)")
        await h.htmlContains("| a |\n| :-: |\n| 1 |", [#"<th style="text-align: center">a</th>"#, #"<td style="text-align: center">1</td>"#], "6.2")
    }

    // clear-clause: markdown-conversion#6.2
    @Test("markdown-conversion#6.2: property: every body row has as many cells as the header, aligned like its column")
    func tableShapeProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        var inputs: [String] = [], columnsList: [[String]] = []
        for _ in 0..<120 {
            let columns = rng.b1Int(1...5)
            let aligns = (0..<columns).map { _ in rng.b1Pick(["---", ":--", "--:", ":-:"]) }
            var lines = ["| " + (0..<columns).map { "h\($0)" }.joined(separator: " | ") + " |", "| " + aligns.joined(separator: " | ") + " |"]
            for r in 0..<rng.b1Int(1...4) {
                let cells = rng.b1Int(0...7)
                lines.append("| " + (0..<cells).map { "r\(r)c\($0)" }.joined(separator: " | ") + " |")
            }
            inputs.append(lines.joined(separator: "\n"))
            columnsList.append(aligns)
        }
        let json = try await h.string("""
        return JSON.stringify(list.map(m => {
          const doc = b1Parse(harnessToHTML(m));
          const rows = Array.from(doc.querySelectorAll('tr'));
          return rows.map(r => Array.from(r.children).map(c => c.getAttribute('style') || ''));
        }))
        """, ["list": inputs])
        let shapes = try JSONDecoder().decode([[[String]]].self, from: Data(json.utf8))
        let style = ["---": "", ":--": "text-align: left", "--:": "text-align: right", ":-:": "text-align: center"]
        for i in inputs.indices {
            let expected = columnsList[i].map { style[$0]! }
            #expect(!shapes[i].isEmpty, "clause 6.2 (seed \(seed)): no table for \(inputs[i].debugDescription)")
            for (r, row) in shapes[i].enumerated() {
                #expect(row == expected, "clause 6.2 (seed \(seed)): row \(r) of \(inputs[i].debugDescription) has cell styles \(row), expected \(expected)")
            }
        }
    }

    // clear-clause: markdown-conversion#7.1
    @Test("markdown-conversion#7.1: raw HTML blocks")
    func rawBlocks() async throws {
        let h = try await B1Harness.shared()
        await h.html("<div>\nhi\n</div>", #"<div data-line="0" class="md-raw" contenteditable="false" data-raw="&lt;div&gt;\#nhi\#n&lt;/div&gt;"><div>\#nhi\#n</div></div>"#, "7.1")
        let comment = try await h.rawBlock("<!-- a -->\ntext\n\nafter")
        #expect(comment?.source == "<!-- a -->\ntext", "clause 7.1: expected data-raw \"<!-- a -->\\ntext\", got \(String(describing: comment?.source))")
        let out = try await h.toHTML("<!-- a -->\ntext\n\nafter")
        #expect(out.hasSuffix(#"<p data-line="3">after</p>"#), "clause 7.1: expected the paragraph after the raw block, got \(out.debugDescription)")
        let custom = try await h.rawBlock("<custom-el>")
        #expect(custom?.source == "<custom-el>", "clause 7.1: a single tag line should be a raw block, got \(String(describing: custom))")
        await h.html("<custom-el>text", #"<p data-line="0">&lt;custom-el&gt;text</p>"#, "7.1")
        let closing = try await h.rawBlock("</div>")
        #expect(closing?.source == "</div>", "clause 7.1: a closing tag of a known block element should be a raw block, got \(String(describing: closing))")
        let indented = try await h.rawBlock("   <div>x</div>")
        #expect(indented != nil, "clause 7.1: up to three spaces before a tag still make a raw block")
        let fourSpaces = try await h.rawBlock("    <div>x</div>")
        #expect(fourSpaces == nil, "clause 7.1: four spaces make indented code, not a raw block")
        let upper = try await h.rawBlock("<DIV>x</DIV>")
        #expect(upper?.source == "<DIV>x</DIV>", "clause 7.1: tag names match in any case, got \(String(describing: upper))")
    }

    // clear-clause: markdown-conversion#7.1
    @Test("markdown-conversion#7.1: property: data-raw is the block's exact source, whatever it holds", .timeLimit(.minutes(2)))
    func rawSourceProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        var sources: [String] = []
        for _ in 0..<120 {
            let tag = rng.b1Pick(["div", "section", "details", "table", "p"])
            let attrs = rng.b1Pick(["", " class=\"a\"", " onclick=\"x()\"", " data-q='a\"b'", " title=\"&amp; &lt; <\"", " style=\"color:red\""])
            var lines = ["<\(tag)\(attrs)>"]
            for _ in 0..<rng.b1Int(0...3) {
                lines.append((0..<rng.b1Int(1...5)).map { _ in rng.b1Pick(["a", "b", "&", "<", ">", "\"", "'", "&amp;", "*", "_", "`", "é", "😀", "<b>", "</i>", "#", "x y"]) }.joined())
            }
            lines.append("</\(tag)>")
            sources.append(lines.joined(separator: "\n"))
        }
        let json = try await h.string("""
        return JSON.stringify(list.map(m => { const raw = b1Parse(harnessToHTML(m)).querySelector('div.md-raw'); return raw ? raw.getAttribute('data-raw') : null; }))
        """, ["list": sources])
        let sourcesBack = try JSONDecoder().decode([String?].self, from: Data(json.utf8))
        for i in sources.indices {
            #expect(sourcesBack[i] == sources[i], "clause 7.1 (seed \(seed)): data-raw for \(sources[i].debugDescription) was \(String(describing: sourcesBack[i]))")
        }
    }

    // clear-clause: markdown-conversion#7.2
    @Test("markdown-conversion#7.2: inline HTML shows as text")
    func inlineHTML() async throws {
        let h = try await B1Harness.shared()
        await h.html("text <b>x</b>", #"<p data-line="0">text &lt;b&gt;x&lt;/b&gt;</p>"#, "7.2")
        await h.html("<span>inline</span>", #"<p data-line="0">&lt;span&gt;inline&lt;/span&gt;</p>"#, "7.2")
    }

    // clear-clause: markdown-conversion#7.2
    @Test("markdown-conversion#7.2: property: tags in paragraph text never become elements (except line breaks)")
    func inlineHTMLProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let tags = ["<b>", "</b>", "<i>", "<span>", "</span>", "<a href=\"u\">", "</a>", "<img src=x>", "<u>", "<em>", "<code>", "<font color=red>", "<custom-el>"]
        let inputs = (0..<150).map { _ in
            "w " + (0..<rng.b1Int(1...6)).map { _ in rng.b1Chance(50) ? rng.b1Pick(tags) : rng.b1Pick(["x", "y z", "q"]) }.joined(separator: " ")
        }
        let json = try await h.string("""
        return JSON.stringify(list.map(m => { const doc = b1Parse(harnessToHTML(m)); return { kids: Array.from(doc.querySelectorAll('p *')).map(e => e.tagName), text: doc.querySelector('p').textContent }; }))
        """, ["list": inputs])
        struct Result: Decodable { var kids: [String]; var text: String }
        let results = try JSONDecoder().decode([Result].self, from: Data(json.utf8))
        for i in inputs.indices {
            #expect(results[i].kids.isEmpty, "clause 7.2 (seed \(seed)): \(inputs[i].debugDescription) produced elements \(results[i].kids)")
            #expect(results[i].text == inputs[i], "clause 7.2 (seed \(seed)): \(inputs[i].debugDescription) shows text \(results[i].text.debugDescription)")
        }
    }
}
