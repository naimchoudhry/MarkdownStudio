import Foundation
import Testing
import HTMLEditingContract
import HTMLEditing

// Requirement 2 (writing edits back): one test per Example and per Must not, through the contract's script.

@MainActor
@Suite("HTMLEditingAudit html-pages Requirement 2 examples")
struct B3SourceWritingExamples {

    // MARK: 2.1

    // clear-clause: html-pages#2.1
    @Test("html-pages#2.1: typing '!' after 'Second' writes the whole new source once, 120 ms later")
    func typingWritesOnceAfterDelay() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load(b3Doc)
        let start = ContinuousClock.now
        try await B3JS.type(page, at: 1, text: "!")
        let result = await page.nextSource(timeout: .milliseconds(1200), quiet: .milliseconds(400))
        let expected = b3Doc.replacingOccurrences(of: "<p>Second</p>", with: "<p>Second!</p>")
        #expect(result == expected, "clause 2.1: expected \(b3Show(expected)), got \(b3Show(result))")
        #expect(page.sourceMessages.count == 1, "clause 2.1: expected exactly 1 write, got \(page.sourceMessages.count)")
        if let first = page.sourceMessages.first {
            let delay = first.at - start
            #expect(delay >= .milliseconds(100), "clause 2.1: expected the write no sooner than ~120 ms after the change, got \(delay)")
            #expect(delay <= .milliseconds(700), "clause 2.1: expected the write about 120 ms after the change, got \(delay)")
        }
    }

    // clear-clause: html-pages#2.1
    @Test("html-pages#2.1: no write while edits keep coming less than 120 ms apart")
    func noWriteWhileEditsKeepComing() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load(b3Doc)
        var lastChange = ContinuousClock.now
        for _ in 0..<6 {
            try await B3JS.type(page, at: 1, text: "a")
            lastChange = .now
            try await Task.sleep(for: .milliseconds(60))
        }
        _ = await page.nextSource(timeout: .milliseconds(1200), quiet: .milliseconds(300))
        let writes = page.sourceMessages
        #expect(writes.count == 1, "clause 2.1: expected one write after a burst of 6 edits 60 ms apart, got \(writes.count)")
        if let first = writes.first {
            #expect(first.at - lastChange >= .milliseconds(90),
                    "clause 2.1: expected no write before 120 ms after the last change, got \(first.at - lastChange) after it")
        }
        let expected = b3Doc.replacingOccurrences(of: "<p>Second</p>", with: "<p>Secondaaaaaa</p>")
        #expect(page.sources.last == expected, "clause 2.1: expected \(b3Show(expected)), got \(b3Show(page.sources.last))")
    }

    // clear-clause: html-pages#2.1
    @Test("html-pages#2.1: writes nothing when the source would be unchanged")
    func noWriteWhenUnchanged() async throws {
        let writes = try await b3EditWritesNothing(b3Doc) { page in
            // Replace a text node with an identical one, then change and change back within the delay.
            try await B3JS.setText(page, node: 1, to: "Second")
            try await B3JS.setText(page, node: 1, to: "Other")
            try await B3JS.setText(page, node: 1, to: "Second")
        }
        #expect(writes.isEmpty, "clause 2.1: expected no write for an unchanged source, got \(writes.count): \(writes.first.map { $0.debugDescription } ?? "")")
    }

    // MARK: 2.2

    // clear-clause: html-pages#2.2
    @Test("html-pages#2.2: removing the second paragraph writes the same source without its line")
    func removeSecondParagraph() async throws {
        let result = try await b3Edit(b3Doc) { try await B3JS.remove($0, element: 1) }
        let expected = b3Doc.replacingOccurrences(of: "    <p>Second</p>\n", with: "")
        #expect(result == expected, "clause 2.2: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // MARK: 2.3

    // clear-clause: html-pages#2.3
    @Test("html-pages#2.3: a new paragraph goes on its own line, indented like the block before it")
    func addParagraphIndented() async throws {
        let source = "<div>\n    <p>one</p>\n</div>"
        let result = try await b3Edit(source) { try await B3JS.addAfter($0, element: 1, tag: "p", text: "two") }
        let expected = "<div>\n    <p>one</p>\n    <p>two</p>\n</div>"
        #expect(result == expected, "clause 2.3: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.3
    @Test("html-pages#2.3: removing 'b' keeps one blank line between the others")
    func removeKeepsLastLineBreak() async throws {
        let source = "<p>a</p>\n\n<p>b</p>\n\n<p>c</p>"
        let result = try await b3Edit(source) { try await B3JS.remove($0, element: 1) }
        let expected = "<p>a</p>\n\n<p>c</p>"
        #expect(result == expected, "clause 2.3: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.3
    @Test("html-pages#2.3: adding a rule after a paragraph writes it on its own line")
    func addRuleAfterParagraph() async throws {
        let result = try await b3Edit("<p>x</p>") { try await B3JS.addAfter($0, element: 0, tag: "hr", text: "") }
        let expected = "<p>x</p>\n<hr>"
        #expect(result == expected, "clause 2.3: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.3
    @Test("html-pages#2.3: unchanged children are not re-indented or reformatted")
    func unchangedChildrenKeepFormatting() async throws {
        let source = "<div>\n\t<p  class = 'a'>one</p>\n\t<!-- keep  me -->\n\t<ul>\n\t\t<li>x</li>\n\t</ul>\n</div>"
        let result = try await b3Edit(source) { try await B3JS.addAfter($0, element: 2, tag: "p", text: "new") }
        #expect(result?.contains("\t<p  class = 'a'>one</p>\n\t<!-- keep  me -->\n\t<ul>\n\t\t<li>x</li>\n\t</ul>") == true,
                "clause 2.3: expected the unchanged children byte for byte in \(b3Show(result))")
        #expect(result?.contains("<p>new</p>") == true, "clause 2.3: expected the new paragraph in \(b3Show(result))")
    }

    // MARK: 2.4

    // clear-clause: html-pages#2.4
    @Test("html-pages#2.4: typing '!' after 'world' writes the entity as a character, elsewhere unchanged")
    func typeAfterWorld() async throws {
        let result = try await b3Edit(b3Doc) { try await B3JS.type($0, at: 0, text: "!") }
        let expected = b3Doc.replacingOccurrences(of: "<p class='x'>Hello &copy; world</p>", with: "<p class='x'>Hello © world!</p>")
        #expect(result == expected, "clause 2.4: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.4
    @Test("html-pages#2.4: typing 'er' after 'bold' leaves the other text and its entity as written")
    func typeInsideBold() async throws {
        let result = try await b3Edit("<p>keep <b>bold</b> &amp; this</p>") { try await B3JS.type($0, at: 1, text: "er") }
        let expected = "<p>keep <b>bolder</b> &amp; this</p>"
        #expect(result == expected, "clause 2.4: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.4
    @Test("html-pages#2.4: edited text escapes &, < and > and writes non-breaking spaces as &nbsp;")
    func editedTextIsEscaped() async throws {
        let result = try await b3Edit("<p>x</p>") { try await B3JS.setText($0, node: 0, to: "a < b & c > d\u{a0}e") }
        let expected = "<p>a &lt; b &amp; c &gt; d&nbsp;e</p>"
        #expect(result == expected, "clause 2.4: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // MARK: 2.5

    // clear-clause: html-pages#2.5
    @Test("html-pages#2.5: giving the first paragraph id=y rewrites only its start tag")
    func addIdAttribute() async throws {
        let result = try await b3Edit(b3Doc) { try await B3JS.setAttribute($0, element: 0, name: "id", value: "y") }
        let expected = b3Doc.replacingOccurrences(of: "<p class='x'>Hello &copy; world</p>", with: "<p class=\"x\" id=\"y\">Hello &copy; world</p>")
        #expect(result == expected, "clause 2.5: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.5
    @Test("html-pages#2.5: an empty attribute value is written as the bare name")
    func emptyAttributeIsBare() async throws {
        let result = try await b3Edit("<p>x</p>") { try await B3JS.setAttribute($0, element: 0, name: "data-x", value: "") }
        let expected = "<p data-x>x</p>"
        #expect(result == expected, "clause 2.5: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.5
    @Test("html-pages#2.5: attribute values escape &, \" and non-breaking spaces")
    func attributeValuesEscaped() async throws {
        let result = try await b3Edit("<p>x</p>") { try await B3JS.setAttribute($0, element: 0, name: "title", value: "a&b \"q\" c\u{a0}d <e>") }
        let expected = "<p title=\"a&amp;b &quot;q&quot; c&nbsp;d <e>\">x</p>"
        #expect(result == expected, "clause 2.5: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.5
    @Test("html-pages#2.5: a new element is written as <name attr=\"value\"> with an end tag; a void element has none")
    func newElementsStartTags() async throws {
        let result = try await b3Edit("<p>x</p>") { page in
            _ = try await page.run(B3JS.prelude + """
            const d = document.createElement('div'); d.setAttribute('title', 't u'); d.setAttribute('data-e', ''); d.textContent = 'y';
            const h = document.createElement('hr'); h.setAttribute('class', 'r');
            B3elements()[0].after(d); d.after(h); B3changed();
            """)
        }
        let expected = "<p>x</p>\n<div title=\"t u\" data-e>y</div>\n<hr class=\"r\">"
        #expect(result == expected, "clause 2.5: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // MARK: 2.6

    // clear-clause: html-pages#2.6
    @Test("html-pages#2.6: omitted paragraph end tags stay omitted")
    func omittedParagraphEndTags() async throws {
        let result = try await b3Edit("<p>One<p>Two") { try await B3JS.type($0, at: 1, text: "!") }
        let expected = "<p>One<p>Two!"
        #expect(result == expected, "clause 2.6: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.6
    @Test("html-pages#2.6: no tbody is added to a table that has none")
    func noTbodyAdded() async throws {
        let result = try await b3Edit("<table><tr><td>a</td></tr></table>") { try await B3JS.type($0, at: 0, text: "!") }
        let expected = "<table><tr><td>a!</td></tr></table>"
        #expect(result == expected, "clause 2.6: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.6
    @Test("html-pages#2.6: omitted list item end tags stay omitted when 'two' is retyped as 'TWO'")
    func omittedListItemEndTags() async throws {
        let source = "<ul>\n  <li>one\n  <li>two\n</ul>"
        let result = try await b3Edit(source) { page in
            _ = try await page.run(B3JS.prelude + """
            const n = B3textNodes()[1]; B3select(n, 0, 3); document.execCommand('insertText', false, 'TWO');
            """)
        }
        let expected = "<ul>\n  <li>one\n  <li>TWO\n</ul>"
        #expect(result == expected, "clause 2.6: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#2.6
    @Test("html-pages#2.6: html, head and body are not added to a fragment")
    func noHTMLHeadBodyAdded() async throws {
        let result = try await b3Edit("<p>a</p>\n<p>b</p>") { try await B3JS.setText($0, node: 1, to: "bb") }
        let expected = "<p>a</p>\n<p>bb</p>"
        #expect(result == expected, "clause 2.6: expected \(b3Show(expected)), got \(b3Show(result))")
        for tag in ["<html", "<head", "<body", "<tbody", "<colgroup"] {
            #expect(result?.contains(tag) == false, "clause 2.6: expected no \(tag) in \(b3Show(result))")
        }
    }

    // MARK: 2.7

    // clear-clause: html-pages#2.7
    @Test("html-pages#2.7: the whole document is written again when no element matches, keeping the edit's text")
    func wholeDocumentFallback() async throws {
        let source = "<!doctype html>\n<p>a</p>\n<frameset></frameset>"
        let result = try await b3Edit(source) { page in
            _ = try await page.run("document.body.appendChild(document.createTextNode('x')); document.body.dispatchEvent(new Event('input', {bubbles: true}));")
        }
        let expected = "<!DOCTYPE html>\n<p>a</p>\nx"
        #expect(result == expected, "clause 2.7: expected \(b3Show(expected)), got \(b3Show(result))")
        #expect(result?.contains("x") == true, "clause 2.7: expected the text of the edit to be kept, got \(b3Show(result))")
    }

    // MARK: 2.8

    // clear-clause: html-pages#2.8
    @Test("html-pages#2.8: any edit keeps both scripts of the example byte for byte")
    func scriptsKeptByAnyEdit() async throws {
        let edits: [(String, (B3Page) async throws -> Void)] = [
            ("type", { try await B3JS.type($0, at: 0, text: "!") }),
            ("attribute", { try await B3JS.setAttribute($0, element: 1, name: "id", value: "z") }),
            ("remove", { try await B3JS.remove($0, element: 1) }),
            ("remove first", { try await B3JS.remove($0, element: 0) }),
            ("add after", { try await B3JS.addAfter($0, element: 1, tag: "p", text: "new") }),
            ("text", { try await B3JS.setText($0, node: 1, to: "Other") }),
        ]
        for (name, edit) in edits {
            let result = try await b3Edit(b3Doc, edit)
            #expect(result != nil, "clause 2.8: expected a write for edit '\(name)'")
            #expect(result?.contains(b3ScriptHead) == true, "clause 2.8: edit '\(name)' lost \(b3ScriptHead) in \(b3Show(result))")
            #expect(result?.contains(b3ScriptBody) == true, "clause 2.8: edit '\(name)' lost \(b3ScriptBody) in \(b3Show(result))")
            if let result, let a = result.range(of: b3ScriptHead), let b = result.range(of: b3ScriptBody) {
                #expect(a.lowerBound < b.lowerBound, "clause 2.8: edit '\(name)' moved a script")
            }
        }
    }

    // clear-clause: html-pages#2.8
    @Test("html-pages#2.8: a script right beside the edited paragraph is untouched")
    func scriptBesideEdit() async throws {
        let source = "<p>a</p><script>if (a < b && c > d) { document.write('<p>q</p>'); }</script><p>b</p>"
        let result = try await b3Edit(source) { try await B3JS.type($0, at: 0, text: "!") }
        let expected = "<p>a!</p><script>if (a < b && c > d) { document.write('<p>q</p>'); }</script><p>b</p>"
        #expect(result == expected, "clause 2.8: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // MARK: 2.9

    // clear-clause: html-pages#2.9
    @Test("html-pages#2.9: loading images and stylesheets again writes nothing")
    func reloadImagesWritesNothing() async throws {
        let source = """
        <!doctype html>
        <html><head><link rel="stylesheet" href="missing-b3.css"></head>
        <body><p>x</p><img alt="i" src="data:image/gif;base64,R0lGODlhAQABAAAAACw="></body></html>
        """
        let writes = try await b3EditWritesNothing(source, quiet: .milliseconds(600)) { page in
            _ = try await page.run("window.reloadImages();")
            try await Task.sleep(for: .milliseconds(100))
            _ = try await page.run("window.reloadImages();")
        }
        #expect(writes.isEmpty, "clause 2.9: expected no write after reloadImages, got \(writes.count): \(writes.first.map { $0.debugDescription } ?? "")")
    }
}
