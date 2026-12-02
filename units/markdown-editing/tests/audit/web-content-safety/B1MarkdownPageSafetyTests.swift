import Foundation
import Testing
import WebKit
import MarkdownEditingContract
import MarkdownEditing

// web-content-safety, Requirements 1.2 and 3.4: the Markdown editor page and document content.

@MainActor
struct B1MarkdownPageSafetyTests {
    // clear-clause: web-content-safety#1.2
    @Test("web-content-safety#1.2: document content reaches the editor page only converted, escaped or sanitised")
    func documentContentIsNeutralised() async throws {
        let page = try await B1EditorPage()
        let markdown = """
        text <script>window.__b1ran = 1</script> and <img src=x onerror="window.__b1ran = 2"> and <b onclick="window.__b1ran = 3">b</b>

        <div onclick="window.__b1ran = 4">raw<script>window.__b1ran = 5</script><iframe src="about:blank"></iframe></div>

        <img src=x onerror=window.__b1ran=6>

        `<script>window.__b1ran = 7</script>`

        ```html
        <script>window.__b1ran = 8</script>
        ```
        """
        try await page.setMarkdown(markdown)
        // let any handlers that were wrongly kept have their chance to run
        _ = await b1WaitUntil(seconds: 0.5) { false }
        let ran = try await page.string("return String(window.__b1ran)")
        #expect(ran == "undefined", "clause 1.2: a script from the document ran in the editor page (window.__b1ran = \(ran))")
        let dangerous = try await page.string("""
        const bad = [];
        const ed = document.getElementById('editor');
        for (const e of ed.querySelectorAll('script, iframe, object, embed, style, link, meta, base, form')) bad.push(e.tagName);
        for (const e of ed.querySelectorAll('*')) for (const a of e.attributes) {
          if (a.name.toLowerCase().startsWith('on')) bad.push(e.tagName + '@' + a.name);
          if (/^\\s*javascript:/i.test(a.value)) bad.push(e.tagName + '@' + a.name + '=' + a.value);
        }
        return JSON.stringify(bad);
        """)
        #expect(dangerous == "[]", "clause 1.2: the editor holds elements or attributes from the document that can run script: \(dangerous)")
        let text = try await page.string("return document.getElementById('editor').textContent")
        #expect(text.contains("window.__b1ran = 1") && text.contains("window.__b1ran = 7") && text.contains("window.__b1ran = 8"), "clause 1.2: inline text, code spans and code blocks should show the document's text literally, got \(text.debugDescription)")
    }

    // clear-clause: web-content-safety#3.4
    @Test("web-content-safety#3.4: clicking or ⌘-clicking a javascript: link in the editable page runs nothing")
    func javascriptLinkDoesNotRun() async throws {
        let page = try await B1EditorPage()
        try await page.setMarkdown("[x](javascript:window.__b1ran=1)")
        let href = try await page.string("return document.querySelector('#editor a').getAttribute('href')")
        #expect(href.lowercased().hasPrefix("javascript:") || href.isEmpty, "clause 3.4: unexpected href \(href.debugDescription)")
        _ = try await page.webView.b1Call("""
        const a = document.querySelector('#editor a');
        a.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, view: window }));
        a.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, view: window, metaKey: true }));
        a.dispatchEvent(new MouseEvent('mousedown', { bubbles: true, cancelable: true, view: window, metaKey: true }));
        a.dispatchEvent(new MouseEvent('mouseup', { bubbles: true, cancelable: true, view: window, metaKey: true }));
        """)
        _ = await b1WaitUntil(seconds: 0.5) { false }
        let ran = try await page.string("return String(window.__b1ran)")
        #expect(ran == "undefined", "clause 3.4: the javascript: link ran its script in the app's page (window.__b1ran = \(ran))")
    }

    // clear-clause: web-content-safety#3.4
    @Test("web-content-safety#3.4: clicking or ⌘-clicking a javascript: link in the read-only page runs nothing")
    func javascriptLinkDoesNotRunReadOnly() async throws {
        let page = try await B1EditorPage()
        try await page.webView.b1Call("\(MarkdownEditorScriptAPI.setEditable)(false)")
        try await page.setMarkdown("[x](javascript:document.title='ran')")
        let titleBefore = try await page.string("return document.title")
        _ = try await page.webView.b1Call("""
        const a = document.querySelector('#editor a');
        if (!a) throw new Error('no link');
        a.click();
        a.dispatchEvent(new MouseEvent('click', { bubbles: true, cancelable: true, view: window, metaKey: true }));
        for (const type of ['mousedown', 'mouseup', 'click']) {
          a.dispatchEvent(new MouseEvent(type, { bubbles: true, cancelable: true, view: window, metaKey: true, button: 0 }));
        }
        """)
        _ = await b1WaitUntil(seconds: 0.8) { false }
        let title = try await page.string("return document.title")
        #expect(title == titleBefore, "clause 3.4: the read-only page's title should still be \(titleBefore.debugDescription), but the javascript: link ran: \(title.debugDescription)")
    }

    // clear-clause: web-content-safety#3.4
    @Test("web-content-safety#3.4: clicking places the insertion point; ⌘-clicking does nothing", .disabled("BACKLOG: needs a UI scenario test (real mouse events and the rendered pane's openLink handling)"))
    func javascriptLinkScenario() {}
}
