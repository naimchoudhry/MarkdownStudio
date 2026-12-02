import Foundation
import Testing
import WebKit
import MarkdownFormatContract
import MarkdownFormat

// markdown-conversion, Requirement 12: writing inline text (DOM to Markdown).

@MainActor
struct B1ConversionWritingInlineTests {
    // clear-clause: markdown-conversion#12.1
    @Test("markdown-conversion#12.1: inline formatting elements")
    func formatting() async throws {
        let h = try await B1Harness.shared()
        await h.md("<p><span style=\"font-weight: bold\">x</span></p>", "**x**\n", "12.1")
        await h.md("<p><span style=\"font-family: Menlo\">x</span></p>", "`x`\n", "12.1")
        await h.md("<p><b style=\"font-weight: normal\">x</b></p>", "x\n", "12.1")
        await h.md("<p><u>under</u></p>", "under\n", "12.1")
        await h.md("<p><em><strong>x</strong></em></p>", "***x***\n", "12.1")
        await h.md("<p><strong>a</strong> <b>b</b> <em>c</em> <i>d</i> <del>e</del> <s>f</s> <strike>g</strike></p>", "**a** **b** *c* *d* ~~e~~ ~~f~~ ~~g~~\n", "12.1")
        await h.md("<p><code>a</code> <kbd>b</kbd> <samp>c</samp> <tt>d</tt></p>", "`a` `b` `c` `d`\n", "12.1")
        await h.md("<p><span style=\"font-weight: 600\">x</span><span style=\"font-style: italic\"> y</span><span style=\"text-decoration: line-through\"> z</span></p>", "**x** *y* ~~z~~\n", "12.1")
        await h.md("<p><span style=\"font-weight: 500\">x</span></p>", "x\n", "12.1")
        await h.md("<p><span style=\"font-weight: 700\">x</span></p>", "**x**\n", "12.1")
        await h.md("<p><b style=\"font-weight: 100\">x</b><b style=\"font-weight: 500\">y</b></p>", "xy\n", "12.1")
        await h.md("<p><b style=\"font-weight: 600\">x</b></p>", "**x**\n", "12.1")
        await h.md("<p><i style=\"font-style: normal\">x</i></p>", "x\n", "12.1")
        await h.md("<p><span style=\"font-family: 'Courier New'\">a</span> <span style=\"font-family: monospace\">b</span> <span style=\"font-family: Consolas\">c</span></p>", "`a` `b` `c`\n", "12.1")
        await h.md("<p><font color=\"red\">x</font></p>", "x\n", "12.1")
    }

    // clear-clause: markdown-conversion#12.2
    @Test("markdown-conversion#12.2: adjacent elements merge")
    func merging() async throws {
        let h = try await B1Harness.shared()
        await h.md("<p><b>a</b><b>b</b></p>", "**ab**\n", "12.2")
        await h.md("<p><del>x</del><s>y</s></p>", "~~xy~~\n", "12.2")
        await h.md("<p><strong>a<strong>b</strong></strong></p>", "**ab**\n", "12.2")
        await h.md("<p><i>a</i><em>b</em></p>", "*ab*\n", "12.2")
    }

    // clear-clause: markdown-conversion#12.3
    @Test("markdown-conversion#12.3: whitespace moves outside the delimiters")
    func innerWhitespace() async throws {
        let h = try await B1Harness.shared()
        await h.md("<p><strong>a </strong>b</p>", "**a** b\n", "12.3")
        await h.md("<p>x<em> a </em>y</p>", "x *a* y\n", "12.3")
        await h.md("<p><b></b>x</p>", "x\n", "12.3")
        await h.md("<p>x<b> </b>y</p>", "x y\n", "12.3")
        await h.md("<p>x<del></del>y</p>", "xy\n", "12.3")
    }

    // clear-clause: markdown-conversion#12.3
    @Test("markdown-conversion#12.3: property: no delimiter sits next to whitespace on its inner side")
    func innerWhitespaceProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        var htmls: [String] = [], expected: [String] = []
        for _ in 0..<150 {
            let (tag, mark) = rng.b1Pick([("b", "**"), ("em", "*"), ("del", "~~"), ("strong", "**"), ("i", "*"), ("s", "~~")])
            let left = rng.b1Pick(["", " ", "  ", "\t", "\u{00A0}"])
            let right = rng.b1Pick(["", " ", "  ", "\t", "\u{00A0}"])
            htmls.append("<p>w1<\(tag)>\(left)w2\(right)</\(tag)>w3</p>")
            expected.append("w1" + (left.isEmpty ? "" : " ") + mark + "w2" + mark + (right.isEmpty ? "" : " ") + "w3\n")
        }
        let outputs = try await h.fromHTMLs(htmls)
        for i in htmls.indices {
            #expect(outputs[i] == expected[i], "clause 12.3 (seed \(seed)): \(htmls[i].debugDescription) expected \(expected[i].debugDescription), got \(outputs[i].debugDescription)")
        }
    }

    // clear-clause: markdown-conversion#12.4
    @Test("markdown-conversion#12.4: code spans")
    func codeSpans() async throws {
        let h = try await B1Harness.shared()
        await h.md("<p><code>a`b</code></p>", "``a`b``\n", "12.4")
        await h.md("<p><code>`a</code></p>", "`` `a ``\n", "12.4")
        await h.md("<p>a<code></code>b</p>", "ab\n", "12.4")
        await h.md("<p><code>a``b</code></p>", "```a``b```\n", "12.4")
        await h.md("<p><code>a`b``c</code></p>", "```a`b``c```\n", "12.4")
        await h.md("<p><code>a\nb</code></p>", "`a b`\n", "12.4")
        await h.md("<p><code>a&nbsp;b</code></p>", "`a b`\n", "12.4")
        await h.md("<p><code> a </code></p>", "`  a  `\n", "12.4")
        await h.md("<p><code>a`</code></p>", "`` a` ``\n", "12.4")
    }

    // clear-clause: markdown-conversion#12.4
    @Test("markdown-conversion#12.4: property: a written code span reads back as the same code")
    func codeSpanProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        var codes: [String] = []
        for _ in 0..<150 {
            var text = (0..<rng.b1Int(1...8)).map { _ in rng.b1Pick(["`", "``", "```", "a", "b", " ", "*", "_", "<"]) }.joined()
            while text.contains("  ") { text = text.replacingOccurrences(of: "  ", with: " ") }
            codes.append("w" + text + "w")
        }
        let htmls = codes.map { "<p><code>" + B1Oracle.escapeCode($0) + "</code></p>" }
        let written = try await h.fromHTMLs(htmls)
        let back = try await h.toHTMLs(written)
        for i in codes.indices {
            let normalized = codes[i]
            let expected = "<p data-line=\"0\"><code>\(B1Oracle.escapeCode(normalized))</code></p>"
            #expect(back[i] == expected, "clause 12.4 (seed \(seed)): code \(normalized.debugDescription) was written as \(written[i].debugDescription) and read back as \(back[i].debugDescription)")
        }
    }

    // clear-clause: markdown-conversion#12.5
    @Test("markdown-conversion#12.5: text is escaped so it reads back unchanged")
    func escaping() async throws {
        let h = try await B1Harness.shared()
        await h.md("<p>a*b</p>", "a\\*b\n", "12.5")
        await h.md("<p>a * b</p>", "a * b\n", "12.5")
        await h.md("<p>a_b _c</p>", "a_b \\_c\n", "12.5")
        await h.md("<p>a [b] c</p>", "a \\[b\\] c\n", "12.5")
        await h.md("<p>&lt;div&gt;</p>", "\\<div>\n", "12.5")
        await h.md("<p>&amp;copy;</p>", "\\&copy;\n", "12.5")
        await h.md("<p>~~x~~</p>", "\\~\\~x\\~\\~\n", "12.5")
        await h.md("<p>\\ back</p>", "\\\\ back\n", "12.5")
        await h.md("<p>a`b</p>", "a\\`b\n", "12.5")
        await h.md("<p>x_y</p>", "x_y\n", "12.5")
        await h.md("<p>a &lt; b</p>", "a < b\n", "12.5")
        await h.md("<p>a~b</p>", "a~b\n", "12.5")
        await h.md("<p>_x</p>", "\\_x\n", "12.5")
        await h.md("<p>x_</p>", "x\\_\n", "12.5")
        await h.md("<p>*a</p>", "\\*a\n", "12.5")
        await h.md("<p>a*</p>", "a\\*\n", "12.5")
        await h.md("<p>[x</p>", "[x\n", "12.5")
        await h.md("<p>a ](b</p>", "a \\](b\n", "12.5")
        await h.md("<p>a &lt;b</p>", "a \\<b\n", "12.5")
        await h.md("<p>a &lt;/b</p>", "a \\</b\n", "12.5")
        await h.md("<p>a &lt;!b</p>", "a \\<!b\n", "12.5")
        await h.md("<p>a &lt;?b</p>", "a \\<?b\n", "12.5")
        await h.md("<p>a &lt;1</p>", "a <1\n", "12.5")
        await h.md("<p>&amp;copy</p>", "&copy\n", "12.5")
        await h.md("<p>a &amp; b</p>", "a & b\n", "12.5")
    }

    // clear-clause: markdown-conversion#12.5
    @Test("markdown-conversion#12.5: property: random text written as a paragraph reads back as the same text", .timeLimit(.minutes(2)))
    func escapingProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let atoms = ["a", "b", "x", "1", "2", " ", " ", "*", "_", "`", "~", "\\", "[", "]", "(", ")", "<", ">", "&", "#", "-", "+", "=", ".", "!", "?", ";", "|", ":", "/"]
        var texts: [String] = []
        while texts.count < 200 {
            let raw = (0..<rng.b1Int(1...14)).map { _ in rng.b1Pick(atoms) }.joined()
            var text = raw.split(separator: " ", omittingEmptySubsequences: true).joined(separator: " ")
            text = text.trimmingCharacters(in: .whitespaces)
            // "&#" starts a numeric entity, which 12.5 does not name; leave it out
            if text.isEmpty || text.contains("&#") || text.range(of: "&[0-9]", options: .regularExpression) != nil { continue }
            texts.append(text)
        }
        let htmls = texts.map { "<p>" + B1Oracle.escapeCode($0) + "</p>" }
        let written = try await h.fromHTMLs(htmls)
        let json = try await h.string("return JSON.stringify(list.map(m => { const doc = b1Parse(harnessToHTML(m)); return { count: doc.body.children.length, tag: doc.body.children[0] && doc.body.children[0].tagName, text: doc.body.textContent }; }))", ["list": written])
        struct Result: Decodable { var count: Int; var tag: String?; var text: String }
        let results = try JSONDecoder().decode([Result].self, from: Data(json.utf8))
        for i in texts.indices {
            #expect(results[i].count == 1 && results[i].tag == "P" && results[i].text == texts[i], "clause 12.5 (seed \(seed)): text \(texts[i].debugDescription) was written as \(written[i].debugDescription) and reads back as \(results[i])")
        }
    }

    // clear-clause: markdown-conversion#12.6
    @Test("markdown-conversion#12.6: whitespace is normalised")
    func whitespace() async throws {
        let h = try await B1Harness.shared()
        await h.md("<p>  lots   of   space  </p>", "lots of space\n", "12.6")
        await h.md("<p>x\n\n\ny</p>", "x\ny\n", "12.6")
        await h.md("<p>a&nbsp;&nbsp;b</p>", "a b\n", "12.6")
        await h.md("<p>a\t\tb</p>", "a b\n", "12.6")
        await h.md("<p>a &nbsp; b</p>", "a b\n", "12.6")
    }

    // clear-clause: markdown-conversion#12.7
    @Test("markdown-conversion#12.7: line breaks")
    func lineBreaks() async throws {
        let h = try await B1Harness.shared()
        await h.md("<p>a<br>b</p>", "a\\\nb\n", "12.7")
        await h.md("<p>a<br></p>", "a\n", "12.7")
        await h.md("<p>a<br><br></p>", "a\n", "12.7")
        let out = try await h.fromHTML("<p>a<br>b</p>")
        #expect(!out.contains("  \n"), "clause 12.7: a trailing-space hard break was written: \(out.debugDescription)")
    }

    // clear-clause: markdown-conversion#12.8
    @Test("markdown-conversion#12.8: links")
    func links() async throws {
        let h = try await B1Harness.shared()
        await h.md("<p><a href=\"https://e.com\">https://e.com</a></p>", "https://e.com\n", "12.8")
        await h.md("<p><a href=\"https://e.com/x.\">https://e.com/x.</a></p>", "[https://e.com/x.](https://e.com/x.)\n", "12.8")
        await h.md("<p><a href=\"u v\">x</a></p>", "[x](u%20v)\n", "12.8")
        await h.md("<p><a href=\"u(1\">x</a></p>", "[x](u%281)\n", "12.8")
        await h.md("<p><a>no href</a></p>", "no href\n", "12.8")
        await h.md("<p><a href=\"u\" title=\"T\">x</a></p>", "[x](u \"T\")\n", "12.8")
        await h.md("<p><a href=\"u\" title='a\"b'>x</a></p>", "[x](u \"a&quot;b\")\n", "12.8")
        await h.md("<p><a href=\"u(1)\">x</a></p>", "[x](u(1))\n", "12.8")
        await h.md("<p><a href=\"u)\">x</a></p>", "[x](u%29)\n", "12.8")
        await h.md("<p><a href=\"https://e.com/a_\">https://e.com/a_</a></p>", "[https://e.com/a\\_](https://e.com/a_)\n", "12.8")
        await h.md("<p><a href=\"ftp://e.com\">ftp://e.com</a></p>", "[ftp://e.com](ftp://e.com)\n", "12.8")
        await h.md("<p><a href=\"http://e.com/p\">http://e.com/p</a></p>", "http://e.com/p\n", "12.8")
        await h.md("<p><a href=\"u\">a <b>b</b></a></p>", "[a **b**](u)\n", "12.8")
    }

    // clear-clause: markdown-conversion#12.9
    @Test("markdown-conversion#12.9: images")
    func images() async throws {
        let h = try await B1Harness.shared()
        await h.md("<p><img src=\"a b.png\" alt=\"x*\" title='q\"t'></p>", "![x\\*](a%20b.png \"q&quot;t\")\n", "12.9")
        await h.md("<p><img src=\"a.png\"></p>", "![](a.png)\n", "12.9")
        await h.md("<p><img src=\"a.png\" alt=\"x\" title=\"T\"></p>", "![x](a.png \"T\")\n", "12.9")
        await h.md("<p><img src=\"a(1.png\" alt=\"x\"></p>", "![x](a%281.png)\n", "12.9")
    }

    // clear-clause: markdown-conversion#12.10
    @Test("markdown-conversion#12.10: input, script, style and template write nothing")
    func ignoredElements() async throws {
        let h = try await B1Harness.shared()
        await h.md("<p>x<script>bad</script>y</p>", "xy\n", "12.10")
        await h.md("<p>x<style>p{}</style>y</p>", "xy\n", "12.10")
        await h.md("<p>x<template>t</template>y</p>", "xy\n", "12.10")
        await h.md("<p>a<input>b</p>", "ab\n", "12.10")
    }

    // clear-clause: markdown-conversion#12.11
    @Test("markdown-conversion#12.11: isInlineCode")
    func isInlineCode() async throws {
        let h = try await B1Harness.shared()
        let value = try await h.eval("""
        const make = (tag, style) => { const e = document.createElement(tag); if (style) e.setAttribute('style', style); return e; };
        const pre = document.createElement('pre'); pre.textContent = 'code text';
        return {
          code: Markdown.isInlineCode(make('code')),
          kbd: Markdown.isInlineCode(make('kbd')),
          samp: Markdown.isInlineCode(make('samp')),
          tt: Markdown.isInlineCode(make('tt')),
          mono: Markdown.isInlineCode(make('span', 'font-family: Menlo')),
          b: Markdown.isInlineCode(make('b')),
          boldSpan: Markdown.isInlineCode(make('span', 'font-weight: bold')),
          text: Markdown.isInlineCode(document.createTextNode('x')),
          preText: Markdown.isInlineCode(pre.firstChild),
          pre: Markdown.isInlineCode(pre),
          comment: Markdown.isInlineCode(document.createComment('c')),
        };
        """) as? [String: Any]
        let expected: [String: Bool] = ["code": true, "kbd": true, "samp": true, "tt": true, "mono": true, "b": false, "boldSpan": false, "text": false, "preText": false, "pre": false, "comment": false]
        for (key, want) in expected {
            let got = value?[key] as? Bool
            #expect(got == want, "clause 12.11: isInlineCode(\(key)) expected \(want), got \(String(describing: got))")
        }
    }
}
