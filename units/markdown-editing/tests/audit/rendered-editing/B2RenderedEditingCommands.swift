import Foundation
import Testing
import MarkdownEditingContract
import MarkdownEditing

// rendered-editing, Requirement 5: what each command does. One test per Example, plus Must-not tests.

@Suite("rendered-editing: commands")
@MainActor
struct B2CommandTests {
    // MARK: 5.1

    // clear-clause: rendered-editing#5.1
    @Test("rendered-editing#5.1: Bold on [word] gives \"a **word** b\"")
    func boldExample() async throws {
        try await b2Expect(clause: "5.1", md: "a word b", sel: .select("word"), .bold, gives: "a **word** b\n")
    }
    // clear-clause: rendered-editing#5.1
    @Test("rendered-editing#5.1: Italic on [word] gives \"a *word* b\"")
    func italicExample() async throws {
        try await b2Expect(clause: "5.1", md: "a word b", sel: .select("word"), .italic, gives: "a *word* b\n")
    }
    // clear-clause: rendered-editing#5.1
    @Test("rendered-editing#5.1: Strikethrough on [word] gives \"a ~~word~~ b\"")
    func strikeExample() async throws {
        try await b2Expect(clause: "5.1", md: "a word b", sel: .select("word"), .strikethrough, gives: "a ~~word~~ b\n")
    }
    // clear-clause: rendered-editing#5.1
    @Test("rendered-editing#5.1: Bold then typing ' more' at the end of [word] gives \"**word more**\"")
    func boldThenType() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("word")
        try await page.select(.select("word"))
        try await page.command(.bold)
        try await page.js("getSelection().collapseToEnd();")
        let mark = page.sink.markdown.count
        try await page.type(" more")
        let got = await page.nextWrite(after: mark)
        #expect(got == "**word more**\n", "clause 5.1: expected \"**word more**\\n\", got \(String(describing: got))")
    }
    // clear-clause: rendered-editing#5.1
    @Test("rendered-editing#5.1: Bold with a bold selection toggles it off, and text outside the selection is unchanged")
    func boldToggleOffAndOutside() async throws {
        try await b2Expect(clause: "5.1", md: "a **word** b", sel: .select("word"), .bold, gives: "a word b\n")
        try await b2Expect(clause: "5.1 (must not change text outside)", md: "one two three", sel: .select("two"), .italic, gives: "one *two* three\n")
    }

    // MARK: 5.2

    // clear-clause: rendered-editing#5.2
    @Test("rendered-editing#5.2: Inline Code on [word] gives a code span")
    func codeSelected() async throws {
        try await b2Expect(clause: "5.2", md: "a word b", sel: .select("word"), .code, gives: "a `word` b\n")
    }
    // clear-clause: rendered-editing#5.2
    @Test("rendered-editing#5.2: Inline Code with no selection inserts the placeholder `code`")
    func codePlaceholder() async throws {
        try await b2Expect(clause: "5.2", md: "a word b", sel: .caret("a wo|rd b"), .code, gives: "a wo`code`rd b\n")
    }
    // clear-clause: rendered-editing#5.2
    @Test("rendered-editing#5.2: Inline Code inside inline code removes the code formatting")
    func codeToggleOff() async throws {
        try await b2Expect(clause: "5.2", md: "a `word` b", sel: .caret("wo|rd"), .code, gives: "a word b\n")
    }
    // clear-clause: rendered-editing#5.2
    @Test("rendered-editing#5.2: with text selected the placeholder is never inserted")
    func codeNoPlaceholderWhenSelected() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("a word b")
        try await page.select(.select("word"))
        let mark = page.sink.markdown.count
        try await page.command(.code)
        let got = try await page.result(after: mark)
        #expect(!got.contains("code"), "clause 5.2: the placeholder must not be inserted over a selection, got \(got.debugDescription)")
    }

    // MARK: 5.3

    // clear-clause: rendered-editing#5.3
    @Test("rendered-editing#5.3: Title 2 on a paragraph gives \"## Title\"")
    func titleFromBody() async throws {
        try await b2Expect(clause: "5.3", md: "Title", sel: .caret("Tit|le"), .block, "h2", gives: "## Title\n")
    }
    // clear-clause: rendered-editing#5.3
    @Test("rendered-editing#5.3: Title 2 on a Title 2 gives Body")
    func titleToBody() async throws {
        try await b2Expect(clause: "5.3", md: "## Title", sel: .caret("Tit|le"), .block, "h2", gives: "Title\n")
    }
    // clear-clause: rendered-editing#5.3
    @Test("rendered-editing#5.3: Title 3 on a Title 2 gives \"### Title\"")
    func titleChange() async throws {
        try await b2Expect(clause: "5.3", md: "## Title", sel: .caret("Tit|le"), .block, "h3", gives: "### Title\n")
    }
    // clear-clause: rendered-editing#5.3
    @Test("rendered-editing#5.3: Code Block on a paragraph gives a fenced block")
    func codeBlockFromBody() async throws {
        try await b2Expect(clause: "5.3", md: "code here", sel: .caret("co|de here"), .block, "pre", gives: "```\ncode here\n```\n")
    }
    // clear-clause: rendered-editing#5.3
    @Test("rendered-editing#5.3: Code Block on a code block gives Body")
    func codeBlockToBody() async throws {
        try await b2Expect(clause: "5.3", md: "```\ncode here\n```", sel: .caret("co|de here"), .block, "pre", gives: "code here\n")
    }
    // clear-clause: rendered-editing#5.3
    @Test("rendered-editing#5.3: Body (p) turns a heading into a paragraph; other blocks are not changed")
    func bodyAndOthersUnchanged() async throws {
        try await b2Expect(clause: "5.3", md: "## Head\n\nother\n\n# Big\n", sel: .caret("He|ad"), .block, "p", gives: "Head\n\nother\n\n# Big\n")
        try await b2Expect(clause: "5.3 (must not change other blocks)", md: "one\n\ntwo\n\nthree", sel: .caret("tw|o"), .block, "h1", gives: "one\n\n# two\n\nthree\n")
    }

    // MARK: 5.4

    // clear-clause: rendered-editing#5.4
    @Test("rendered-editing#5.4: Circle on a paragraph gives \"* one\"")
    func circleFromPara() async throws {
        try await b2Expect(clause: "5.4", md: "one", sel: .caret("o|ne"), .list, "*", gives: "* one\n")
    }
    // clear-clause: rendered-editing#5.4
    @Test("rendered-editing#5.4: Square on a dash list changes its bullet")
    func squareOnList() async throws {
        try await b2Expect(clause: "5.4", md: "- a\n- b", sel: .caret("|a"), .list, "+", gives: "+ a\n+ b\n")
    }
    // clear-clause: rendered-editing#5.4
    @Test("rendered-editing#5.4: Square on two selected paragraphs gives a list")
    func squareOnTwoParagraphs() async throws {
        try await b2Expect(clause: "5.4", md: "one\n\ntwo", sel: .span("|one", "two|"), .list, "+", gives: "+ one\n+ two\n")
    }
    // clear-clause: rendered-editing#5.4
    @Test("rendered-editing#5.4: Disc on a numbered item turns it into a bullet")
    func discOnNumbered() async throws {
        try await b2Expect(clause: "5.4", md: "1. a", sel: .caret("|a"), .list, "-", gives: "- a\n")
    }
    // clear-clause: rendered-editing#5.4
    @Test("rendered-editing#5.4: the bullet of a list the selection isn't in is not changed")
    func bulletOtherListUntouched() async throws {
        try await b2Expect(clause: "5.4", md: "- a\n\npara\n\n* c\n", sel: .caret("|a"), .list, "+", gives: "+ a\n\npara\n\n* c\n")
    }

    // MARK: 5.5

    // clear-clause: rendered-editing#5.5
    @Test("rendered-editing#5.5: Bulleted List on a paragraph gives \"- para\"")
    func bulletFromPara() async throws {
        try await b2Expect(clause: "5.5", md: "para", sel: .caret("|para"), .list, "-", gives: "- para\n")
    }
    // The toggle itself (remove the list when in a bulleted list, else Disc) is the controller's `toggleBulletList`;
    // rendered-pane tests drive that. Here the page's `none` value stands for the removal.
    // clear-clause: rendered-editing#5.5
    @Test("rendered-editing#5.5: removing the list from item a of \"- a\\n- b\" gives \"a\\n\\n- b\"")
    func bulletRemoveFirst() async throws {
        try await b2Expect(clause: "5.5", md: "- a\n- b", sel: .caret("|a"), .list, "none", gives: "a\n\n- b\n")
    }
    // clear-clause: rendered-editing#5.5
    @Test("rendered-editing#5.5: removing a circle list's only item gives \"a\"")
    func bulletRemoveOnly() async throws {
        try await b2Expect(clause: "5.5", md: "* a", sel: .caret("|a"), .list, "none", gives: "a\n")
    }

    // MARK: 5.6

    // clear-clause: rendered-editing#5.6
    @Test("rendered-editing#5.6: Numbered List on a paragraph gives \"1. para\"")
    func numberedFromPara() async throws {
        try await b2Expect(clause: "5.6", md: "para", sel: .caret("|para"), .list, "ordered", gives: "1. para\n")
    }
    // clear-clause: rendered-editing#5.6
    @Test("rendered-editing#5.6: Numbered List on a bulleted list makes it numbered (never removes a bulleted list)")
    func numberedOnBulleted() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("- a\n- b")
        try await page.select(.caret("|a"))
        let mark = page.sink.markdown.count
        try await page.command(.list, "ordered")
        let got = try await page.result(after: mark)
        #expect(got.contains("1. a"), "clause 5.6: a bulleted item becomes numbered; got \(got.debugDescription)")
        #expect(!got.contains("- a"), "clause 5.6: the bulleted item must not stay bulleted; got \(got.debugDescription)")
    }
    // clear-clause: rendered-editing#5.6
    @Test("rendered-editing#5.6: Numbered List inside a numbered list removes the list from the item")
    func numberedRemove() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("1. a\n2. b")
        try await page.select(.caret("|a"))
        let mark = page.sink.markdown.count
        try await page.command(.list, "none")
        let got = try await page.result(after: mark)
        #expect(got == "a\n\n1. b\n", "clause 5.6: expected \"a\\n\\n1. b\\n\", got \(got.debugDescription)")
    }

    // MARK: 5.7

    // clear-clause: rendered-editing#5.7
    @Test("rendered-editing#5.7: Checklist on a bulleted list gives unchecked boxes on every item")
    func checklistOnBullets() async throws {
        try await b2Expect(clause: "5.7", md: "- a\n- b", sel: .caret("|a"), .list, "task", gives: "- [ ] a\n- [ ] b\n")
    }
    // clear-clause: rendered-editing#5.7
    @Test("rendered-editing#5.7: Checklist on a list with task items removes every box (ticked or not)")
    func checklistRemove() async throws {
        try await b2Expect(clause: "5.7", md: "- [ ] a\n- [x] b", sel: .caret("|a"), .list, "task", gives: "- a\n- b\n")
    }
    // clear-clause: rendered-editing#5.7
    @Test("rendered-editing#5.7: Checklist on a paragraph gives \"- [ ] one\"")
    func checklistFromPara() async throws {
        try await b2Expect(clause: "5.7", md: "one", sel: .caret("|one"), .list, "task", gives: "- [ ] one\n")
    }
    // clear-clause: rendered-editing#5.7
    @Test("rendered-editing#5.7: Checklist on a numbered item makes it a bulleted checklist item")
    func checklistFromNumbered() async throws {
        try await b2Expect(clause: "5.7", md: "1. a\n2. b", sel: .caret("|a"), .list, "task", gives: "- [ ] a\n\n1. b\n")
    }

    // MARK: 5.8

    // clear-clause: rendered-editing#5.8
    @Test("rendered-editing#5.8: Remove List on item b gives \"- a\\n\\nb\"")
    func removeList() async throws {
        try await b2Expect(clause: "5.8", md: "- a\n- b", sel: .caret("|b"), .list, "none", gives: "- a\n\nb\n")
    }
    // clear-clause: rendered-editing#5.8
    @Test("rendered-editing#5.8: Remove List outside a list changes nothing")
    func removeListOutside() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("para")
        try await page.select(.caret("|para"))
        let before = try await page.editorHTML()
        try await page.command(.list, "none")
        let after = try await page.editorHTML()
        #expect(before == after, "clause 5.8: expected the page unchanged outside a list; before \(before.debugDescription) after \(after.debugDescription)")
    }

    // MARK: 5.9

    // clear-clause: rendered-editing#5.9
    @Test("rendered-editing#5.9: Block Quote on a paragraph quotes it")
    func quote() async throws {
        try await b2Expect(clause: "5.9", md: "para", sel: .caret("pa|ra"), .quote, gives: "> para\n")
    }
    // clear-clause: rendered-editing#5.9
    @Test("rendered-editing#5.9: Block Quote inside a quote unquotes the paragraph")
    func unquote() async throws {
        try await b2Expect(clause: "5.9", md: "> para", sel: .caret("pa|ra"), .quote, gives: "para\n")
    }
    // clear-clause: rendered-editing#5.9
    @Test("rendered-editing#5.9: Block Quote in a list quotes the whole list, not the item")
    func quoteList() async throws {
        try await b2Expect(clause: "5.9", md: "- a\n- b", sel: .caret("|b"), .quote, gives: "> - a\n> - b\n")
    }
    // clear-clause: rendered-editing#5.9
    @Test("rendered-editing#5.9: Block Quote in a list inside a quote removes that quote")
    func unquoteList() async throws {
        try await b2Expect(clause: "5.9", md: "> - a\n> - b", sel: .caret("|b"), .quote, gives: "- a\n- b\n")
    }

    // MARK: 5.10

    // clear-clause: rendered-editing#5.10
    @Test("rendered-editing#5.10: a link address on [word] links the selected text")
    func linkSelection() async throws {
        try await b2Expect(clause: "5.10", md: "a word b", sel: .select("word"), .link, "https://example.com", gives: "a [word](https://example.com) b\n")
    }
    // clear-clause: rendered-editing#5.10
    @Test("rendered-editing#5.10: a new address with no selection inside a link changes the whole link's address")
    func linkChangeAddress() async throws {
        try await b2Expect(clause: "5.10", md: "a [word](https://x.y) b", sel: .caret("wo|rd"), .link, "https://z.com", gives: "a [word](https://z.com) b\n")
    }
    // clear-clause: rendered-editing#5.10
    @Test("rendered-editing#5.10: Remove Link (empty address) keeps the text")
    func linkRemove() async throws {
        try await b2Expect(clause: "5.10", md: "a [word](https://x.y) b", sel: .caret("wo|rd"), .link, "", gives: "a word b\n")
    }
    // clear-clause: rendered-editing#5.10
    @Test("rendered-editing#5.10: an address in an empty document is inserted as a link whose text is the address")
    func linkInEmpty() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("")
        try await page.select(.start)
        let mark = page.sink.markdown.count
        try await page.command(.link, "https://example.com")
        let got = try await page.result(after: mark)
        #expect(got == "https://example.com\n", "clause 5.10: expected \"https://example.com\\n\", got \(got.debugDescription)")
    }

    // MARK: 5.11

    // clear-clause: rendered-editing#5.11
    @Test("rendered-editing#5.11: Horizontal Rule after a title, insertion point before 'next'")
    func ruleBeforeNext() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("# Title\n\nnext")
        try await page.select(.caret("Ti|tle"))
        let mark = page.sink.markdown.count
        try await page.command(.rule)
        let got = try await page.result(after: mark)
        #expect(got == "# Title\n\n---\n\nnext\n", "clause 5.11: expected \"# Title\\n\\n---\\n\\nnext\\n\", got \(got.debugDescription)")
        let caretText = try await page.string("const s = getSelection(); const n = s.anchorNode; return (n.nodeType === 3 ? n.data.slice(s.anchorOffset) : n.textContent) + '|' + s.isCollapsed + '|' + s.anchorOffset;")
        let atNext = try await page.bool("const s = getSelection(); const b = [...document.getElementById('editor').children].find(e => e.textContent === 'next'); return !!b && s.isCollapsed && b.contains(s.anchorNode) && (s.anchorNode.nodeType === 3 ? s.anchorOffset === 0 : true);")
        #expect(atNext, "clause 5.11: the insertion point must be at the start of 'next', got \(caretText)")
    }
    // clear-clause: rendered-editing#5.11
    @Test("rendered-editing#5.11: Horizontal Rule as the last block adds an empty paragraph with the insertion point in it")
    func ruleLast() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("# Title")
        try await page.select(.caret("Ti|tle"))
        let mark = page.sink.markdown.count
        try await page.command(.rule)
        let got = try await page.result(after: mark)
        #expect(got == "# Title\n\n---\n", "clause 5.11: expected \"# Title\\n\\n---\\n\", got \(got.debugDescription)")
        let inEmpty = try await page.bool("const s = getSelection(); const last = document.getElementById('editor').lastElementChild; return last.tagName === 'P' && last.textContent === '' && s.isCollapsed && last.contains(s.anchorNode);")
        #expect(inEmpty, "clause 5.11: expected the insertion point in a new empty paragraph after the rule")
    }
    // clear-clause: rendered-editing#5.11
    @Test("rendered-editing#5.11: Horizontal Rule never splits the block holding the insertion point")
    func ruleDoesNotSplit() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("one two three\n\nend")
        try await page.select(.caret("one t|wo three"))
        let mark = page.sink.markdown.count
        try await page.command(.rule)
        let got = try await page.result(after: mark)
        #expect(got == "one two three\n\n---\n\nend\n", "clause 5.11: expected the paragraph whole, got \(got.debugDescription)")
    }

    // MARK: 5.12

    // clear-clause: rendered-editing#5.12
    @Test("rendered-editing#5.12: Clear Formatting on a selection of bold and italic text removes it")
    func clearSelection() async throws {
        try await b2Expect(clause: "5.12", md: "**bold** and *it*", sel: .all, .clear, gives: "bold and it\n")
    }
    // clear-clause: rendered-editing#5.12
    @Test("rendered-editing#5.12: Clear Formatting on a title makes it body text")
    func clearTitle() async throws {
        try await b2Expect(clause: "5.12", md: "# Title", sel: .caret("Ti|tle"), .clear, gives: "Title\n")
    }
    // clear-clause: rendered-editing#5.12
    @Test("rendered-editing#5.12: Clear Formatting keeps links and text")
    func clearKeepsLinks() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("**a** [l](https://x.y) b")
        try await page.select(.all)
        let mark = page.sink.markdown.count
        try await page.command(.clear)
        let got = try await page.result(after: mark)
        #expect(got.contains("[l](https://x.y)") && got.contains("a") && got.contains(" b") && !got.contains("**"), "clause 5.12: links and text must stay, formatting go; got \(got.debugDescription)")
    }

    // MARK: 5.13

    // clear-clause: rendered-editing#5.13
    @Test("rendered-editing#5.13: every command is ignored while read-only (nothing changes, nothing is written)")
    func readOnlyIgnores() async throws {
        let page = try await B2EditorPage.make(editable: false)
        try await page.setMarkdown("plain")
        let before = try await page.editorHTML()
        let selBefore = try await page.snapshot()
        let commands: [(MarkdownEditorCommand, String)] = [(.bold, ""), (.italic, ""), (.strikethrough, ""), (.code, ""), (.block, "h1"), (.quote, ""),
                                                           (.list, "-"), (.list, "task"), (.link, "https://x.y"), (.rule, ""), (.clear, "")]
        for (c, v) in commands { try await page.command(c, v) }
        await b2Sleep(300)
        let after = try await page.editorHTML()
        #expect(after == before, "clause 5.13: the read-only page changed; before \(before.debugDescription), after \(after.debugDescription)")
        #expect(page.sink.markdown.isEmpty, "clause 5.13: nothing may be written, got \(page.sink.markdown)")
        let selAfter = try await page.snapshot()
        #expect(selAfter == selBefore, "clause 5.13: the selection must not move; before \(selBefore), after \(selAfter)")
        let focused = try await page.bool("return document.activeElement === document.getElementById('editor');")
        #expect(!focused, "clause 5.13: an ignored command must not move the focus")
    }
}
