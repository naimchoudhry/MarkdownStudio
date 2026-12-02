// find-replace#4.4, 4.6, 6.1, 6.3, 8.1, 11.4-11.7, 12.2: the rendered pane as a FindEngine (RenderedPaneUnit.makeEditorHost).
import AppKit
import Foundation
import Testing
import FindReplaceContract
import RenderedPaneContract

@Suite("find-replace rendered pane engine")
struct DRenderedPaneFindTests {
    // clear-clause: find-replace#8.1
    @Test("find-replace#8.1: the pane registers as the rendered engine")
    func registers() async {
        let r = await DRenderedRig(content: .markdown, text: "cat dog"); defer { r.close() }
        #expect(r.find.engines[.rendered] != nil, "clause 8.1: expected an engine registered for .rendered")
    }

    // clear-clause: find-replace#8.1
    @Test("find-replace#8.1: the rendered pane reports when its page gains focus", .disabled("BACKLOG: needs a key, visible window"))
    func reportsFocus() async {
        let r = await DRenderedRig(content: .markdown, text: "cat dog"); defer { r.close() }
        let before = r.find.activations.count
        await r.focusPage()
        let ok = await dWait { r.find.activations.count > before && r.find.activations.last == .rendered }
        #expect(ok, "clause 8.1: expected paneDidBecomeActive(.rendered) after the page gained focus, got \(r.find.activations)")
    }

    // clear-clause: find-replace#1.4
    @Test("find-replace#1.4: focusPane gives the page keyboard focus")
    func focusPane() async {
        let r = await DRenderedRig(content: .markdown, text: "cat dog"); defer { r.close() }
        r.window.makeKeyAndOrderFront(nil)
        r.engine?.focusPane()
        let fr = r.window.firstResponder as? NSView
        #expect(fr === r.host.webView || fr?.isDescendant(of: r.host.webView) == true, "clause 1.4: expected the web view first responder, got \(String(describing: r.window.firstResponder))")
    }

    // clear-clause: find-replace#4.4
    @Test("find-replace#4.4: the current match is the first at or after the last selection made in the page, else the first")
    func insertionPoint() async {
        let r = await DRenderedRig(content: .markdown, text: "cat dog cat dog cat"); defer { r.close() }
        guard let engine = r.engine else { Issue.record("no engine"); return }
        let fresh = await engine.find(dSearch("cat"))
        #expect(fresh.count == 3 && fresh.current == 0, "clause 4.4: no selection yet expected \"1 of 3\", got \(fresh)")
        for (offset, expected) in [(5, 1), (19, 0), (9, 2)] {
            await r.caret(offset)
            let result = await engine.find(dSearch("cat"))
            #expect(result.current == expected && result.count == 3, "clause 4.4: caret at \(offset) expected current \(expected), got \(result)")
        }
    }

    // clear-clause: find-replace#4.6
    @Test("find-replace#4.6: the page's own message for an invalid pattern, with no matches")
    func invalidPattern() async {
        let r = await DRenderedRig(content: .markdown, text: "a( cat"); defer { r.close() }
        guard let engine = r.engine else { return }
        _ = await engine.find(dSearch("cat"))
        let bad = await engine.find(dSearch("a(", regex: true))
        #expect(bad.error == "Invalid regular expression: missing )" && bad.count == 0 && bad.current == -1, "clause 4.6: expected the page's error, count 0 and current -1, got \(bad)")
    }

    // clear-clause: find-replace#11.8
    @Test("find-replace#11.8: find(nil) ends the search, selectMatch moves the current match, selectedText reads the selection")
    func engineBasics() async {
        let r = await DRenderedRig(content: .markdown, text: "cat dog cat"); defer { r.close() }
        guard let engine = r.engine else { return }
        let found = await engine.find(dSearch("cat"))
        #expect(found.count == 2, "clause 11.8 premise: 2 matches, got \(found)")
        await engine.selectMatch(at: 1)
        let strongStart = await r.number("const c = CSS.highlights.get('find-current'); return c ? Array.from(c)[0].startOffset : -1")
        #expect(strongStart == 8, "clause 10.2: expected the strong highlight on the second match (offset 8), got \(String(describing: strongStart))")
        let none = await engine.find(nil)
        #expect(none == FindResult(), "clause 11.8: find(nil) expected an idle result, got \(none)")
        await r.js("""
            const t = document.querySelector('p').firstChild; const q = document.createRange();
            q.setStart(t, 4); q.setEnd(t, 7); const s = getSelection(); s.removeAllRanges(); s.addRange(q); return null
            """)
        let selected = await engine.selectedText()
        #expect(selected == "dog", "clause 7.1: expected \"dog\", got \(selected.debugDescription)")
    }

    // clear-clause: find-replace#11.5
    @Test("find-replace#11.5: Replace reaches the document straight away as regenerated Markdown")
    func replaceReachesDocument() async {
        let r = await DRenderedRig(content: .markdown, text: "a **cat**"); defer { r.close() }
        guard let engine = r.engine else { return }
        _ = await engine.find(dSearch("cat"))
        let result = await engine.replaceMatch(at: 0, with: "dog")
        #expect(result.count == 0 && result.current == -1, "clause 6.1: expected no matches left, got \(result)")
        let ok = await dWait(timeout: .milliseconds(500)) { !r.edits.texts.isEmpty }
        #expect(ok && r.edits.texts.last?.trimmingCharacters(in: .newlines) == "a **dog**", "clause 11.5: expected the document \"a **dog**\", got \(r.edits.texts)")
    }

    // clear-clause: find-replace#6.1
    @Test("find-replace#6.1: Replace keeps the same match index (a-b-a)")
    func replaceKeepsIndex() async {
        let r = await DRenderedRig(content: .markdown, text: "a-b-a"); defer { r.close() }
        guard let engine = r.engine else { return }
        let found = await engine.find(dSearch("a"))
        #expect(found.count == 2 && found.current == 0, "clause 6.1 premise: \"1 of 2\", got \(found)")
        let result = await engine.replaceMatch(at: 0, with: "x")
        #expect(result.count == 1 && result.current == 0, "clause 6.1: expected \"1 of 1\", got \(result)")
        let text = await r.documentText()
        #expect(text == "x-b-a", "clause 6.1: expected \"x-b-a\", got \(text.debugDescription)")
    }

    // clear-clause: find-replace#6.3
    @Test("find-replace#6.3: Replace All replaces every match and says how many")
    func replaceAll() async {
        let r = await DRenderedRig(content: .markdown, text: "cat cat cat"); defer { r.close() }
        guard let engine = r.engine else { return }
        _ = await engine.find(dSearch("cat"))
        let result = await engine.replaceAll(with: "dog")
        #expect(result.replaced == 3 && result.count == 0 && result.current == -1, "clause 6.3: expected replaced 3 and \"No matches\", got \(result)")
        let text = await r.documentText()
        #expect(text == "dog dog dog", "clause 6.3: expected \"dog dog dog\", got \(text.debugDescription)")
    }

    // clear-clause: find-replace#11.4
    @Test("find-replace#11.4: Replace All skips a match in an embedded HTML block")
    func replaceAllSkipsRaw() async {
        let r = await DRenderedRig(content: .markdown, text: "Hello there\n\n<div>Hello</div>\n"); defer { r.close() }
        guard let engine = r.engine else { return }
        _ = await engine.find(dSearch("Hello"))
        let result = await engine.replaceAll(with: "Bye")
        #expect(result.replaced == 1, "clause 11.4: expected \"Replaced 1 match\", got \(result)")
        let raw = await r.string("return document.querySelector('.md-raw').textContent")
        #expect(raw == "Hello", "clause 11.4: the embedded block must still say Hello, got \(String(describing: raw))")
    }

    // clear-clause: find-replace#11.6
    @Test("find-replace#11.6: an HTML page running its scripts is not edited")
    func scriptsRunning() async {
        let r = await DRenderedRig(content: .html(runsScripts: true), text: dHTMLSource(["cat and cat"])); defer { r.close() }
        guard let engine = r.engine else { return }
        let found = await engine.find(dSearch("cat"))
        #expect(found.count == 2, "clause 11.6 premise: 2 matches, got \(found)")
        let one = await engine.replaceMatch(at: 0, with: "dog")
        #expect(one.count == 2, "clause 11.6: Replace expected the result unchanged, got \(one)")
        let all = await engine.replaceAll(with: "dog")
        #expect(all.replaced == 0, "clause 11.6: Replace All expected 0 replaced, got \(all)")
        await r.wait(ms: 300)
        #expect(r.edits.texts.isEmpty, "clause 11.6: the source must not change, got \(r.edits.texts)")
        let text = await r.documentText()
        #expect(text == "cat and cat", "clause 11.6: the page must not change, got \(text.debugDescription)")
    }

    // clear-clause: find-replace#11.7
    @Test("find-replace#11.7: after Replace All the first match is current")
    func replaceAllFirstCurrent() async {
        let r = await DRenderedRig(content: .markdown, text: "a b a"); defer { r.close() }
        guard let engine = r.engine else { return }
        await r.js("const s = getSelection(); s.selectAllChildren(document.getElementById('editor')); s.collapseToEnd(); return null")
        _ = await engine.find(dSearch("a"))
        let result = await engine.replaceAll(with: "aa")
        #expect(result.count == 4 && result.current == 0 && result.replaced == 2, "clause 11.7: expected \"1 of 4\", got \(result)")
    }

    // clear-clause: find-replace#12.2
    @Test("find-replace#12.2: new source re-runs the active search and reaches the find bar through the coordinator")
    func contentChangeReports() async {
        let r = await DRenderedRig(content: .markdown, text: "cat dog cat dog cat"); defer { r.close() }
        guard let engine = r.engine else { return }
        _ = await engine.find(dSearch("cat"))
        await engine.selectMatch(at: 1)
        r.find.updates.removeAll()
        r.host.show("cat cat cat cat dog")
        await r.host.waitUntilShown()
        let ok = await dWait { !r.find.updates.isEmpty }
        #expect(ok && r.find.updates.last == FindResult(count: 4, current: 1), "clause 12.2: expected {count 4, current 1} reported, got \(r.find.updates)")
    }

    // clear-clause: find-replace#12.2
    @Test("find-replace#12.2: an HTML page showing new source reports the re-run search")
    func htmlContentChangeReports() async {
        let r = await DRenderedRig(content: .html(runsScripts: false), text: dHTMLSource(["cat dog cat"])); defer { r.close() }
        guard let engine = r.engine else { return }
        _ = await engine.find(dSearch("cat"))
        r.find.updates.removeAll()
        r.host.show(dHTMLSource(["cat cat cat"]))
        await r.host.waitUntilShown()
        let ok = await dWait { !r.find.updates.isEmpty }
        #expect(ok && r.find.updates.last?.count == 3 && r.find.updates.last?.current == 0, "clause 12.2: expected {count 3, current 0} reported, got \(r.find.updates)")
    }
}
