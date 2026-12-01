import Foundation
import Testing
import WebKit
import MarkdownFormatContract
import MarkdownFormat

// markdown-conversion, Requirement 1: conversion as a whole.

@MainActor
struct B1ConversionWholeTests {
    // clear-clause: markdown-conversion#1.1
    @Test("markdown-conversion#1.1: toHTML and fromDOM examples")
    func toHTMLAndFromDOMExamples() async throws {
        let h = try await B1Harness.shared()
        await h.html("# Title", #"<h1 data-line="0">Title</h1>"#, "1.1")
        await h.md("<h1>Title</h1>", "# Title\n", "1.1")
    }

    // clear-clause: markdown-conversion#1.1
    @Test("markdown-conversion#1.1: the script defines one global, Markdown, with toHTML, fromDOM and isInlineCode")
    func oneGlobal() async throws {
        let webView = WKWebView(frame: CGRect(x: 0, y: 0, width: 100, height: 100))
        let loader = B1LoadDelegate()
        try await loader.load(html: "<html><body></body></html>", in: webView)
        let before = try await webView.callAsyncJavaScript("return Object.getOwnPropertyNames(window)", contentWorld: .page) as? [String] ?? []
        // Evaluated at top level, as a page's own <script> would.
        _ = try await webView.evaluateJavaScript(MarkdownFormatUnit.converterScriptSource)
        let after = try await webView.callAsyncJavaScript("return Object.getOwnPropertyNames(window)", contentWorld: .page) as? [String] ?? []
        let added = Set(after).subtracting(before).subtracting(["Markdown"])
        #expect(added.isEmpty, "clause 1.1: expected no globals besides Markdown, got \(added.sorted())")
        let kind = try await webView.callAsyncJavaScript("return typeof Markdown", contentWorld: .page) as? String
        #expect(kind == "object", "clause 1.1: expected typeof Markdown to be object, got \(String(describing: kind))")
        let keys = try await webView.callAsyncJavaScript("return ['toHTML','fromDOM','isInlineCode'].map(k => typeof Markdown[k])", contentWorld: .page) as? [String]
        #expect(keys == ["function", "function", "function"], "clause 1.1: expected three functions on Markdown, got \(String(describing: keys))")
    }

    // clear-clause: markdown-conversion#1.2
    @Test("markdown-conversion#1.2: CRLF and CR read as LF")
    func lineEndings() async throws {
        let h = try await B1Harness.shared()
        await h.html("x\r\ny", #"<p data-line="0">x\#ny</p>"#, "1.2")
        await h.html("x\ry", #"<p data-line="0">x\#ny</p>"#, "1.2")
        await h.html("a\r\n\r\nb\rc", #"<p data-line="0">a</p><p data-line="2">b\#nc</p>"#, "1.2")
    }

    // clear-clause: markdown-conversion#1.2
    @Test("markdown-conversion#1.2: property: output equals the output for LF text and has no CR", .timeLimit(.minutes(2)))
    func lineEndingsProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let atoms = ["a", "b", " ", "\r", "\n", "\r\n", "\t", "*", "#", "-", "`", ">", "1.", "|", "x y"]
        let inputs = (0..<150).map { _ in (0..<rng.b1Int(1...30)).map { _ in rng.b1Pick(atoms) }.joined() }
        let outputs = try await h.toHTMLs(inputs)
        let normalized = try await h.toHTMLs(inputs.map(B1Oracle.normalizeLineEndings))
        for (i, input) in inputs.enumerated() {
            #expect(!outputs[i].contains("\r"), "clause 1.2 (seed \(seed)): CR left in output for \(input.debugDescription)")
            #expect(outputs[i] == normalized[i], "clause 1.2 (seed \(seed)): \(input.debugDescription) gave \(outputs[i].debugDescription), its LF form gave \(normalized[i].debugDescription)")
        }
    }

    // clear-clause: markdown-conversion#1.3
    @Test("markdown-conversion#1.3: leading tabs count as four spaces; later tabs are kept")
    func tabs() async throws {
        let h = try await B1Harness.shared()
        await h.html("\tindented tab", #"<pre data-line="0"><code>indented tab</code></pre>"#, "1.3")
        await h.html("a\tb", #"<p data-line="0">a\#tb</p>"#, "1.3")
        await h.html("\t\tx", #"<pre data-line="0"><code>    x</code></pre>"#, "1.3")
        await h.html(" \tx", #"<pre data-line="0"><code> x</code></pre>"#, "1.3")
        await h.html("```\na\tb\n```", #"<pre data-line="0"><code>a\#tb</code></pre>"#, "1.3")
        await h.html("\tcode\twith tab", #"<pre data-line="0"><code>code\#twith tab</code></pre>"#, "1.3")
    }

    // clear-clause: markdown-conversion#1.4
    @Test("markdown-conversion#1.4: empty or blank text gives the empty string")
    func emptyDocument() async throws {
        let h = try await B1Harness.shared()
        await h.html("", "", "1.4")
        await h.html("\n\n  \n", "", "1.4")
    }

    // clear-clause: markdown-conversion#1.4
    @Test("markdown-conversion#1.4: property: any text of blank lines gives the empty string")
    func emptyDocumentProperty() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let atoms = [" ", "  ", "\t", "\n", "\r\n", "\r"]
        let inputs = (0..<120).map { _ in (0..<rng.b1Int(0...12)).map { _ in rng.b1Pick(atoms) }.joined() }
        let outputs = try await h.toHTMLs(inputs)
        for (i, input) in inputs.enumerated() {
            #expect(outputs[i] == "", "clause 1.4 (seed \(seed)): expected \"\" for \(input.debugDescription), got \(outputs[i].debugDescription)")
        }
    }

    // clear-clause: markdown-conversion#1.5
    @Test("markdown-conversion#1.5: unterminated constructs")
    func unterminated() async throws {
        let h = try await B1Harness.shared()
        await h.html("```\nunterminated", #"<pre data-line="0"><code>unterminated</code></pre>"#, "1.5")
        await h.html("**bold*", #"<p data-line="0"><em>*bold</em></p>"#, "1.5")
    }

    // clear-clause: markdown-conversion#1.5
    @Test("markdown-conversion#1.5: text after an unterminated construct is not dropped", .timeLimit(.minutes(2)))
    func unterminatedKeepsFollowingText() async throws {
        let h = try await B1Harness.shared()
        let openers = ["**", "*", "`", "``", "[", "![", "[a](", "<!--", "<div>", "~~", "<", "```", "> ", "- ", "1. ", "|", "[a]: ", "<https://", "_", "&", "\\"]
        let inputs = openers.flatMap { opener in
            // after "```" the rest of the line is the info string (3.1), so only later lines count as following text
            ["\(opener)x\n\nTAILWORD", "\(opener)x\nTAILWORD"] + (opener == "```" ? [] : ["\(opener)x TAILWORD"])
        }
        let outputs = try await h.toHTMLs(inputs)
        for (i, input) in inputs.enumerated() {
            #expect(outputs[i].contains("TAILWORD"), "clause 1.5: text after the unterminated construct was dropped: \(input.debugDescription) gave \(outputs[i].debugDescription)")
        }
    }

    // clear-clause: markdown-conversion#1.5
    @Test("markdown-conversion#1.5: fuzz: toHTML never throws on random text", .timeLimit(.minutes(2)))
    func toHTMLFuzz() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let atoms = ["a", "b", " ", "  ", "\n", "\n\n", "\r", "\t", "*", "**", "_", "__", "~~", "`", "``", "```", "~~~", "#", "##", "###### ", ">", "- ", "+ ", "1. ", "2) ", "[", "]", "(", ")", "![", "](", "[ ]", "[x] ", "|", "|-|", "---", "***", "===", "<", ">", "<div>", "</div>", "<!--", "-->", "<br>", "<script>", "&", "&amp;", "&#169;", "\\", "http://e.com", "www.x", "é", "😀", "\u{0}", "\u{2028}", "[a]: u", "[a]"]
        let inputs = (0..<400).map { _ in (0..<rng.b1Int(0...40)).map { _ in rng.b1Pick(atoms) }.joined() }
        do {
            let outputs = try await h.toHTMLs(inputs)
            #expect(outputs.count == inputs.count, "clause 1.5 (seed \(seed)): expected \(inputs.count) results, got \(outputs.count)")
        } catch {
            // find the input that throws
            for input in inputs {
                do { _ = try await h.toHTML(input) } catch {
                    Issue.record("clause 1.5 (seed \(seed)): toHTML threw for \(input.debugDescription): \(error)")
                    break
                }
            }
        }
    }

    // clear-clause: markdown-conversion#1.5
    @Test("markdown-conversion#1.5: fuzz: fromDOM never throws on random tag soup and ends with at most one line break", .timeLimit(.minutes(2)))
    func fromDOMFuzz() async throws {
        let h = try await B1Harness.shared()
        let seed = b1Seed()
        var rng = B1SplitMix64(seed: seed)
        let atoms = ["a", "b c", " ", "\n", "<p>", "</p>", "<b>", "</b>", "<i>", "<em>", "</em>", "<code>", "</code>", "<pre>", "</pre>", "<ul>", "<ol start=\"3\">", "</ul>", "<li>", "</li>", "<br>", "<hr>", "<h1>", "</h1>", "<h3>", "<blockquote>", "</blockquote>", "<table>", "<tr>", "<td>", "<th>", "</td>", "</tr>", "</table>", "<a href=\"u v\">", "<a>", "</a>", "<img src=\"x y\" alt=\"*\">", "<span style=\"font-weight: bold\">", "</span>", "<div>", "</div>", "<script>x</script>", "<style>y</style>", "<input type=\"checkbox\">", "&amp;", "&lt;", "*", "_", "`", "[", "]", "\\", "|", "~~", "&nbsp;", "😀"]
        let inputs = (0..<300).map { _ in (0..<rng.b1Int(0...30)).map { _ in rng.b1Pick(atoms) }.joined() }
        let outputs = try await h.fromHTMLs(inputs)
        for (i, input) in inputs.enumerated() {
            let out = outputs[i]
            let ok = out == "" || (out.hasSuffix("\n") && !out.hasSuffix("\n\n"))
            #expect(ok, "clause 1.5/11.1 (seed \(seed)): fromHTML(\(input.debugDescription)) gave \(out.debugDescription)")
        }
    }
}
