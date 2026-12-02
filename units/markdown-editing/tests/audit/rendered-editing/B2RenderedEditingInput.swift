import Foundation
import Testing
import MarkdownEditingContract
import MarkdownEditing

// rendered-editing, Requirements 6 to 9: keys and clicks, clipboard, check boxes, read-only page.

@Suite("rendered-editing: keys, clicks, clipboard, check boxes, read-only")
@MainActor
struct B2InputTests {
    // MARK: 6

    // clear-clause: rendered-editing#6.1
    @Test("rendered-editing#6.1: Tab in item b nests it under a; Shift-Tab outdents it again")
    func tabIndentOutdent() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("- a\n- b")
        try await page.select(.caret("|b"))
        var mark = page.sink.markdown.count
        try await page.key("Tab")
        var got = await page.nextWrite(after: mark)
        #expect(got == "- a\n  - b\n", "clause 6.1: expected \"- a\\n  - b\\n\", got \(String(describing: got))")
        mark = page.sink.markdown.count
        try await page.key("Tab", .init(shift: true))
        got = await page.nextWrite(after: mark)
        #expect(got == "- a\n- b\n", "clause 6.1: expected \"- a\\n- b\\n\", got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#6.1
    @Test("rendered-editing#6.1: Tab in a list item never inserts a tab character, and the key is handled by the page")
    func tabNoCharacter() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("- a\n- b")
        try await page.select(.caret("|b"))
        let prevented = try await page.key("Tab")
        #expect(prevented, "clause 6.1: the page must handle Tab itself (preventDefault)")
        let text = try await page.editorText()
        #expect(!text.contains("\t"), "clause 6.1: no tab character may be inserted, got \(text.debugDescription)")
    }

    // clear-clause: rendered-editing#6.1
    @Test("rendered-editing#6.1: Shift-Tab outdents a nested item that came from the Markdown")
    func shiftTabFromMarkdown() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("- a\n  - b")
        try await page.select(.caret("|b"))
        let mark = page.sink.markdown.count
        try await page.key("Tab", .init(shift: true))
        let got = await page.nextWrite(after: mark)
        #expect(got == "- a\n- b\n", "clause 6.1: expected \"- a\\n- b\\n\", got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#6.2
    @Test("rendered-editing#6.2: Tab in a code block inserts four spaces and the page handles the key")
    func tabInCode() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("```\nab\n```")
        try await page.select(.caret("a|b"))
        let mark = page.sink.markdown.count
        let prevented = try await page.key("Tab")
        let got = await page.nextWrite(after: mark)
        #expect(got == "```\na    b\n```\n", "clause 6.2: expected four spaces, got \(String(describing: got))")
        #expect(prevented, "clause 6.2: Tab must not move the focus out of the pane (preventDefault expected)")
    }

    // clear-clause: rendered-editing#6.3
    @Test("rendered-editing#6.3: Return in a code block starts a new line in the same block")
    func returnInCode() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("```\nab\n```")
        try await page.select(.caret("a|b"))
        let mark = page.sink.markdown.count
        try await page.key("Enter")
        let got = await page.nextWrite(after: mark)
        #expect(got == "```\na\nb\n```\n", "clause 6.3: expected \"```\\na\\nb\\n```\\n\", got \(String(describing: got))")
        let pres = try await page.double("return document.querySelectorAll('#editor pre').length;")
        #expect(pres == 1, "clause 6.3: the code block must not end or split, found \(pres) blocks")
    }

    // clear-clause: rendered-editing#6.4
    @Test("rendered-editing#6.4: ⌘-clicking a link posts its absolute address")
    func commandClickPosts() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("see [docs](https://example.com/docs) now")
        try await page.js("__b2.mouse(document.querySelector('#editor a'), { metaKey: true });")
        _ = await b2Wait { !page.sink.links.isEmpty }
        #expect(page.sink.links == ["https://example.com/docs"], "clause 6.4: expected openLink with the address, got \(page.sink.links)")
    }

    // clear-clause: rendered-editing#6.4
    @Test("rendered-editing#6.4: a click without ⌘ posts nothing, and the page doesn't navigate")
    func plainClickDoesNothing() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("see [docs](https://example.com/docs) now")
        try await page.js("__b2.mouse(document.querySelector('#editor a'), {});")
        await b2Sleep(200)
        #expect(page.sink.links.isEmpty, "clause 6.4: a plain click must not post openLink, got \(page.sink.links)")
        let url = try await page.string("return location.href;")
        #expect(!url.contains("example.com"), "clause 6.4: the pane must not navigate, location is \(url)")
    }

    // clear-clause: rendered-editing#6.4
    @Test("rendered-editing#6.4: a relative link is posted as an absolute address (against the page's base)")
    func commandClickAbsolute() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("[m](mailto:a@b.co) and [w](http://example.org/x?y=1)")
        try await page.js("__b2.mouse(document.querySelectorAll('#editor a')[0], { metaKey: true }); __b2.mouse(document.querySelectorAll('#editor a')[1], { metaKey: true });")
        _ = await b2Wait { page.sink.links.count >= 2 }
        #expect(page.sink.links == ["mailto:a@b.co", "http://example.org/x?y=1"], "clause 6.4: expected both addresses, got \(page.sink.links)")
    }

    // MARK: 7

    // clear-clause: rendered-editing#7.1
    @Test("rendered-editing#7.1: copying 'ol' of bold gives plain \"**ol**\" and HTML <p data-line=\"0\"><strong>ol</strong></p>")
    func copyFormatted() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("a **bold** b")
        try await page.select(.span("b|old", "bol|d"))
        let clip = try await page.clip("copy")
        #expect(clip.plain == "**ol**", "clause 7.1: expected plain \"**ol**\", got \(clip.plain.debugDescription)")
        #expect(clip.html == "<p data-line=\"0\"><strong>ol</strong></p>", "clause 7.1: expected the wrapped HTML, got \(clip.html.debugDescription)")
        #expect(clip.prevented, "clause 7.1: the page must supply the clipboard itself")
    }

    // clear-clause: rendered-editing#7.1
    @Test("rendered-editing#7.1: copying 'text' of plain text gives plain \"text\"")
    func copyPlain() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("plain text here")
        try await page.select(.select("text"))
        let clip = try await page.clip("copy")
        #expect(clip.plain == "text", "clause 7.1: expected plain \"text\", got \(clip.plain.debugDescription)")
    }

    // clear-clause: rendered-editing#7.1
    @Test("rendered-editing#7.1: plain text never has HTML source or a final line break (generated selections)")
    func copyPlainProperty() async throws {
        let seed = b2Seed()
        var rng = B2SplitMix64(seed: seed)
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("# Head\n\nsome **bold** and *it* text\n\n- one\n- two\n\n> quote\n\n```\ncode\n```\n")
        let spots: [(String, String)] = [("|Head", "Head|"), ("|some", "text|"), ("|one", "two|"), ("|quote", "quote|"), ("|code", "code|"), ("b|old", "an|d"), ("|bold", "it|")]
        for _ in 0..<100 {
            let (a, b) = spots.randomElement(using: &rng)!
            try await page.select(.span(a, b))
            let clip = try await page.clip("copy")
            #expect(!clip.plain.hasSuffix("\n"), "clause 7.1: plain text must not end with a line break: \(clip.plain.debugDescription) (seed \(seed), \(a) to \(b))")
            #expect(!clip.plain.contains("<p") && !clip.plain.contains("</"), "clause 7.1: plain text must not hold HTML source: \(clip.plain.debugDescription) (seed \(seed))")
        }
    }

    // clear-clause: rendered-editing#7.2
    @Test("rendered-editing#7.2: cutting 'a' from \"- a\\n- b\" puts \"a\" on the clipboard; the document becomes \"-\\n- b\"")
    func cutExample() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("- a\n- b")
        try await page.select(.select("a"))
        let mark = page.sink.markdown.count
        let clip = try await page.clip("cut")
        #expect(clip.plain == "a", "clause 7.2: expected plain \"a\", got \(clip.plain.debugDescription)")
        let got = await page.nextWrite(after: mark)
        #expect(got == "-\n- b\n", "clause 7.2: expected \"-\\n- b\\n\", got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#7.2
    @Test("rendered-editing#7.2: cutting with nothing selected deletes nothing")
    func cutNothing() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("keep me")
        try await page.select(.caret("kee|p me"))
        let before = try await page.editorHTML()
        _ = try await page.clip("cut")
        await b2Sleep(200)
        let after = try await page.editorHTML()
        #expect(before == after, "clause 7.2: nothing may be deleted when nothing went on the clipboard; before \(before.debugDescription) after \(after.debugDescription)")
    }

    // clear-clause: rendered-editing#7.3
    @Test("rendered-editing#7.3: pasting **raw** (with HTML <b>raw</b>) in a code block inserts the plain text exactly")
    func pasteInCode() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("```\nab\n```")
        try await page.select(.caret("a|b"))
        let mark = page.sink.markdown.count
        _ = try await page.clip("paste", plain: "**raw**", html: "<b>raw</b>")
        let got = await page.nextWrite(after: mark)
        #expect(got == "```\na**raw**b\n```\n", "clause 7.3: expected \"```\\na**raw**b\\n```\\n\", got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#7.4
    @Test("rendered-editing#7.4: pasting bold HTML into an empty paragraph writes **hello**")
    func pasteHTML() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("")
        try await page.select(.start)
        let mark = page.sink.markdown.count
        _ = try await page.clip("paste", plain: "hello", html: "<meta charset='utf-8'><b>hello</b>")
        let got = await page.nextWrite(after: mark)
        #expect(got == "**hello**\n", "clause 7.4: expected \"**hello**\\n\", got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#7.4
    @Test("rendered-editing#7.4: the plain version of pasted formatted text is not read as Markdown")
    func pasteHTMLNotMarkdown() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("")
        try await page.select(.start)
        let mark = page.sink.markdown.count
        _ = try await page.clip("paste", plain: "# not a title", html: "<span>not a title</span>")
        let got = await page.nextWrite(after: mark)
        #expect(got == "not a title\n", "clause 7.4: expected the HTML to win, \"not a title\\n\", got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#7.5
    @Test("rendered-editing#7.5: pasting plain \"# Head\\n\\n- item\" at x|y reads it as Markdown")
    func pastePlainBlocks() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("xy")
        try await page.select(.caret("x|y"))
        let mark = page.sink.markdown.count
        _ = try await page.clip("paste", plain: "# Head\n\n- item")
        let got = await page.nextWrite(after: mark)
        #expect(got == "x\n\n# Head\n\n- item\n\ny\n", "clause 7.5: expected \"x\\n\\n# Head\\n\\n- item\\n\\ny\\n\", got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#7.5
    @Test("rendered-editing#7.5: pasting plain \"**hi** \" at \"x |y\" inserts inline, with a space on each side")
    func pastePlainInline() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("x y")
        try await page.select(.caret("x |y"))
        let mark = page.sink.markdown.count
        _ = try await page.clip("paste", plain: "**hi** ")
        let got = await page.nextWrite(after: mark)
        #expect(got == "x **hi** y\n", "clause 7.5: expected \"x **hi** y\\n\", got \(String(describing: got))")
        let paragraphs = try await page.double("return document.querySelectorAll('#editor > p').length;")
        #expect(paragraphs == 1, "clause 7.5: a single-paragraph paste must not split the paragraph, found \(paragraphs)")
    }

    // clear-clause: rendered-editing#7.5
    @Test("rendered-editing#7.5: pasted spaces at the start and end are kept as non-breaking spaces")
    func pastePlainSpaces() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("xy")
        try await page.select(.caret("x|y"))
        _ = try await page.clip("paste", plain: " mid ")
        let html = try await page.editorHTML()
        #expect(html.contains("&nbsp;mid&nbsp;") || html.contains("\u{00A0}mid\u{00A0}"), "clause 7.5: expected non-breaking spaces around 'mid', got \(html.debugDescription)")
    }

    // MARK: 8

    // clear-clause: rendered-editing#8.1
    @Test("rendered-editing#8.1: clicking the check box of \"- [ ] a\" writes \"- [x] a\"")
    func tickBox() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("- [ ] a")
        let mark = page.sink.markdown.count
        try await page.js("document.querySelector('#editor input[type=checkbox]').click();")
        let got = await page.nextWrite(after: mark)
        #expect(got == "- [x] a\n", "clause 8.1: expected \"- [x] a\\n\", got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#8.1
    @Test("rendered-editing#8.1: clicking a ticked box unticks it, and other items' boxes don't change")
    func untickBox() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("- [x] a\n- [ ] b\n- [x] c")
        let mark = page.sink.markdown.count
        try await page.js("document.querySelectorAll('#editor input[type=checkbox]')[0].click();")
        let got = await page.nextWrite(after: mark)
        #expect(got == "- [ ] a\n- [ ] b\n- [x] c\n", "clause 8.1: expected only the first box unticked, got \(String(describing: got))")
    }

    // MARK: 9

    // clear-clause: rendered-editing#9.1
    @Test("rendered-editing#9.1: a read-only page is not editable and its check boxes are disabled")
    func readOnlyPage() async throws {
        let page = try await B2EditorPage.make(editable: false)
        try await page.setMarkdown("# Guide\n\n- [x] done\n")
        let s = try await page.string("""
            const e = document.getElementById('editor'), b = e.querySelector('input[type=checkbox]');
            return JSON.stringify({ editable: e.isContentEditable, disabled: b.disabled, checked: b.checked });
            """)
        let o = try JSONSerialization.jsonObject(with: Data(s.utf8)) as! [String: Bool]
        #expect(o["editable"] == false, "clause 9.1: the page must not be editable")
        #expect(o["disabled"] == true && o["checked"] == true, "clause 9.1: expected a ticked, disabled box, got \(s)")
    }

    // clear-clause: rendered-editing#9.1
    @Test("rendered-editing#9.1: clicking, typing and formatting in a read-only page change nothing and write nothing")
    func readOnlyNoChange() async throws {
        let page = try await B2EditorPage.make(editable: false)
        try await page.setMarkdown("- [x] done\n\nword\n")
        let before = try await page.editorHTML()
        try await page.js("document.querySelector('#editor input[type=checkbox]').click();")
        try await page.js("""
            const s = getSelection(); const w = [...document.querySelectorAll('#editor p')].pop(); s.collapse(w.firstChild, 1);
            document.execCommand('insertText', false, 'Q');
            """)
        try await page.command(.bold)
        await b2Sleep(300)
        let after = try await page.editorHTML()
        #expect(after == before, "clause 9.1: the read-only page changed; before \(before.debugDescription) after \(after.debugDescription)")
        #expect(page.sink.markdown.isEmpty, "clause 9.1: a read-only page never writes, got \(page.sink.markdown)")
    }

    // clear-clause: rendered-editing#9.1
    @Test("rendered-editing#9.1: each new text starts at the top of the page")
    func readOnlyStartsAtTop() async throws {
        let page = try await B2EditorPage.make(editable: false)
        let long = (0..<200).map { "line \($0)" }.joined(separator: "\n\n")
        try await page.setMarkdown(long)
        try await page.js("window.scrollTo(0, 1500);")
        await b2Sleep(50)
        let scrolled = try await page.double("return window.scrollY;")
        #expect(scrolled > 500, "test set-up: the page must scroll (got \(scrolled))")
        try await page.setMarkdown(long + "\n\nmore")
        let top = try await page.double("return window.scrollY;")
        #expect(top == 0, "clause 9.1: expected the new text at the top, scrollY is \(top)")
    }

    // clear-clause: rendered-editing#1.3
    @Test("rendered-editing#1.3: while editable, new text keeps the scroll position")
    func editableKeepsScroll() async throws {
        let page = try await B2EditorPage.make()
        let long = (0..<200).map { "line \($0)" }.joined(separator: "\n\n")
        try await page.setMarkdown(long)
        try await page.js("window.scrollTo(0, 800);")
        await b2Sleep(50)
        let before = try await page.double("return window.scrollY;")
        try await page.setMarkdown(long.replacingOccurrences(of: "line 3\n", with: "line three\n"))
        let after = try await page.double("return window.scrollY;")
        #expect(before > 500 && abs(after - before) <= 1, "clause 1.3: expected scrollY to stay at \(before), got \(after)")
    }
}
