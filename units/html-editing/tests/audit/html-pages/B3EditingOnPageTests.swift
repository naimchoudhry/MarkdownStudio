import Foundation
import Testing
import HTMLEditingContract
import HTMLEditing

// Requirements 4 and 5: editing and formatting on the editable page, through the script's `editorCommand`, and the
// state it posts.

@MainActor
@Suite("HTMLEditingAudit html-pages editing on the page")
struct B3EditingOnPageTests {

    /// Runs `command` with the selection `from..<to` in text node `node` of `source` and returns the source written.
    private func format(_ source: String, node: Int = 0, from: Int, to: Int, _ command: String, _ value: String = "") async throws -> String? {
        try await b3Edit(source) { page in
            try await B3JS.select(page, node: node, from: from, to: to)
            try await B3JS.command(page, command, value)
        }
    }

    private func matches(_ text: String?, _ pattern: String) -> Bool {
        guard let text else { return false }
        return text.range(of: pattern, options: .regularExpression) != nil
    }

    private func noMarkdown(_ result: String?, _ clause: String) {
        for marker in ["**", "~~", "](", "\n# ", "\n- ", "\n> "] {
            #expect(result?.contains(marker) != true, "clause 5.2: expected no Markdown \(marker.debugDescription) in \(b3Show(result))")
        }
    }

    // MARK: 5.2

    // clear-clause: html-pages#5.2
    @Test("html-pages#5.2: selecting 'word' and Bold writes <b>")
    func bold() async throws {
        let result = try await format("<p>a word b</p>", from: 2, to: 6, "bold")
        let expected = "<p>a <b>word</b> b</p>"
        #expect(result == expected, "clause 5.2: expected \(b3Show(expected)), got \(b3Show(result))")
        noMarkdown(result, "5.2")
    }

    // clear-clause: html-pages#5.2
    @Test("html-pages#5.2: Italic and Strikethrough wrap the selection in HTML elements")
    func italicAndStrikethrough() async throws {
        let italic = try await format("<p>a word b</p>", from: 2, to: 6, "italic")
        #expect(matches(italic, "^<p>a <(i|em)>word</(i|em)> b</p>$"), "clause 5.2: expected <i>word</i> in \(b3Show(italic))")
        let strike = try await format("<p>a word b</p>", from: 2, to: 6, "strikethrough")
        #expect(matches(strike, "^<p>a <(s|strike|del)>word</(s|strike|del)> b</p>$"), "clause 5.2: expected struck-through word in \(b3Show(strike))")
        noMarkdown(italic, "5.2")
        noMarkdown(strike, "5.2")
    }

    // clear-clause: html-pages#5.2
    @Test("html-pages#5.2: Title 2 turns the paragraph into <h2> and Body turns it back")
    func titleAndBack() async throws {
        let title = try await format("<p>Title</p>", from: 2, to: 2, "block", "h2")
        #expect(title == "<h2>Title</h2>", "clause 5.2: expected \"<h2>Title</h2>\", got \(b3Show(title))")
        let back = try await format("<h2>Title</h2>", from: 2, to: 2, "block", "p")
        #expect(back == "<p>Title</p>", "clause 5.2: expected \"<p>Title</p>\", got \(b3Show(back))")
    }

    // clear-clause: html-pages#5.2
    @Test("html-pages#5.2: Inline Code with no selection writes a <code> element with the placeholder")
    func inlineCodeWithPlaceholder() async throws {
        let result = try await format("<p>a word b</p>", from: 4, to: 4, "code")
        let expected = "<p>a wo<code>code</code>rd b</p>"
        #expect(result == expected, "clause 5.2: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#5.2
    @Test("html-pages#5.2: Clear Formatting removes inline formatting and a link wraps the selection")
    func clearAndLink() async throws {
        let cleared = try await format("<p>a <b>word</b> b</p>", node: 1, from: 0, to: 4, "clear")
        #expect(cleared == "<p>a word b</p>", "clause 5.2: expected \"<p>a word b</p>\", got \(b3Show(cleared))")
        let linked = try await format("<p>a word b</p>", from: 2, to: 6, "link", "https://example.com")
        #expect(linked == "<p>a <a href=\"https://example.com\">word</a> b</p>", "clause 5.2: expected a link around word, got \(b3Show(linked))")
        let unlinked = try await format("<p>a <a href=\"https://example.com\">word</a> b</p>", node: 1, from: 0, to: 4, "link", "")
        #expect(unlinked == "<p>a word b</p>", "clause 5.2: expected the link removed, got \(b3Show(unlinked))")
    }

    // MARK: 5.3

    // clear-clause: html-pages#5.3
    @Test("html-pages#5.3: Block Quote quotes the block")
    func quote() async throws {
        let result = try await format("<p>x</p>", from: 0, to: 0, "quote")
        #expect(result == "<blockquote>x</blockquote>", "clause 5.3: expected \"<blockquote>x</blockquote>\", got \(b3Show(result))")
    }

    // clear-clause: html-pages#5.3
    @Test("html-pages#5.3: Block Quote inside a blockquote unquotes the block")
    func unquote() async throws {
        let result = try await format("<blockquote>x</blockquote>", from: 0, to: 0, "quote")
        #expect(result != nil && result?.contains("blockquote") == false && result?.contains("x") == true,
                "clause 5.3: expected x without a blockquote, got \(b3Show(result))")
    }

    // clear-clause: html-pages#5.3
    @Test("html-pages#5.3: Block Quote in a list quotes the item, not the whole list")
    func quoteNotWholeList() async throws {
        let result = try await format("<ul><li>x</li><li>y</li></ul>", from: 0, to: 0, "quote")
        #expect(result != nil, "clause 5.3: expected a write")
        #expect(result?.contains("<blockquote><ul") != true, "clause 5.3: expected the whole list not wrapped in a quote, got \(b3Show(result))")
        #expect(matches(result, "<ul>.*<li>.*y</li></ul>"), "clause 5.3: expected the other item still in the list, got \(b3Show(result))")
    }

    // MARK: 5.4

    // clear-clause: html-pages#5.4
    @Test("html-pages#5.4: Numbered List writes <ol><li>")
    func numberedList() async throws {
        let result = try await format("<p>x</p>", from: 0, to: 0, "list", "ordered")
        #expect(result == "<ol><li>x</li></ol>", "clause 5.4: expected \"<ol><li>x</li></ol>\", got \(b3Show(result))")
    }

    // clear-clause: html-pages#5.4
    @Test("html-pages#5.4: any bullet style makes a plain <ul> without data-marker")
    func bulletStylesArePlain() async throws {
        for marker in ["-", "*", "+"] {
            let result = try await format("<p>x</p>", from: 0, to: 0, "list", marker)
            #expect(result == "<ul><li>x</li></ul>", "clause 5.4: bullet \(marker): expected \"<ul><li>x</li></ul>\", got \(b3Show(result))")
            #expect(result?.contains("data-marker") != true, "clause 5.4: expected no data-marker, got \(b3Show(result))")
        }
    }

    // clear-clause: html-pages#5.4
    @Test("html-pages#5.4: Checklist changes nothing and writes no check boxes")
    func checklistDoesNothing() async throws {
        let writes = try await b3EditWritesNothing("<p>x</p>") { page in
            try await B3JS.select(page, node: 0, from: 0, to: 0)
            try await B3JS.command(page, "list", "task")
        }
        #expect(writes.isEmpty, "clause 5.4: expected no write for Checklist, got \(writes.first.map { $0.debugDescription } ?? "")")
        let html = try await b3Edit("<p>x</p>") { page in
            try await B3JS.select(page, node: 0, from: 0, to: 0)
            try await B3JS.command(page, "list", "task")
            try await B3JS.command(page, "bold")
        }
        #expect(html?.contains("checkbox") != true && html?.contains("data-marker") != true, "clause 5.4: expected no check boxes, got \(b3Show(html))")
    }

    // clear-clause: html-pages#5.4
    @Test("html-pages#5.4: Remove List removes the list and a list is never left inside a paragraph")
    func removeListAndNoListInParagraph() async throws {
        let removed = try await format("<ul><li>x</li></ul>", from: 0, to: 0, "list", "none")
        #expect(removed != nil && removed?.contains("<ul") == false && removed?.contains("<li") == false && removed?.contains("x") == true,
                "clause 5.4: expected the list removed, got \(b3Show(removed))")
        let made = try await format("<p>x</p><p>y</p>", node: 1, from: 0, to: 0, "list", "ordered")
        #expect(!matches(made, "<p[^>]*>\\s*<(ul|ol)"), "clause 5.4: expected no list inside a paragraph, got \(b3Show(made))")
        #expect(made?.contains("<p>x</p>") == true, "clause 5.4: expected the other paragraph untouched, got \(b3Show(made))")
    }

    // MARK: 5.5, 5.6

    // clear-clause: html-pages#5.5
    @Test("html-pages#5.5: Horizontal Rule goes at the insertion point, splitting the paragraph")
    func horizontalRuleAtInsertionPoint() async throws {
        let result = try await format("<p>ab</p>", from: 1, to: 1, "rule")
        let expected = "<p>a</p>\n<hr>\n<p>b</p>"
        #expect(result == expected, "clause 5.5: expected \(b3Show(expected)), got \(b3Show(result))")
    }

    // clear-clause: html-pages#5.6
    @Test("html-pages#5.6: an outline command changes nothing on the page or in the source")
    func outlineIgnored() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        let source = "<h1>One</h1><p>a</p><h2>Two</h2><p>b</p>"
        try await page.load(source)
        let before = try await page.string("return document.body.innerHTML;")
        for level in ["0", "1", "2", "collapse"] {
            _ = try await page.run("window.editorCommand('outline', level);", ["level": level])
        }
        let after = try await page.string("return document.body.innerHTML;")
        #expect(after == before, "clause 5.6: expected the page unchanged, got \(after.debugDescription) from \(before.debugDescription)")
        let hidden = try await page.int("return Array.from(document.body.querySelectorAll('*')).filter(e => getComputedStyle(e).display === 'none').length;")
        #expect(hidden == 0, "clause 5.6: expected nothing hidden, got \(hidden) hidden elements")
        let writes = await page.writes(during: .milliseconds(400))
        #expect(writes.isEmpty, "clause 5.6: expected no write, got \(writes.count)")
    }

    // MARK: 5.7

    private func state(_ source: String, caretIn node: Int = 0, offset: Int = 0, editable: Bool = true,
                       keyWindow: Bool = false) async throws -> HTMLEditorState? {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load(source, editable: editable)
        if keyWindow { page.window.makeKeyAndOrderFront(nil) }
        page.clearMessages()
        _ = try await page.run(B3JS.prelude + "B3caret(B3textNodes()[node], offset);", ["node": node, "offset": offset])
        guard let body = await page.messageSince(named: HTMLEditorMessage.state.rawValue, timeout: .milliseconds(700)) as? String else { return nil }
        return try? JSONDecoder().decode(HTMLEditorState.self, from: Data(body.utf8))
    }

    // clear-clause: html-pages#5.7
    @Test("html-pages#5.7: the insertion point in an <ol> item gives list ordered, marker '.', task false, outline 0")
    func orderedListState() async throws {
        let s = try await state("<ol><li>x</li></ol>")
        #expect(s?.list == "ordered", "clause 5.7: expected list \"ordered\", got \(String(describing: s))")
        #expect(s?.marker == ".", "clause 5.7: expected marker \".\", got \(String(describing: s))")
        #expect(s?.task == false && s?.outline == 0, "clause 5.7: expected task false and outline 0, got \(String(describing: s))")
    }

    // clear-clause: html-pages#5.7
    @Test("html-pages#5.7: a bulleted list has marker '-', and task and outline stay false and 0")
    func bulletedListState() async throws {
        let s = try await state("<ul><li><input type=\"checkbox\" checked>x</li></ul>", caretIn: 0, offset: 0)
        #expect(s?.marker == "-", "clause 5.7: expected marker \"-\", got \(String(describing: s))")
        #expect(s?.list != "" && s?.list != "ordered", "clause 5.7: expected a bulleted list, got \(String(describing: s))")
        #expect(s?.task == false, "clause 5.7: expected task false even with a check box, got \(String(describing: s))")
        #expect(s?.outline == 0, "clause 5.7: expected outline 0, got \(String(describing: s))")
    }

    // clear-clause: html-pages#5.7
    @Test("html-pages#5.7: code is true inside <code> and false inside <pre><code>")
    func codeState() async throws {
        let inCode = try await state("<p>a <code>c</code></p>", caretIn: 1, offset: 1)
        #expect(inCode?.code == true, "clause 5.7: expected code true inside <code>, got \(String(describing: inCode))")
        let inPre = try await state("<pre><code>c</code></pre>", caretIn: 0, offset: 1)
        #expect(inPre?.code == false, "clause 5.7: expected code false inside <pre>, got \(String(describing: inPre))")
        let inBold = try await state("<p><b>c</b></p>", caretIn: 0, offset: 1)
        #expect(inBold?.bold == true && inBold?.code == false, "clause 5.7: expected bold true, code false, got \(String(describing: inBold))")
    }

    // clear-clause: html-pages#5.7
    @Test("html-pages#5.7: focused is false while the page is not editable")
    func notFocusedWhileNotEditable() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load("<p>x</p><script>1</script>", editable: false)
        page.window.makeKeyAndOrderFront(nil)
        _ = try await page.run("const n = document.querySelector('p').firstChild; const r = document.createRange(); r.setStart(n, 0); r.collapse(true); getSelection().removeAllRanges(); getSelection().addRange(r);")
        try await Task.sleep(for: .milliseconds(300))
        let states = page.messages.filter { $0.name == HTMLEditorMessage.state.rawValue }.compactMap { $0.body as? String }
            .compactMap { try? JSONDecoder().decode(HTMLEditorState.self, from: Data($0.utf8)) }
        #expect(states.allSatisfy { !$0.focused }, "clause 5.7: expected focused false while scripts run, got \(states)")
    }

    // clear-clause: html-pages#5.7
    @Test("html-pages#5.7: focused is true when the page is editable, its window is key and the selection is in the body",
          .disabled("BACKLOG: needs a key, visible window"))
    func focusedWhenEditableAndKey() async throws {
        let s = try await state("<p>x</p>", keyWindow: true)
        #expect(s?.focused == true, "clause 5.7: expected focused true, got \(String(describing: s))")
    }

    // MARK: 4.1 - 4.3

    // clear-clause: html-pages#4.1
    @Test("html-pages#4.1: pasting inserts the clipboard's plain text only")
    func pastePlainTextOnly() async throws {
        let result = try await b3Edit("<p>x</p>") { page in
            _ = try await page.run(B3JS.prelude + """
            const n = B3textNodes()[0]; B3caret(n, 1);
            const dt = new DataTransfer();
            dt.setData('text/html', '<b style="color:red">hi</b>');
            dt.setData('text/plain', 'hi');
            n.parentNode.dispatchEvent(new ClipboardEvent('paste', { clipboardData: dt, bubbles: true, cancelable: true }));
            """)
        }
        #expect(result == "<p>xhi</p>", "clause 4.1: expected \"<p>xhi</p>\", got \(b3Show(result))")
    }

    // clear-clause: html-pages#4.2
    @Test("html-pages#4.2: a plain click on a link only places the insertion point")
    func plainClickDoesNotNavigate() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load("<p><a href=\"https://example.com\">site</a></p>")
        let prevented = try await page.bool("""
        const a = document.querySelector('a');
        return !a.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, view: window }));
        """)
        #expect(prevented, "clause 4.2: expected the click's navigation prevented")
        try await Task.sleep(for: .milliseconds(200))
        #expect(page.messages.filter { $0.name == HTMLEditorMessage.openLink.rawValue }.isEmpty, "clause 4.2: expected no openLink for a plain click")
        #expect(page.webView.url?.host != "example.com", "clause 4.2: expected the pane not navigated, at \(String(describing: page.webView.url))")
    }

    // clear-clause: html-pages#4.2
    @Test("html-pages#4.2: ⌘-click posts the link's absolute address as openLink")
    func commandClickPostsOpenLink() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load("<p><a href=\"https://example.com\">site</a></p>")
        page.clearMessages()
        _ = try await page.run("document.querySelector('a').dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, view: window, metaKey: true }));")
        let body = await page.messageSince(named: HTMLEditorMessage.openLink.rawValue, timeout: .milliseconds(700)) as? String
        #expect(body == "https://example.com/" || body == "https://example.com",
                "clause 4.2: expected the absolute address of the link, got \(String(describing: body))")
        #expect(page.webView.url?.host != "example.com", "clause 4.2: expected the pane not navigated")
    }

    // clear-clause: html-pages#4.2
    @Test("html-pages#4.2: a relative link is posted as an absolute address")
    func relativeLinkPostedAbsolute() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load("<p><a href=\"docs/a.html\">site</a></p>", baseURL: URL(string: "https://site.test/dir/"))
        page.clearMessages()
        _ = try await page.run("document.querySelector('a').dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, view: window, metaKey: true }));")
        let body = await page.messageSince(named: HTMLEditorMessage.openLink.rawValue, timeout: .milliseconds(700)) as? String
        #expect(body == "https://site.test/dir/docs/a.html", "clause 4.2: expected the absolute address, got \(String(describing: body))")
    }

    // clear-clause: html-pages#4.3
    @Test("html-pages#4.3: Return at the end of a paragraph and typing 'y' writes a new <p>, never a <div>")
    func returnMakesParagraph() async throws {
        let result = try await b3Edit("<p>x</p>") { page in
            _ = try await page.run(B3JS.prelude + """
            const n = B3textNodes()[0]; B3caret(n, 1);
            document.execCommand('insertParagraph');
            document.execCommand('insertText', false, 'y');
            """)
        }
        #expect(result == "<p>x</p>\n<p>y</p>", "clause 4.3: expected \"<p>x</p>\\n<p>y</p>\", got \(b3Show(result))")
        #expect(result?.contains("<div") != true, "clause 4.3: expected no <div>, got \(b3Show(result))")
    }

    // MARK: Input from outside

    // clear-clause: html-pages#2.7, html-pages#2.2
    @Test("html-pages#2.7: random markup never crashes the script, and an edit's text is never lost (fuzz)")
    func fuzzRandomMarkup() async throws {
        var rng = B3Rng.fromEnvironment(salt: 21)
        let seed = rng.seed
        let tokens = ["<p>", "</p>", "<b>", "</b>", "<i>", "</i>", "<div>", "</div>", "<table>", "<tr>", "<td>", "</table>", "<li>", "<ul>", "</ul>",
                      "text", " ", "\n", "&amp;", "&copy;", "&nbsp;", "<!-- c -->", "<script>var a = 1 < 2;</script>", "<br>", "<a href='x'>", "</a>",
                      "<frameset>", "</span>", "<span>", "<x-y>", "<svg>", "</svg>", "<select><option>", "<style>p{}</style>", "<textarea>t</textarea>",
                      "<pre>\nq</pre>", "&", "<", ">", "\u{a0}", "<h1>", "</h1>", "<!doctype html>", "<html>", "<body>", "<img src=x>", "<p class=a id='b'>"]
        let page = B3Page()
        defer { page.tearDown() }
        var failures = 0
        for caseNumber in 0..<60 {
            var source = ""
            for _ in 0..<rng.int(1...14) { source += rng.pick(tokens) }
            do {
                try await page.load(source)
                _ = try await page.run("document.body.appendChild(document.createTextNode(' B3EDIT')); document.body.dispatchEvent(new Event('input', {bubbles: true}));")
                let result = await page.nextSource()
                if result?.contains("B3EDIT") != true {
                    failures += 1
                    if failures <= 3 { Issue.record("clause 2.7: seed \(seed) case \(caseNumber): the text of the edit is missing from \(b3Show(result)); source \(source.debugDescription)") }
                }
            } catch {
                failures += 1
                if failures <= 3 { Issue.record("clause 2.2: seed \(seed) case \(caseNumber): the script failed with \(error) on \(source.debugDescription)") }
            }
        }
        #expect(failures == 0, "clause 2.7: \(failures) cases failed (seed \(seed))")
    }
}
