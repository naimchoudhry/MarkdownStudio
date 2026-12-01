// find-replace#10.4, 11.2, 11.4, 11.5, 11.7: find and replace in the Markdown page that need Markdown features.
import Foundation
import Testing
import FindReplaceContract
import MarkdownEditingContract

@Suite("find-replace Markdown page: folding, embedded HTML, replacing")
struct DMarkdownPageEditFindTests {
    private func elementText(_ h: DMarkdownPage, _ selector: String) async -> String? {
        await h.page.string("const e = document.querySelector(s); return e ? e.textContent : null", ["s": selector])
    }

    // clear-clause: find-replace#10.4
    @Test("find-replace#10.4: a match in a folded outline section opens the section")
    func revealOpensFold() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        let filler = (0..<60).map { "Filler paragraph \($0)." }.joined(separator: "\n\n")
        await h.showMarkdown("# Top\n\nintro\n\n## Sub\n\nhidden word zq1x here\n\n\(filler)\n")
        await h.page.call("editorCommand('outline', '1'); return null")
        let hiddenBefore = await h.page.bool("""
            const e = Array.from(document.getElementById('editor').children).find(c => c.textContent.includes('zq1x'));
            return e.getBoundingClientRect().height === 0
            """)
        #expect(hiddenBefore == true, "clause 10.4 premise: Title 1 Only hides the paragraph")
        let r = await h.page.findSearch(dSearch("zq1x"))
        #expect(r?.count == 1, "clause 11.2/10.4: a match inside a folded section is still found, got \(String(describing: r))")
        let visible = await h.page.bool("""
            const e = Array.from(document.getElementById('editor').children).find(c => c.textContent.includes('zq1x'));
            return e.getBoundingClientRect().height > 0 && !e.classList.contains('\(MarkdownFoldingClass.hidden.rawValue)')
            """)
        #expect(visible == true, "clause 10.4: expected the section opened so the match is visible, got \(String(describing: visible))")
    }

    // clear-clause: find-replace#11.2
    @Test("find-replace#11.2: the whole rendered document is searched, folded sections and embedded HTML included")
    func searchesEverything() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown("# A\n\nfolded hello\n\n# B\n\n<div>Hello</div>\n")
        await h.page.call("editorCommand('outline', 'collapse'); return null")
        let r = await h.page.findSearch(dSearch("hello"))
        #expect(r?.count == 2, "clause 11.2: expected 2 matches (folded paragraph and embedded block), got \(String(describing: r))")
        let embedded = await h.page.findSearch(dSearch("Hello", matchCase: true))
        #expect(embedded?.count == 1, "clause 11.2: an embedded <div>Hello</div> expected 1 match, got \(String(describing: embedded))")
    }

    // clear-clause: find-replace#11.4
    @Test("find-replace#11.4: Replace All skips a match inside an embedded HTML block and doesn't count it")
    func replaceAllSkipsRaw() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown("Hello there\n\n<div>Hello</div>\n")
        let found = await h.page.findSearch(dSearch("Hello"))
        #expect(found?.count == 2, "clause 11.4 premise: 2 matches, got \(String(describing: found))")
        let r = await h.page.findReplaceAll("Bye")
        #expect(r?.replaced == 1, "clause 11.4: expected \"Replaced 1 match\", got \(String(describing: r))")
        let paragraph = await elementText(h, "p")
        let raw = await elementText(h, ".md-raw")
        #expect(paragraph == "Bye there" && raw == "Hello", "clause 11.4: expected the paragraph changed and the block untouched, got \(String(describing: paragraph)) / \(String(describing: raw))")
    }

    // clear-clause: find-replace#11.4
    @Test("find-replace#11.4: Replace on a match inside an embedded block leaves the text and the current index")
    func replaceSingleSkipsRaw() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown("Hello there\n\n<div>Hello</div>\n")
        _ = await h.page.findSearch(dSearch("Hello"))
        _ = await h.page.findSelect(1)
        h.page.clearMessages()
        let r = await h.page.findReplace(1, "Bye")
        #expect(r?.count == 2 && r?.current == 1, "clause 11.4: expected count 2 and current 1 unchanged, got \(String(describing: r))")
        let raw = await elementText(h, ".md-raw")
        #expect(raw == "Hello", "clause 11.4: the embedded block must be unchanged, got \(String(describing: raw))")
        await h.page.wait(ms: 300)
        #expect(h.page.messages(named: MarkdownEditorMessage.markdown.rawValue).isEmpty, "clause 11.4: nothing changed, expected no markdown message, got \(h.page.messages)")
    }

    // clear-clause: find-replace#11.5
    @Test("find-replace#11.5: Replace puts plain text in place and sends the regenerated Markdown straight away")
    func replaceSendsMarkdown() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown("a **cat**")
        _ = await h.page.findSearch(dSearch("cat"))
        h.page.clearMessages()
        let start = ContinuousClock.now
        let r = await h.page.findReplace(0, "dog")
        #expect(r?.count == 0 || r?.count == 1, "clause 11.5: unexpected result \(String(describing: r))")
        let body = await h.page.waitForMessage(MarkdownEditorMessage.markdown.rawValue)
        let elapsed = ContinuousClock.now - start
        #expect((body as? String)?.trimmingCharacters(in: .newlines) == "a **dog**", "clause 11.5: expected the source \"a **dog**\", got \(String(describing: body))")
        #expect(elapsed < .milliseconds(250), "clause 11.5: the edit must reach the source straight away, took \(elapsed)")
    }

    // clear-clause: find-replace#11.5
    @Test("find-replace#11.5: an empty replacement removes the match; formatting inside the replaced text is not kept")
    func replaceEmptyAndFormatting() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown("ab cat")
        _ = await h.page.findSearch(dSearch("cat"))
        h.page.clearMessages()
        _ = await h.page.findReplace(0, "")
        let removed = (await h.page.waitForMessage(MarkdownEditorMessage.markdown.rawValue) as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
        #expect(removed == "ab", "clause 11.5: an empty replacement expected \"ab\", got \(String(describing: removed))")

        await h.showMarkdown("ab **cd** ef")
        _ = await h.page.findSearch(dSearch("cd ef"))
        h.page.clearMessages()
        _ = await h.page.findReplace(0, "X")
        let md = (await h.page.waitForMessage(MarkdownEditorMessage.markdown.rawValue) as? String) ?? ""
        #expect(md.hasPrefix("ab ") && md.contains("X") && !md.contains("**X") && !md.contains("X**") && !md.contains("cd"),
                "clause 11.5: expected the replacement as plain text without the bold, got \(md.debugDescription)")
    }

    // clear-clause: find-replace#11.7
    @Test("find-replace#11.7: after Replace All the first remaining match is current (Markdown page)")
    func replaceAllCurrentFirst() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown("a b a")
        await h.page.call("const ed = document.getElementById('editor'); const s = getSelection(); s.selectAllChildren(ed); s.collapseToEnd(); return null")
        let found = await h.page.findSearch(dSearch("a"))
        #expect(found?.count == 2, "clause 11.7 premise: 2 matches, got \(String(describing: found))")
        let r = await h.page.findReplaceAll("aa")
        #expect(r?.count == 4 && r?.current == 0 && r?.replaced == 2, "clause 11.7: expected \"1 of 4\" after replacing 2, got \(String(describing: r))")
        let text = await elementText(h, "p")
        #expect(text == "aa b aa", "clause 11.7: expected \"aa b aa\", got \(String(describing: text))")
    }

    // clear-clause: find-replace#11.5
    @Test("find-replace#11.5: Replace All reaches the source in one message")
    func replaceAllSendsMarkdown() async {
        let h = await DMarkdownPage.make(); defer { h.page.close() }
        await h.showMarkdown("cat dog cat\n\ncat")
        _ = await h.page.findSearch(dSearch("cat"))
        h.page.clearMessages()
        let r = await h.page.findReplaceAll("bird")
        #expect(r?.replaced == 3, "clause 6.3/11.5: expected 3 replaced, got \(String(describing: r))")
        let md = (await h.page.waitForMessage(MarkdownEditorMessage.markdown.rawValue) as? String) ?? ""
        #expect(md.trimmingCharacters(in: .newlines) == "bird dog bird\n\nbird", "clause 11.5: expected the regenerated Markdown, got \(md.debugDescription)")
    }
}
