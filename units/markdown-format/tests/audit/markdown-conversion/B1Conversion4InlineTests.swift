import Foundation
import Testing
import MarkdownFormatContract
import MarkdownFormat

// markdown-conversion, Requirements 8 to 10: inline formatting, links and images, source line annotations.

@MainActor
struct B1ConversionInlineTests {
    // clear-clause: markdown-conversion#8.1
    @Test("markdown-conversion#8.1: emphasis")
    func emphasis() async throws {
        let h = try await B1Harness.shared()
        await h.html("**b** *i* ~~s~~ `c`", #"<p data-line="0"><strong>b</strong> <em>i</em> <del>s</del> <code>c</code></p>"#, "8.1")
        await h.html("__b__ _i_ ***bi***", #"<p data-line="0"><strong>b</strong> <em>i</em> <strong><em>bi</em></strong></p>"#, "8.1")
        await h.html("*a **b** c*", #"<p data-line="0"><em>a <strong>b</strong> c</em></p>"#, "8.1")
        await h.html("snake_case_word", #"<p data-line="0">snake_case_word</p>"#, "8.1")
        await h.html("2 * 3 * 4", #"<p data-line="0">2 * 3 * 4</p>"#, "8.1")
        await h.html("~~ s ~~", #"<p data-line="0">~~ s ~~</p>"#, "8.1")
        await h.html("___bi___", #"<p data-line="0"><strong><em>bi</em></strong></p>"#, "8.1")
        await h.html("**a\nb**", #"<p data-line="0"><strong>a\#nb</strong></p>"#, "8.1")
        await h.html("(_x_)", #"<p data-line="0">(<em>x</em>)</p>"#, "8.1")
        await h.html("a**b**c", #"<p data-line="0">a<strong>b</strong>c</p>"#, "8.1")
        await h.html("** a**", #"<p data-line="0">** a**</p>"#, "8.1")
        await h.html("a_b_ c", #"<p data-line="0">a_b_ c</p>"#, "8.1")
    }

    // clear-clause: markdown-conversion#8.2
    @Test("markdown-conversion#8.2: code spans")
    func codeSpans() async throws {
        let h = try await B1Harness.shared()
        await h.html("`` a`b ``", #"<p data-line="0"><code>a`b</code></p>"#, "8.2")
        await h.html("` a `", #"<p data-line="0"><code>a</code></p>"#, "8.2")
        await h.html("`a\nb`", #"<p data-line="0"><code>a b</code></p>"#, "8.2")
        await h.html("`*a* <b>`", #"<p data-line="0"><code>*a* &lt;b&gt;</code></p>"#, "8.2")
        await h.html("`  `", #"<p data-line="0"><code>  </code></p>"#, "8.2")
        await h.html("`a  `", #"<p data-line="0"><code>a  </code></p>"#, "8.2")
        await h.html("``a`` `b`", #"<p data-line="0"><code>a</code> <code>b</code></p>"#, "8.2")
    }

    // clear-clause: markdown-conversion#8.3
    @Test("markdown-conversion#8.3: backslash escapes")
    func backslashEscapes() async throws {
        let h = try await B1Harness.shared()
        await h.html("\\*not\\*", #"<p data-line="0">*not*</p>"#, "8.3")
        await h.html("\\<b>", #"<p data-line="0">&lt;b&gt;</p>"#, "8.3")
        await h.html("\\a", #"<p data-line="0">\a</p>"#, "8.3")
    }

    // clear-clause: markdown-conversion#8.3
    @Test("markdown-conversion#8.3: every ASCII punctuation character is shown literally; letters and digits keep the backslash")
    func backslashEscapesExhaustive() async throws {
        let h = try await B1Harness.shared()
        let punctuation = Array("!#$%&'()*+,-./:;<=>?@[\\]^_`{|}~")
        let letters = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789")
        let inputs = (punctuation + letters).map { "x\\\($0)y" }
        let outputs = try await h.toHTMLs(inputs)
        for (i, c) in (punctuation + letters).enumerated() {
            let shown = punctuation.contains(c) ? B1Oracle.escapeCode(String(c)) : "\\" + String(c)
            let expected = "<p data-line=\"0\">x\(shown)y</p>"
            #expect(outputs[i] == expected, "clause 8.3: \(inputs[i].debugDescription) expected \(expected.debugDescription), got \(outputs[i].debugDescription)")
        }
    }

    // clear-clause: markdown-conversion#8.4
    @Test("markdown-conversion#8.4: <, > and & in text; entities are kept")
    func entities() async throws {
        let h = try await B1Harness.shared()
        await h.html("a & b < c", #"<p data-line="0">a &amp; b &lt; c</p>"#, "8.4")
        await h.html("&#169; &amp; &nbsp;", #"<p data-line="0">&#169; &amp; &nbsp;</p>"#, "8.4")
        await h.html("&copy;", #"<p data-line="0">&copy;</p>"#, "8.4")
        await h.html("a &b c", #"<p data-line="0">a &amp;b c</p>"#, "8.4")
        await h.html("x > y", #"<p data-line="0">x &gt; y</p>"#, "8.4")
    }

    // clear-clause: markdown-conversion#9.1
    @Test("markdown-conversion#9.1: inline links")
    func inlineLinks() async throws {
        let h = try await B1Harness.shared()
        await h.html("[x](http://e.com \"T\")", #"<p data-line="0"><a href="http://e.com" title="T">x</a></p>"#, "9.1")
        await h.html("[x](http://e.com 'T')", #"<p data-line="0"><a href="http://e.com" title="T">x</a></p>"#, "9.1")
        await h.html("[a](<my url>)", #"<p data-line="0"><a href="my url">a</a></p>"#, "9.1")
        await h.html("[a](u(1))", #"<p data-line="0"><a href="u(1)">a</a></p>"#, "9.1")
        await h.html("[x](a*b*c)", #"<p data-line="0"><a href="a*b*c">x</a></p>"#, "9.1")
        await h.html("[x](u \"a*b*\")", #"<p data-line="0"><a href="u" title="a*b*">x</a></p>"#, "9.1")
        await h.html("[x](a\"b)", #"<p data-line="0"><a href="a&quot;b">x</a></p>"#, "9.1")
        await h.html("[**b**](u)", #"<p data-line="0"><a href="u"><strong>b</strong></a></p>"#, "9.1")
    }

    // clear-clause: markdown-conversion#9.2
    @Test("markdown-conversion#9.2: images")
    func images() async throws {
        let h = try await B1Harness.shared()
        await h.html("![alt](img.png)", #"<p data-line="0"><img src="img.png" alt="alt"></p>"#, "9.2")
        await h.html("![a *b*](x.png)", #"<p data-line="0"><img src="x.png" alt="a *b*"></p>"#, "9.2")
        await h.html("![a](s \"t\")", #"<p data-line="0"><img src="s" alt="a" title="t"></p>"#, "9.2")
    }

    // clear-clause: markdown-conversion#9.3
    @Test("markdown-conversion#9.3: reference definitions")
    func references() async throws {
        let h = try await B1Harness.shared()
        await h.html("[r][id]\n\n[id]: http://e.com \"Title\"", #"<p data-line="0"><a href="http://e.com" title="Title">r</a></p>"#, "9.3")
        await h.html("[r][]\n\n[R]: http://x", #"<p data-line="0"><a href="http://x">r</a></p>"#, "9.3")
        await h.html("[ID]\n\n[id]: http://x", #"<p data-line="0"><a href="http://x">ID</a></p>"#, "9.3")
        await h.html("[undefined][nope]", #"<p data-line="0">[undefined][nope]</p>"#, "9.3")
        await h.html("```\n[id]: http://x\n```\n\n[id]", #"<pre data-line="0"><code>[id]: http://x</code></pre><p data-line="4">[id]</p>"#, "9.3")
        await h.html("[a]\n\n[a]: http://1\n[a]: http://2", #"<p data-line="0"><a href="http://1">a</a></p>"#, "9.3")
        await h.html("[a b]\n\n[A  \tB]: http://x", #"<p data-line="0"><a href="http://x">a b</a></p>"#, "9.3")
        await h.html("[a]\n\n[a]: <http://x> 't'", #"<p data-line="0"><a href="http://x" title="t">a</a></p>"#, "9.3")
        await h.html("[a]\n\n[a]: http://x (t)", #"<p data-line="0"><a href="http://x" title="t">a</a></p>"#, "9.3")
        await h.html("![i][id]\n\n[id]: x.png", #"<p data-line="0"><img src="x.png" alt="i"></p>"#, "9.3")
    }

    // clear-clause: markdown-conversion#9.4
    @Test("markdown-conversion#9.4: autolinks in angle brackets")
    func autolinks() async throws {
        let h = try await B1Harness.shared()
        await h.html("<https://e.com>", #"<p data-line="0"><a href="https://e.com">https://e.com</a></p>"#, "9.4")
        await h.html("<mailto:a@b.c>", #"<p data-line="0"><a href="mailto:a@b.c">mailto:a@b.c</a></p>"#, "9.4")
        await h.html("<HTTP://E.COM>", #"<p data-line="0"><a href="HTTP://E.COM">HTTP://E.COM</a></p>"#, "9.4")
        await h.html("<ftp://e.com>", #"<p data-line="0"><a href="ftp://e.com">ftp://e.com</a></p>"#, "9.4")
        await h.html("a <gopher://x> b", #"<p data-line="0">a &lt;gopher://x&gt; b</p>"#, "9.4")
        await h.html("a <file:///x> b", #"<p data-line="0">a &lt;file:///x&gt; b</p>"#, "9.4")
    }

    // clear-clause: markdown-conversion#9.5
    @Test("markdown-conversion#9.5: bare URLs")
    func bareURLs() async throws {
        let h = try await B1Harness.shared()
        await h.html("see https://e.com.", #"<p data-line="0">see <a href="https://e.com">https://e.com</a>.</p>"#, "9.5")
        await h.html("www.e.com", #"<p data-line="0"><a href="http://www.e.com">www.e.com</a></p>"#, "9.5")
        await h.htmlContains("x https://e.com?a=1&b=2", [#"x <a href="https://e.com?a=1&amp;b=2">https://e.com?a=1&amp;b=2</a>"#], "9.5")
        await h.html("(https://e.com)", #"<p data-line="0">(<a href="https://e.com">https://e.com</a>)</p>"#, "9.5")
        let mid = try await h.toHTML("xhttps://e.com")
        #expect(!mid.contains("<a "), "clause 9.5: a URL in the middle of a word was linked: \(mid.debugDescription)")
    }

    // clear-clause: markdown-conversion#9.5
    @Test("markdown-conversion#9.5: property: trailing punctuation is left out of the link")
    func bareURLTrailingPunctuation() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let trailing = Array(".,:;\"')]*_~")
        var inputs: [String] = [], cores: [String] = []
        for _ in 0..<120 {
            let start = rng.b1Pick(["https://e.com/path", "http://e.com/a/b", "https://e.com"])
            inputs.append("see " + start + String((0..<rng.b1Int(1...3)).map { _ in rng.b1Pick(trailing) }) + " end")
            cores.append(start)
        }
        let outputs = try await h.toHTMLs(inputs)
        for i in inputs.indices {
            #expect(outputs[i].contains("<a href=\"\(cores[i])\">\(cores[i])</a>"), "clause 9.5 (seed \(seed)): \(inputs[i].debugDescription) should link exactly \(cores[i]), got \(outputs[i].debugDescription)")
        }
    }

    // clear-clause: markdown-conversion#10.1
    @Test("markdown-conversion#10.1: data-line examples")
    func dataLineExamples() async throws {
        let h = try await B1Harness.shared()
        await h.html("line1\n\nline2", #"<p data-line="0">line1</p><p data-line="2">line2</p>"#, "10.1")
        await h.html("[id]: u\n\n# H", #"<h1 data-line="2">H</h1>"#, "10.1")
        await h.html("- a\n- b\n\n\n- c", #"<ul data-line="0" data-marker="-"><li data-line="0"><p data-line="0">a</p></li><li data-line="1"><p data-line="1">b</p></li><li data-line="4"><p data-line="4">c</p></li></ul>"#, "10.1")
        await h.html("> a\n>\n> b", #"<blockquote data-line="0"><p data-line="0">a</p><p data-line="2">b</p></blockquote>"#, "10.1")
        await h.html("***\n\n    c", #"<hr data-line="0"><pre data-line="2"><code>c</code></pre>"#, "10.1")
        await h.html("[a]: u\n[b]: v\nx", #"<p data-line="2">x</p>"#, "10.1")
    }

    // clear-clause: markdown-conversion#10.1, markdown-conversion#5.5
    @Test("markdown-conversion#10.1: a task item writes class=\"task\" before data-line; every other tag has data-line first")
    func taskItemAttributeOrder() async throws {
        let h = try await B1Harness.shared()
        await h.html("- a\n- [ ] b", #"<ul data-line="0" data-marker="-"><li data-line="0">a</li><li class="task" data-line="1"><input type="checkbox" contenteditable="false">b</li></ul>"#, "10.1")
        await h.html("1. [x] done", #"<ol data-line="0" data-marker="."><li class="task" data-line="0"><input type="checkbox" contenteditable="false" checked>done</li></ol>"#, "10.1")
        await h.html("- [ ] a\n\n\n- [X] b", #"<ul data-line="0" data-marker="-"><li class="task" data-line="0"><input type="checkbox" contenteditable="false"><p data-line="0">a</p></li><li class="task" data-line="3"><input type="checkbox" contenteditable="false" checked><p data-line="3">b</p></li></ul>"#, "10.1")
    }

    // clear-clause: markdown-conversion#10.1
    @Test("markdown-conversion#10.1: property: a task item is exactly <li class=\"task\" data-line=N>; no other tag carries class=\"task\" or any attribute before data-line", .timeLimit(.minutes(2)))
    func taskItemProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        var documents: [String] = []
        for _ in 0..<120 {
            var lines: [String] = []
            for _ in 0..<rng.b1Int(1...6) {
                let bullet = rng.b1Pick(["-", "*", "+", "1.", "2)"])
                let box = rng.b1Pick(["[ ] ", "[x] ", "[X] ", "", ""])
                let indent = rng.b1Chance(25) ? "  " : ""
                lines.append("\(indent)\(bullet) \(box)item \(rng.b1Int(0...99))")
                if rng.b1Chance(20) { lines.append("") }
            }
            if rng.b1Chance(30) { lines.insert("> quote", at: 0); lines.insert("", at: 1) }
            documents.append(lines.joined(separator: "\n"))
        }
        let json = try await h.string("""
        return JSON.stringify(list.map(m => {
          const html = harnessToHTML(m);
          const bad = [];
          const tags = html.match(/<[a-z][^>]*>/g) || [];
          for (const tag of tags) {
            const name = tag.slice(1).split(/[ >]/)[0];
            if (name === 'input' || name === 'br') continue;
            const isTask = / class="task"/.test(tag);
            if (name === 'li') {
              if (isTask && !/^<li class="task" data-line="\\d+">$/.test(tag)) bad.push(tag);
              if (!isTask && !/^<li data-line="\\d+">$/.test(tag)) bad.push(tag);
            } else if (isTask) bad.push(tag);
          }
          // a checkbox is the first child of a task item, and only of a task item
          const boxes = (html.match(/<input type="checkbox"/g) || []).length;
          const taskItems = (html.match(/<li class="task" data-line="\\d+"><input type="checkbox"/g) || []).length;
          if (boxes !== taskItems) bad.push('boxes ' + boxes + ' vs task items ' + taskItems);
          return bad;
        }))
        """, ["list": documents])
        let results = try JSONDecoder().decode([[String]].self, from: Data(json.utf8))
        for (i, document) in documents.enumerated() {
            #expect(results[i].isEmpty, "clause 10.1 (seed \(seed)): \(document.debugDescription) wrote item tags in the wrong form: \(results[i])")
        }
    }

    // clear-clause: markdown-conversion#10.1
    @Test("markdown-conversion#10.1: property: every top-level block carries the line it starts on, as its first attribute", .timeLimit(.minutes(2)))
    func dataLineProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var generator = B1DocGenerator(seed: seed)
        let documents = (0..<150).map { _ in generator.document() }
        let json = try await h.string("""
        return JSON.stringify(list.map(m => {
          const html = harnessToHTML(m);
          const doc = b1Parse(html);
          const tops = Array.from(doc.body.children).map(e => e.getAttribute('data-line'));
          // every block-level tag written outside raw blocks must have data-line as its first attribute
          const bad = [];
          const re = /<(h[1-6]|p|pre|hr|blockquote|ul|ol|li|table|tr)( [^>]*)?>/g;
          let withoutRaw = html.replace(/<div [^>]*class="md-raw"[\\s\\S]*?<\\/div>(?=<|$)/g, '');
          let match;
          while ((match = re.exec(withoutRaw)) !== null) {
            const attrs = match[2] || '';
            // 5.5's example writes a task item as <li class="task" data-line="N">, so that is accepted for task items
            const taskItem = match[1] === 'li' && attrs.startsWith(' class="task" data-line="');
            if (!attrs.startsWith(' data-line="') && !taskItem) bad.push(match[0]);
          }
          return { tops: tops, bad: bad };
        }))
        """, ["list": documents.map(\.text)])
        struct Result: Decodable { var tops: [String?]; var bad: [String] }
        let results = try JSONDecoder().decode([Result].self, from: Data(json.utf8))
        for (i, doc) in documents.enumerated() {
            #expect(results[i].tops == doc.topLevelLines.map { String($0) }, "clause 10.1 (seed \(seed)): top-level data-line values \(results[i].tops) expected \(doc.topLevelLines) for \(doc.text.debugDescription)")
            #expect(results[i].bad.isEmpty, "clause 10.1 (seed \(seed)): tags without data-line as first attribute: \(results[i].bad) for \(doc.text.debugDescription)")
        }
    }
}
