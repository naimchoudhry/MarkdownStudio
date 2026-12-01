import Foundation
import Testing
import MarkdownFormatContract
import MarkdownFormat

// markdown-conversion, Requirements 2 to 4: headings, paragraphs, breaks, code blocks, block quotes.

@MainActor
struct B1ConversionBlocksTests {
    // clear-clause: markdown-conversion#2.1
    @Test("markdown-conversion#2.1: ATX headings")
    func atxHeadings() async throws {
        let h = try await B1Harness.shared()
        await h.html("## Closing ##", #"<h2 data-line="0">Closing</h2>"#, "2.1")
        await h.html("#Not", #"<p data-line="0">#Not</p>"#, "2.1")
        await h.html("####### seven", #"<p data-line="0">####### seven</p>"#, "2.1")
        await h.html("   # three spaces", #"<h1 data-line="0">three spaces</h1>"#, "2.1")
        await h.html("    # four spaces", #"<pre data-line="0"><code># four spaces</code></pre>"#, "2.1")
        await h.html("#\ttab", #"<h1 data-line="0">tab</h1>"#, "2.1")
        await h.html("# *a* `b`", #"<h1 data-line="0"><em>a</em> <code>b</code></h1>"#, "2.1")
        await h.html("# a#", #"<h1 data-line="0">a#</h1>"#, "2.1")
    }

    // clear-clause: markdown-conversion#2.1
    @Test("markdown-conversion#2.1: property: one to six # make a heading of that level, seven or more do not")
    func atxHeadingsProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        var inputs: [String] = [], expected: [String] = []
        for _ in 0..<150 {
            let n = rng.b1Int(1...9)
            let word = rng.b1Pick(["alpha", "x", "é", "42", "😀"])
            let indent = String(repeating: " ", count: rng.b1Int(0...3))
            let gap = rng.b1Pick([" ", "  ", "\t"])
            inputs.append("\(indent)\(String(repeating: "#", count: n))\(gap)\(word)")
            expected.append(n <= 6 ? "<h\(n) data-line=\"0\">\(word)</h\(n)>" : "<p data-line=\"0\">\(String(repeating: "#", count: n))\(gap)\(word)</p>")
        }
        let outputs = try await h.toHTMLs(inputs)
        for i in inputs.indices {
            #expect(outputs[i] == expected[i], "clause 2.1 (seed \(seed)): \(inputs[i].debugDescription) expected \(expected[i].debugDescription), got \(outputs[i].debugDescription)")
        }
    }

    // clear-clause: markdown-conversion#2.2
    @Test("markdown-conversion#2.2: setext headings")
    func setextHeadings() async throws {
        let h = try await B1Harness.shared()
        await h.html("Title\n=====", #"<h1 data-line="0">Title</h1>"#, "2.2")
        await h.html("Sub\n---", #"<h2 data-line="0">Sub</h2>"#, "2.2")
        await h.html("a\n===\nb", #"<h1 data-line="0">a</h1><p data-line="2">b</p>"#, "2.2")
        await h.html("Title\n   ===  ", #"<h1 data-line="0">Title</h1>"#, "2.2")
        await h.html("Sub\n--", #"<h2 data-line="0">Sub</h2>"#, "2.2")
        await h.html("===", #"<p data-line="0">===</p>"#, "2.2")
        await h.html("# a\n===", #"<h1 data-line="0">a</h1><p data-line="1">===</p>"#, "2.2")
    }

    // clear-clause: markdown-conversion#2.3
    @Test("markdown-conversion#2.3: paragraphs keep their line breaks")
    func paragraphs() async throws {
        let h = try await B1Harness.shared()
        await h.html("a\nb", #"<p data-line="0">a\#nb</p>"#, "2.3")
        await h.html("  indented para", #"<p data-line="0">indented para</p>"#, "2.3")
        await h.html("Hello\n    not code", #"<p data-line="0">Hello\#nnot code</p>"#, "2.3")
        await h.html("a\n   b\n\t c", #"<p data-line="0">a\#nb\#nc</p>"#, "2.3")
        await h.html("a  ", #"<p data-line="0">a</p>"#, "2.3")
        await h.html("a\n\nb", #"<p data-line="0">a</p><p data-line="2">b</p>"#, "2.3")
    }

    // clear-clause: markdown-conversion#2.4
    @Test("markdown-conversion#2.4: what ends a paragraph")
    func paragraphEnds() async throws {
        let h = try await B1Harness.shared()
        await h.html("a\n- b", #"<p data-line="0">a</p><ul data-line="1" data-marker="-"><li data-line="1">b</li></ul>"#, "2.4")
        await h.html("a\n2. b", #"<p data-line="0">a\#n2. b</p>"#, "2.4")
        await h.html("a\n1. b", #"<p data-line="0">a</p><ol data-line="1" data-marker="."><li data-line="1">b</li></ol>"#, "2.4")
        await h.html("a\n# h", #"<p data-line="0">a</p><h1 data-line="1">h</h1>"#, "2.4")
        await h.html("a\n```\nx\n```", #"<p data-line="0">a</p><pre data-line="1"><code>x</code></pre>"#, "2.4")
        await h.html("a\n***", #"<p data-line="0">a</p><hr data-line="1">"#, "2.4")
        await h.html("a\n> q", #"<p data-line="0">a</p><blockquote data-line="1"><p data-line="1">q</p></blockquote>"#, "2.4")
        await h.htmlContains("a\n<div>x</div>", [#"<p data-line="0">a</p><div data-line="1" class="md-raw""#], "2.4")
        await h.htmlContains("a\n<!-- c -->", [#"<p data-line="0">a</p><div data-line="1" class="md-raw""#], "2.4")
        await h.html("a\n*", #"<p data-line="0">a\#n*</p>"#, "2.4")
        await h.html("a\n1.", #"<p data-line="0">a\#n1.</p>"#, "2.4")
    }

    // clear-clause: markdown-conversion#2.5
    @Test("markdown-conversion#2.5: thematic breaks")
    func thematicBreaks() async throws {
        let h = try await B1Harness.shared()
        await h.html("***", #"<hr data-line="0">"#, "2.5")
        await h.html("- - -", #"<hr data-line="0">"#, "2.5")
        await h.html("___", #"<hr data-line="0">"#, "2.5")
        await h.html("   ---", #"<hr data-line="0">"#, "2.5")
        await h.html("_ _ _", #"<hr data-line="0">"#, "2.5")
        await h.html("--", #"<p data-line="0">--</p>"#, "2.5")
    }

    // clear-clause: markdown-conversion#2.5
    @Test("markdown-conversion#2.5: property: three or more of - * _ with spaces or tabs between make a rule")
    func thematicBreaksProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        var inputs: [String] = []
        for _ in 0..<150 {
            let c = rng.b1Pick(["-", "*", "_"])
            let n = rng.b1Int(3...9)
            let indent = String(repeating: " ", count: rng.b1Int(0...3))
            let body = (0..<n).map { _ in c + rng.b1Pick(["", "", " ", "\t", "  "]) }.joined()
            inputs.append(indent + body)
        }
        let outputs = try await h.toHTMLs(inputs)
        for i in inputs.indices {
            #expect(outputs[i] == #"<hr data-line="0">"#, "clause 2.5 (seed \(seed)): \(inputs[i].debugDescription) expected a rule, got \(outputs[i].debugDescription)")
        }
    }

    // clear-clause: markdown-conversion#2.6
    @Test("markdown-conversion#2.6: hard line breaks")
    func hardBreaks() async throws {
        let h = try await B1Harness.shared()
        await h.html("a  \nb", #"<p data-line="0">a<br>b</p>"#, "2.6")
        await h.html("a\\\nb", #"<p data-line="0">a<br>b</p>"#, "2.6")
        await h.html("a<br>b<BR />c", #"<p data-line="0">a<br>b<br>c</p>"#, "2.6")
        await h.html("line\\", #"<p data-line="0">line\</p>"#, "2.6")
        await h.html("a   \nb", #"<p data-line="0">a<br>b</p>"#, "2.6")
        await h.html("a<br/>b", #"<p data-line="0">a<br>b</p>"#, "2.6")
        await h.html("a  ", #"<p data-line="0">a</p>"#, "2.6")
    }

    // clear-clause: markdown-conversion#3.1
    @Test("markdown-conversion#3.1: fenced code blocks")
    func fencedCode() async throws {
        let h = try await B1Harness.shared()
        await h.html("```swift\nlet a = 1\n```", #"<pre data-line="0" data-lang="swift"><code>let a = 1</code></pre>"#, "3.1")
        await h.html("````\n```\n````", #"<pre data-line="0"><code>```</code></pre>"#, "3.1")
        await h.html("  ```\n  x\n   y\n  ```", #"<pre data-line="0"><code>x\#n y</code></pre>"#, "3.1")
        await h.html("```a\"b\nx\n```", #"<pre data-line="0" data-lang="a&quot;b"><code>x</code></pre>"#, "3.1")
        await h.html("~~~py\nx\n~~~", #"<pre data-line="0" data-lang="py"><code>x</code></pre>"#, "3.1")
        await h.html("```js extra words\nx\n```", #"<pre data-line="0" data-lang="js"><code>x</code></pre>"#, "3.1")
        await h.html("````\nx\n```\n````", #"<pre data-line="0"><code>x\#n```</code></pre>"#, "3.1")
        await h.html("```\nx\n````  ", #"<pre data-line="0"><code>x</code></pre>"#, "3.1")
        await h.html("```\nx\n~~~\ny", #"<pre data-line="0"><code>x\#n~~~\#ny</code></pre>"#, "3.1")
    }

    // clear-clause: markdown-conversion#3.1
    @Test("markdown-conversion#3.1: a backtick fence whose info string has a backtick is not a fence; nothing inside is formatted")
    func fencedCodeEdges() async throws {
        let h = try await B1Harness.shared()
        let out = try await h.toHTML("```a`b\nx\n```")
        #expect(!out.hasPrefix("<pre"), "clause 3.1: a backtick fence with a backtick in its info string started a code block: \(out.debugDescription)")
        await h.html("```\n*a* [x](y) &amp; \\* <b>\n```", #"<pre data-line="0"><code>*a* [x](y) &amp;amp; \* &lt;b&gt;</code></pre>"#, "3.1")
    }

    // clear-clause: markdown-conversion#3.2
    @Test("markdown-conversion#3.2: indented code blocks")
    func indentedCode() async throws {
        let h = try await B1Harness.shared()
        await h.html("    code\n    more", #"<pre data-line="0"><code>code\#nmore</code></pre>"#, "3.2")
        await h.html("    a\n\n    b", #"<pre data-line="0"><code>a\#n\#nb</code></pre>"#, "3.2")
        await h.html("     x", #"<pre data-line="0"><code> x</code></pre>"#, "3.2")
        await h.html("    a\n\n\nb", #"<pre data-line="0"><code>a</code></pre><p data-line="3">b</p>"#, "3.2")
        await h.html("a\n    b", #"<p data-line="0">a\#nb</p>"#, "3.2")
    }

    // clear-clause: markdown-conversion#3.3
    @Test("markdown-conversion#3.3: code content is escaped")
    func codeEscaping() async throws {
        let h = try await B1Harness.shared()
        await h.html("```\n<b>&amp;</b>\n```", #"<pre data-line="0"><code>&lt;b&gt;&amp;amp;&lt;/b&gt;</code></pre>"#, "3.3")
        await h.html("    <b>&", #"<pre data-line="0"><code>&lt;b&gt;&amp;</code></pre>"#, "3.3")
    }

    // clear-clause: markdown-conversion#3.3
    @Test("markdown-conversion#3.3: property: code content equals its escaped text")
    func codeEscapingProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        var inputs: [String] = [], expected: [String] = []
        for _ in 0..<150 {
            let lines = (0..<rng.b1Int(1...4)).map { _ in
                (0..<rng.b1Int(1...8)).map { _ in rng.b1Pick(["<", ">", "&", "&amp;", "&lt;", "a", "b", " ", "\"", "'", "*", "_", "[", "]", "\\", "#"]) }.joined()
            }.map { $0.trimmingCharacters(in: .whitespaces).isEmpty ? "x" : $0 }
            let code = lines.joined(separator: "\n")
            inputs.append("```\n\(code)\n```")
            expected.append("<pre data-line=\"0\"><code>\(B1Oracle.escapeCode(code))</code></pre>")
        }
        let outputs = try await h.toHTMLs(inputs)
        for i in inputs.indices {
            #expect(outputs[i] == expected[i], "clause 3.3 (seed \(seed)): \(inputs[i].debugDescription) expected \(expected[i].debugDescription), got \(outputs[i].debugDescription)")
        }
    }

    // clear-clause: markdown-conversion#4.1
    @Test("markdown-conversion#4.1: block quotes")
    func blockQuotes() async throws {
        let h = try await B1Harness.shared()
        await h.html("> quote\n> more", #"<blockquote data-line="0"><p data-line="0">quote\#nmore</p></blockquote>"#, "4.1")
        await h.htmlContains("> - a\n> - b", [#"<blockquote data-line="0"><ul data-line="0" data-marker="-">"#, #"<li data-line="0">a</li><li data-line="1">b</li>"#], "4.1")
        await h.html(">> a", #"<blockquote data-line="0"><blockquote data-line="0"><p data-line="0">a</p></blockquote></blockquote>"#, "4.1")
        await h.html("> a\nlazy", #"<blockquote data-line="0"><p data-line="0">a\#nlazy</p></blockquote>"#, "4.1")
        await h.html(">a", #"<blockquote data-line="0"><p data-line="0">a</p></blockquote>"#, "4.1")
        await h.html("   > a", #"<blockquote data-line="0"><p data-line="0">a</p></blockquote>"#, "4.1")
        await h.html("> a\n\nb", #"<blockquote data-line="0"><p data-line="0">a</p></blockquote><p data-line="2">b</p>"#, "4.1")
    }
}
