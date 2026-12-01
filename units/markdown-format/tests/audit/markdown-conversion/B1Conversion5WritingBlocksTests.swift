import Foundation
import Testing
import MarkdownFormatContract
import MarkdownFormat

// markdown-conversion, Requirement 11: writing blocks (DOM to Markdown).

@MainActor
struct B1ConversionWritingBlocksTests {
    // clear-clause: markdown-conversion#11.1
    @Test("markdown-conversion#11.1: blocks are separated by one blank line and end with one line break")
    func blockSeparation() async throws {
        let h = try await B1Harness.shared()
        await h.md("<p>line1</p><p>line2</p>", "line1\n\nline2\n", "11.1")
        await h.md("<p>  </p>", "", "11.1")
        await h.md("<h1></h1>", "", "11.1")
        await h.md("<blockquote></blockquote>", "", "11.1")
        await h.md("", "", "11.1")
        await h.md("<p>a</p><p></p><p>b</p>", "a\n\nb\n", "11.1")
        await h.md("<p>a</p>\n\n\n<p>b</p>\n\n", "a\n\nb\n", "11.1")
    }

    // clear-clause: markdown-conversion#11.2
    @Test("markdown-conversion#11.2: headings")
    func headings() async throws {
        let h = try await B1Harness.shared()
        await h.md("<h2>a<br>b</h2>", "## a b\n", "11.2")
        await h.md("<h3>t <code>c</code></h3>", "### t `c`\n", "11.2")
        for level in 1...6 { await h.md("<h\(level)>x</h\(level)>", "\(String(repeating: "#", count: level)) x\n", "11.2") }
        await h.md("<h2></h2><p>a</p>", "a\n", "11.2")
    }

    // clear-clause: markdown-conversion#11.3
    @Test("markdown-conversion#11.3: paragraphs, containers and loose inline content")
    func containers() async throws {
        let h = try await B1Harness.shared()
        await h.md("<div>plain div</div>", "plain div\n", "11.3")
        await h.md("text only", "text only\n", "11.3")
        await h.md("<section><p>a</p><p>b</p></section>", "a\n\nb\n", "11.3")
        await h.md("<article>x</article>", "x\n", "11.3")
        await h.md("<p>a</p>between<p>b</p>", "a\n\nbetween\n\nb\n", "11.3")
        await h.md("<p>a</p><b>bold</b> tail", "a\n\n**bold** tail\n", "11.3")
    }

    // clear-clause: markdown-conversion#11.4
    @Test("markdown-conversion#11.4: line starts that would make a block are escaped")
    func lineStartEscapes() async throws {
        let h = try await B1Harness.shared()
        await h.md("<p>1. x</p>", "1\\. x\n", "11.4")
        await h.md("<p>+ x</p>", "\\+ x\n", "11.4")
        await h.md("<p>&gt; x</p>", "\\> x\n", "11.4")
        await h.md("<p>===</p>", "\\===\n", "11.4")
        await h.md("<p>#tag</p>", "#tag\n", "11.4")
        await h.md("<p># x</p>", "\\# x\n", "11.4")
        await h.md("<p>- x</p>", "\\- x\n", "11.4")
        await h.md("<p>---</p>", "\\---\n", "11.4")
        await h.md("<p>1) x</p>", "1\\) x\n", "11.4")
        await h.md("<p>a<br># x</p>", "a\\\n\\# x\n", "11.4")
        await h.md("<p>a - b</p>", "a - b\n", "11.4")
        await h.md("<p>a 1. b</p>", "a 1. b\n", "11.4")
        await h.md("<p>1.x</p>", "1.x\n", "11.4")
        await h.md("<p>-x</p>", "-x\n", "11.4")
        await h.md("<p>a &gt; b</p>", "a > b\n", "11.4")
    }

    // clear-clause: markdown-conversion#11.5
    @Test("markdown-conversion#11.5: rules")
    func rules() async throws {
        let h = try await B1Harness.shared()
        await h.md("<hr>", "---\n", "11.5")
        await h.md("<p>a</p><hr><p>b</p>", "a\n\n---\n\nb\n", "11.5")
    }

    // clear-clause: markdown-conversion#11.6
    @Test("markdown-conversion#11.6: code blocks")
    func codeBlocks() async throws {
        let h = try await B1Harness.shared()
        await h.md("<pre><code>has ``` inside</code></pre>", "````\nhas ``` inside\n````\n", "11.6")
        await h.md("<pre data-lang=\"js\"><code>x\n\n</code></pre>", "```js\nx\n```\n", "11.6")
        await h.md("<pre><code class=\"language-py\">x</code></pre>", "```py\nx\n```\n", "11.6")
        await h.md("<pre><code></code></pre>", "```\n```\n", "11.6")
        await h.md("<pre><code class=\"lang-rb\">x</code></pre>", "```rb\nx\n```\n", "11.6")
        await h.md("<pre data-lang=\"js\"><code class=\"language-py\">x</code></pre>", "```js\nx\n```\n", "11.6")
        await h.md("<pre data-lang=\"js\"><code></code></pre>", "```js\n```\n", "11.6")
        await h.md("<pre><code>a&nbsp;b</code></pre>", "```\na b\n```\n", "11.6")
        await h.md("<pre><code>a `` b</code></pre>", "```\na `` b\n```\n", "11.6")
        await h.md("<pre><code>````</code></pre>", "`````\n````\n`````\n", "11.6")
        await h.md("<pre><code>&lt;b&gt; &amp;</code></pre>", "```\n<b> &\n```\n", "11.6")
    }

    // clear-clause: markdown-conversion#11.6
    @Test("markdown-conversion#11.6: property: the fence is longer than any run of backticks inside, and the block reads back")
    func fenceProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        var codes: [String] = []
        for _ in 0..<150 {
            var lines = (0..<rng.b1Int(1...4)).map { _ in
                (0..<rng.b1Int(1...8)).map { _ in rng.b1Pick(["`", "``", "```", "````", "a", "b", " ", "<", "&", "*"]) }.joined()
            }
            lines[0] = "x" + lines[0]
            lines[lines.count - 1] += "y"
            codes.append(lines.joined(separator: "\n"))
        }
        let htmls = codes.map { "<pre><code>" + B1Oracle.escapeCode($0) + "</code></pre>" }
        let outputs = try await h.fromHTMLs(htmls)
        for i in codes.indices {
            let fence = B1Oracle.fence(for: codes[i])
            let expected = "\(fence)\n\(codes[i])\n\(fence)\n"
            #expect(outputs[i] == expected, "clause 11.6 (seed \(seed)): code \(codes[i].debugDescription) expected \(expected.debugDescription), got \(outputs[i].debugDescription)")
        }
        // and the written Markdown reads back as the same code
        let back = try await h.toHTMLs(outputs)
        for i in codes.indices {
            let expected = "<pre data-line=\"0\"><code>\(B1Oracle.escapeCode(codes[i]))</code></pre>"
            #expect(back[i] == expected, "clause 11.6 (seed \(seed)): the fence written for \(codes[i].debugDescription) did not read back: \(back[i].debugDescription)")
        }
    }

    // clear-clause: markdown-conversion#11.7
    @Test("markdown-conversion#11.7: lists")
    func lists() async throws {
        let h = try await B1Harness.shared()
        await h.md("<ul><li>a</li><ul><li>b</li></ul></ul>", "- a\n  - b\n", "11.7")
        await h.md("<ol start=\"5\"><li>a</li></ol>", "5. a\n", "11.7")
        await h.md("<ol data-marker=\")\"><li>a</li></ol>", "1) a\n", "11.7")
        await h.md("<ul data-marker=\"+\"><li>a</li></ul>", "+ a\n", "11.7")
        await h.md("<ul><li><p>a</p></li><li><p>b</p></li></ul>", "- a\n\n- b\n", "11.7")
        await h.md("<ul><li><input type=\"checkbox\">a<ul><li><input type=\"checkbox\" checked>b</li></ul></li></ul>", "- [ ] a\n  - [x] b\n", "11.7")
        await h.md("<ul><li></li></ul>", "-\n", "11.7")
        await h.md("<li>stray</li>", "- stray\n", "11.7")
        await h.md("<ol start=\"3\"><li>a</li><li>b</li><li>c</li></ol>", "3. a\n4. b\n5. c\n", "11.7")
        await h.md("<ol><li>a</li><li>b</li></ol>", "1. a\n2. b\n", "11.7")
        await h.md("<ol start=\"9\"><li>a<ul><li>b</li></ul></li><li>c</li></ol>", "9. a\n   - b\n10. c\n", "11.7")
        await h.md("<ul><li>a<br>b</li></ul>", "- a\\\n  b\n", "11.7")
        await h.md("<ul data-marker=\"x\"><li>a</li></ul>", "- a\n", "11.7")
        await h.md("<ul data-marker=\"*\"><li>a</li><li>b</li></ul>", "* a\n* b\n", "11.7")
        await h.md("<ol><li><input type=\"checkbox\" checked>a</li></ol>", "1. [x] a\n", "11.7")
        await h.md("<ul><li><p>a</p><p>b</p></li></ul>", "- a\n\n  b\n", "11.7")
    }

    // clear-clause: markdown-conversion#11.8
    @Test("markdown-conversion#11.8: block quotes")
    func blockQuotes() async throws {
        let h = try await B1Harness.shared()
        await h.md("<blockquote><p>a</p><p>b</p></blockquote>", "> a\n>\n> b\n", "11.8")
        await h.md("<blockquote><blockquote><p>a</p></blockquote></blockquote>", "> > a\n", "11.8")
        await h.md("<blockquote><p>a<br>b</p></blockquote>", "> a\\\n> b\n", "11.8")
        await h.md("<blockquote><ul><li>a</li><li>b</li></ul></blockquote>", "> - a\n> - b\n", "11.8")
        await h.md("<blockquote><pre><code>x\n\ny</code></pre></blockquote>", "> ```\n> x\n>\n> y\n> ```\n", "11.8")
    }

    // clear-clause: markdown-conversion#11.9
    @Test("markdown-conversion#11.9: tables")
    func tables() async throws {
        let h = try await B1Harness.shared()
        await h.md("<table><tr><td>a|b</td><td>c<br>d</td></tr></table>", "| a\\|b | c<br>d |\n| --- | --- |\n", "11.9")
        await h.md("<table><tr><th style=\"text-align: center\">a</th><th align=\"right\">b</th></tr><tr><td>1</td></tr></table>", "| a | b |\n| :---: | ---: |\n| 1 |  |\n", "11.9")
        await h.md("<table><thead><tr><th align=\"left\">a</th></tr></thead><tbody><tr><td>1</td></tr></tbody></table>", "| a |\n| :--- |\n| 1 |\n", "11.9")
        await h.md("<table><tr><td>a</td></tr><tr><td>1</td><td>2</td></tr></table>", "| a |  |\n| --- | --- |\n| 1 | 2 |\n", "11.9")
        await h.md("<table><tr><td>a\nb</td></tr></table>", "| a b |\n| --- |\n", "11.9")
    }

    // clear-clause: markdown-conversion#11.9
    @Test("markdown-conversion#11.9: property: no cell leaves an unescaped pipe")
    func tablePipeProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        var htmls: [String] = [], cellTexts: [[String]] = []
        for _ in 0..<120 {
            let n = rng.b1Int(1...4)
            let cells = (0..<n).map { _ in (0..<rng.b1Int(1...4)).map { _ in rng.b1Pick(["a", "b", "|", "||", " ", "x"]) }.joined() }
            htmls.append("<table><tr>" + cells.map { "<td>x" + $0 + "y</td>" }.joined() + "</tr></table>")
            cellTexts.append(cells.map { "x" + $0 + "y" })
        }
        let outputs = try await h.fromHTMLs(htmls)
        for i in htmls.indices {
            let line = outputs[i].components(separatedBy: "\n")[0]
            var unescaped = 0
            var previous: Character = " "
            for c in line { if c == "|" && previous != "\\" { unescaped += 1 }; previous = c }
            let expectedPipes = cellTexts[i].count + 1
            #expect(unescaped == expectedPipes, "clause 11.9 (seed \(seed)): \(htmls[i].debugDescription) wrote \(line.debugDescription) with \(unescaped) unescaped pipes, expected \(expectedPipes)")
        }
    }

    // clear-clause: markdown-conversion#11.10
    @Test("markdown-conversion#11.10: raw HTML blocks are written as their source")
    func rawBlocks() async throws {
        let h = try await B1Harness.shared()
        await h.rt("<div onclick=\"x()\">hi<script>bad()</script></div>\n", "<div onclick=\"x()\">hi<script>bad()</script></div>\n", "11.10")
        await h.md("<div class=\"md-raw\" contenteditable=\"false\" data-raw=\"&lt;div&gt;x&lt;/div&gt;\"><div>different</div></div>", "<div>x</div>\n", "11.10")
        await h.md("<p>a</p><div class=\"md-raw\" data-raw=\"&lt;!-- c --&gt;\"></div><p>b</p>", "a\n\n<!-- c -->\n\nb\n", "11.10")
    }
}
