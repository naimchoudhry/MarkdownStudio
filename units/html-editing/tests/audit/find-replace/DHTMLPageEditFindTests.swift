// find-replace#11.3, 11.5, 11.6: find and replace in the HTML page that need HTML features.
import Foundation
import Testing
import FindReplaceContract
import HTMLEditingContract

@Suite("find-replace HTML page: searched text and replacing")
struct DHTMLPageEditFindTests {
    // clear-clause: find-replace#11.3
    @Test("find-replace#11.3: script, style, template and noscript text is not searched")
    func skipsNonText() async {
        let h = await DHTMLPage.make(); defer { h.page.close() }
        await h.showSource("<body><p>color</p><style>p{color:red}</style></body>")
        var r = await h.page.findSearch(dSearch("color"))
        #expect(r?.count == 1, "clause 11.3: expected 1 match (the CSS is skipped), got \(String(describing: r))")
        await h.updateSource("<html><body><p>one color</p><script>var color = 1;</script><template>color</template><noscript>color</noscript><style>.color{}</style></body></html>")
        r = await h.page.findSearch(dSearch("color"))
        #expect(r?.count == 1, "clause 11.3: expected 1 match outside script, template, noscript and style, got \(String(describing: r))")
        r = await h.page.findSearch(dSearch("var", matchCase: true))
        #expect(r?.count == 0, "clause 11.3: code inside <script> must not match, got \(String(describing: r))")
    }

    // clear-clause: find-replace#11.5
    @Test("find-replace#11.5: Replace rewrites the source of only the element that changed, straight away")
    func replaceRewritesElement() async {
        let h = await DHTMLPage.make(); defer { h.page.close() }
        let source = "<!DOCTYPE html>\n<html>\n<body>\n<p>cat</p>\n<!-- keep   this -->\n<p  class='x'>dog   dog</p>\n</body>\n</html>"
        await h.showSource(source)
        _ = await h.page.findSearch(dSearch("cat"))
        h.page.clearMessages()
        let start = ContinuousClock.now
        _ = await h.page.findReplace(0, "bird")
        let body = await h.page.waitForMessage(HTMLEditorMessage.source.rawValue) as? String
        let elapsed = ContinuousClock.now - start
        #expect(body != nil && body!.contains("<p>bird</p>") && !body!.contains("cat"), "clause 11.5: expected <p>bird</p> in the source, got \(String(describing: body))")
        #expect(body?.hasSuffix("\n<!-- keep   this -->\n<p  class='x'>dog   dog</p>\n</body>\n</html>") == true && body?.hasPrefix("<!DOCTYPE html>\n<html>\n<body>\n") == true,
                "clause 11.5: the rest of the source must be left as it was, got \(String(describing: body))")
        #expect(elapsed < .milliseconds(250), "clause 11.5: the edit must reach the source straight away, took \(elapsed)")
    }

    // clear-clause: find-replace#11.5
    @Test("find-replace#11.5: an empty replacement removes the text; Replace All reaches the source")
    func replaceEmptyAndAll() async {
        let h = await DHTMLPage.make(); defer { h.page.close() }
        await h.showSource("<html><body><p>ab cat</p><p>cat cat</p></body></html>")
        _ = await h.page.findSearch(dSearch("cat"))
        h.page.clearMessages()
        let r = await h.page.findReplaceAll("")
        #expect(r?.replaced == 3, "clause 11.5/6.3: expected 3 replaced, got \(String(describing: r))")
        let body = await h.page.waitForMessage(HTMLEditorMessage.source.rawValue) as? String
        #expect(body != nil && !body!.contains("cat") && body!.contains("ab"), "clause 11.5: expected every cat removed from the source, got \(String(describing: body))")
    }

    // clear-clause: find-replace#11.5
    @Test("find-replace#11.5: formatting inside the replaced text is not kept")
    func replaceDropsInnerFormatting() async {
        let h = await DHTMLPage.make(); defer { h.page.close() }
        await h.showSource("<html><body><p>ab <b>cd</b> ef</p></body></html>")
        _ = await h.page.findSearch(dSearch("cd ef"))
        h.page.clearMessages()
        _ = await h.page.findReplace(0, "X")
        let body = (await h.page.waitForMessage(HTMLEditorMessage.source.rawValue) as? String) ?? ""
        #expect(body.contains("X") && !body.contains("<b>X") && !body.contains("cd"), "clause 11.5: expected plain X, got \(body.debugDescription)")
    }

    // clear-clause: find-replace#11.6
    @Test("find-replace#11.6: a page that can't be edited makes no replacement")
    func readOnlyNoReplace() async {
        let h = await DHTMLPage.make(); defer { h.page.close() }
        let source = "<html><body><p>cat and cat</p></body></html>"
        await h.showSource(source, editable: false)
        let found = await h.page.findSearch(dSearch("cat"))
        #expect(found?.count == 2, "clause 11.6 premise: 2 matches, got \(String(describing: found))")
        h.page.clearMessages()
        let one = await h.page.findReplace(0, "dog")
        #expect(one?.count == 2 && one?.current == 0, "clause 11.6: Replace expected the result unchanged, got \(String(describing: one))")
        let all = await h.page.findReplaceAll("dog")
        #expect(all?.replaced == 0, "clause 11.6: Replace All expected 0 replaced, got \(String(describing: all))")
        await h.page.wait(ms: 300)
        let text = await h.documentText()
        #expect(text == "cat and cat", "clause 11.6: the page must not change, got \(text.debugDescription)")
        #expect(h.page.messages(named: HTMLEditorMessage.source.rawValue).isEmpty, "clause 11.6: the source must not change, got \(h.page.messages)")
    }

    // clear-clause: find-replace#11.7
    @Test("find-replace#11.7: after Replace All the first remaining match is current (HTML page)")
    func replaceAllCurrentFirst() async {
        let h = await DHTMLPage.make(); defer { h.page.close() }
        await h.showSource("<html><body><p>a b a</p></body></html>")
        await h.page.call("const s = getSelection(); s.selectAllChildren(document.body); s.collapseToEnd(); return null")
        _ = await h.page.findSearch(dSearch("a"))
        let r = await h.page.findReplaceAll("aa")
        #expect(r?.count == 4 && r?.current == 0 && r?.replaced == 2, "clause 11.7: expected \"1 of 4\", got \(String(describing: r))")
        let text = await h.documentText()
        #expect(text == "aa b aa", "clause 11.7: expected \"aa b aa\", got \(text.debugDescription)")
    }
}
