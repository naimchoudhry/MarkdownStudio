import AppKit
import Foundation
import Testing
import FindReplaceContract
import LinkedScrollingContract
import RenderedPaneContract
import MarkdownEditingContract
import RenderedPane
import WebKit
import LocalFilesContract

// rendered-editing: what the Rendered_Pane (the editor host) does around the page: Requirements 1, 2, 9, 10.

@Suite("rendered-editing: the rendered pane host")
@MainActor
struct B2HostTests {
    // clear-clause: rendered-editing#1.1
    @Test("rendered-editing#1.1: the pane loads the page and shows \"# Hello\\n\\nSome **bold** text.\" at the window's zoom")
    func opensAndShows() async throws {
        let h = await B2Host.ready(text: "# Hello\n\nSome **bold** text.", zoom: 1.25)
        let s = try await h.string("""
            return JSON.stringify({ h1: document.querySelector('#editor h1')?.textContent, strong: document.querySelector('#editor p strong, #editor p b')?.textContent,
              editable: document.getElementById('editor').isContentEditable });
            """)
        let o = try JSONSerialization.jsonObject(with: Data(s.utf8)) as! [String: Any]
        #expect(o["h1"] as? String == "Hello" && o["strong"] as? String == "bold" && o["editable"] as? Bool == true,
                "clause 1.1: expected a Title 1 'Hello', bold 'bold', editable; got \(s)")
        #expect(h.host.webView.pageZoom == 1.25, "clause 1.1: expected pageZoom 1.25, got \(h.host.webView.pageZoom)")
        #expect(h.written.isEmpty, "clause 1.1: showing the document must not write it, got \(h.written)")
    }

    // clear-clause: rendered-editing#1.1
    @Test("rendered-editing#1.1: text given before the page has loaded isn't lost, and the last text wins")
    func textBeforeLoad() async throws {
        let h = B2Host(text: nil, show: false)
        h.host.show("first")
        h.host.show("# Early\n\nlast text")
        await h.host.waitUntilShown()
        let s = try await h.string("return document.getElementById('editor').innerText;")
        #expect(s.contains("Early") && s.contains("last text") && !s.contains("first"), "clause 1.1: expected the last text, got \(s.debugDescription)")
    }

    // clear-clause: rendered-editing#1.1
    @Test("rendered-editing#1.1: setZoom changes the page zoom")
    func zoomChanges() async throws {
        let h = await B2Host.ready(text: "x", zoom: 1)
        h.host.setZoom(1.5)
        #expect(h.host.webView.pageZoom == 1.5, "clause 1.1: expected pageZoom 1.5, got \(h.host.webView.pageZoom)")
    }

    // clear-clause: rendered-editing#1.3
    @Test("rendered-editing#1.3: new text from outside shows at once and keeps the scroll position")
    func outsideChangeKeepsScroll() async throws {
        let long = (0..<200).map { "line \($0)" }.joined(separator: "\n\n")
        let h = await B2Host.ready(text: long)
        try await h.js("window.scrollTo(0, 800);")
        await b2Sleep(50)
        let before = try await h.double("return window.scrollY;")
        h.host.show(long.replacingOccurrences(of: "line 150", with: "line one-fifty"))
        await h.host.waitUntilShown()
        let after = try await h.double("return window.scrollY;")
        let text = try await h.string("return document.getElementById('editor').innerText;")
        #expect(text.contains("one-fifty"), "clause 1.3: the new text must show at once")
        #expect(before > 500 && abs(after - before) <= 1, "clause 1.3: expected the scroll to stay at \(before), got \(after)")
    }

    // clear-clause: rendered-editing#1.3
    @Test("rendered-editing#1.3: an edit in the pane not yet written is discarded when the text changes from outside")
    func pendingEditDiscarded() async throws {
        let h = await B2Host.ready(text: "abc\n")
        try await h.caret(after: "abc")
        try await h.type("X")
        h.host.show("from outside\n")
        await h.host.waitUntilShown()
        await b2Sleep(400)
        let text = try await h.string("return document.getElementById('editor').innerText.trim();")
        #expect(text == "from outside", "clause 1.3: expected the outside text, got \(text.debugDescription)")
        #expect(h.written.isEmpty, "clause 1.3: the discarded edit must never be written, got \(h.written)")
    }

    // clear-clause: rendered-editing#1.4
    @Test("rendered-editing#1.4: typing x after a writes \"ax\\n\"; showing that text again doesn't reload the page or move the insertion point")
    func ownWriteNotShownAgain() async throws {
        let h = await B2Host.ready(text: "a\n")
        try await h.js("window.__b2marker = 'same page';")
        try await h.caret(after: "a")
        try await h.type("x")
        _ = await b2Wait { !h.written.isEmpty }
        #expect(h.written == ["ax\n"], "clause 1.4: expected one write \"ax\\n\", got \(h.written)")
        h.host.show("ax\n")
        await h.host.waitUntilShown()
        let s = try await h.string("""
            const sel = getSelection();
            return JSON.stringify({ marker: window.__b2marker, caretAfterX: sel.isCollapsed && sel.anchorNode && sel.anchorNode.data === 'ax' && sel.anchorOffset === 2 });
            """)
        #expect(s.contains("same page") && s.contains("\"caretAfterX\":true"), "clause 1.4: the page must not be shown again and the insertion point must stay after x; got \(s)")
    }

    // clear-clause: rendered-editing#1.4
    @Test("rendered-editing#1.4: typing does not re-render the page, and undo history stays")
    func typingDoesNotRerender() async throws {
        let h = await B2Host.ready(text: "a\n")
        try await h.js("window.__b2marker = 'same page';")
        try await h.caret(after: "a")
        for ch in "bcd" { try await h.type(String(ch)); await b2Sleep(30) }
        _ = await b2Wait { h.written.last == "abcd\n" }
        h.host.show(h.written.last ?? "")
        await h.host.waitUntilShown()
        let marker = try await h.string("return window.__b2marker ?? 'gone';")
        #expect(marker == "same page", "clause 1.4: the pane re-rendered while the user was typing")
        let undone = try await h.bool("return document.execCommand('undo');")
        #expect(undone, "clause 1.4: the page's undo history must still be there")
    }

    // clear-clause: rendered-editing#1.5
    @Test("rendered-editing#1.5: new text while the pane has no focus tells linked scrolling it reloaded, once")
    func reloadTellsScrollWithoutFocus() async throws {
        let h = await B2Host.ready(text: "a\n", withScroll: true)
        let base = h.scroll!.reloads
        h.host.show("b\n")
        await h.host.waitUntilShown()
        await b2Sleep(100)
        #expect(h.scroll!.reloads - base == 1, "clause 1.5: expected renderedPaneDidReload() once, got \(h.scroll!.reloads - base)")
    }

    // clear-clause: rendered-editing#1.5
    @Test("rendered-editing#1.5: new text while the pane has keyboard focus doesn't tell linked scrolling", .disabled("BACKLOG: needs a key, visible window"))
    func reloadWithFocusSilent() async throws {
        let h = await B2Host.ready(text: "a\n", withScroll: true)
        h.focusPane()
        try await h.js("document.getElementById('editor').focus();")
        await b2Sleep(50)
        let base = h.scroll!.reloads
        h.host.show("b\n")
        await h.host.waitUntilShown()
        await b2Sleep(100)
        #expect(h.scroll!.reloads == base, "clause 1.5: with focus, renderedPaneDidReload() must not be called; calls \(h.scroll!.reloads - base)")
    }

    // clear-clause: rendered-editing#1.5
    @Test("rendered-editing#1.5: text the pane wrote itself never tells linked scrolling it reloaded")
    func ownWriteSilent() async throws {
        let h = await B2Host.ready(text: "a\n", withScroll: true)
        let base = h.scroll!.reloads
        try await h.caret(after: "a")
        try await h.type("x")
        _ = await b2Wait { !h.written.isEmpty }
        h.host.show(h.written.last ?? "")
        await h.host.waitUntilShown()
        await b2Sleep(100)
        #expect(h.scroll!.reloads == base, "clause 1.5: a text the pane wrote must not count as a reload; calls \(h.scroll!.reloads - base)")
    }

    // clear-clause: rendered-editing#2.2
    @Test("rendered-editing#2.2: making a selection, or typing a character and deleting it within 120 ms, writes nothing")
    func unchangedWritesNothing() async throws {
        let h = await B2Host.ready(text: "hello\n")
        try await h.select("ell")
        await b2Sleep(300)
        #expect(h.written.isEmpty, "clause 2.2: a selection must not write, got \(h.written)")
        try await h.caret(after: "hello")
        try await h.type("Q")
        try await h.js("document.execCommand('delete');")
        await b2Sleep(400)
        #expect(h.written.isEmpty, "clause 2.2: typing and deleting within 120 ms must write nothing, got \(h.written)")
    }

    // clear-clause: rendered-editing#2.2
    @Test("rendered-editing#2.2: Markdown equal to the text already shown never reaches the document (generated edits)")
    func noUnchangedWrites() async throws {
        let seed = b2Seed()
        var rng = B2SplitMix64(seed: seed)
        let h = await B2Host.ready(text: "one\n\ntwo\n")
        for round in 0..<100 {
            let before = h.written.count
            try await h.caret(after: Bool.random(using: &rng) ? "one" : "two")
            if Bool.random(using: &rng) { try await h.type("Z"); try await h.js("document.execCommand('delete');") }
            await b2Sleep(2)
            if round % 25 == 24 { await b2Sleep(300) }
            #expect(h.written.count == before, "clause 2.2: an unchanged text was written: \(h.written.suffix(from: before)) (seed \(seed), round \(round))")
        }
    }

    // clear-clause: rendered-editing#1.2
    @Test("rendered-editing#1.2: an empty document is shown and nothing is written until the user types")
    func emptyWritesNothing() async throws {
        let h = await B2Host.ready(text: "")
        await b2Sleep(300)
        #expect(h.written.isEmpty, "clause 1.2: nothing may be written for an empty document, got \(h.written)")
        try await h.js("document.getElementById('editor').focus(); getSelection().collapse(document.getElementById('editor').firstElementChild, 0);")
        try await h.type("x")
        _ = await b2Wait { !h.written.isEmpty }
        #expect(h.written == ["x\n"], "clause 1.2: expected \"x\\n\", got \(h.written)")
    }

    // MARK: 9

    // clear-clause: rendered-editing#9.1
    @Test("rendered-editing#9.1: a read-only pane isn't editable, has disabled check boxes and never writes")
    func readOnlyHost() async throws {
        let h = await B2Host.ready(text: "# G\n\n- [x] done\n", editable: false)
        let s = try await h.string("""
            const e = document.getElementById('editor'), b = e.querySelector('input[type=checkbox]');
            b.click(); document.execCommand('insertText', false, 'Q');
            return JSON.stringify({ editable: e.isContentEditable, disabled: b.disabled, checked: b.checked });
            """)
        await b2Sleep(300)
        #expect(s == "{\"editable\":false,\"disabled\":true,\"checked\":true}", "clause 9.1: expected not editable, disabled, ticked; got \(s)")
        #expect(h.written.isEmpty, "clause 9.1: a read-only pane never writes, got \(h.written)")
    }

    // clear-clause: rendered-editing#9.1
    @Test("rendered-editing#9.1: a read-only pane shows each new text from the top and never writes")
    func readOnlyStartsAtTop() async throws {
        let long = (0..<200).map { "line \($0)" }.joined(separator: "\n\n")
        let h = await B2Host.ready(text: long, editable: false)
        try await h.js("window.scrollTo(0, 1500);")
        await b2Sleep(50)
        h.host.show(long + "\n\nmore")
        await h.host.waitUntilShown()
        let y = try await h.double("return window.scrollY;")
        #expect(y == 0, "clause 9.1: expected the top of the page, scrollY is \(y)")
        #expect(h.written.isEmpty, "clause 9.1: never writes, got \(h.written)")
    }

    // clear-clause: rendered-editing#9.1
    @Test("rendered-editing#9.1: Help and Version History views are made by makeReadOnlyView", .disabled("BACKLOG: needs a UI scenario test; makeReadOnlyView returns an opaque AnyView, so the evidence drives the same page through makeEditorHost(isEditable: false)"))
    func readOnlyViewScenario() async throws {
        // Scenario: open Help; the guide page shows "- [x] done" as a ticked, disabled box; clicking it changes nothing;
        // typing does nothing; the text starts at the top each time it changes.
    }

    // clear-clause: rendered-editing#9.2
    @Test("rendered-editing#9.2: a clicked https link in a read-only view is handed to the opener as .system, never navigated to")
    func readOnlyLinkDecision() async throws {
        let files = B2NoFiles()
        let nav = RenderedNavigation(url: URL(string: "https://example.com"), frame: .main, isLinkActivation: true)
        let d = RenderedPaneUnit.navigationDecision(for: nav, in: .markdown, baseURL: "", isLoadingPage: false, localFiles: files)
        #expect(d == .cancelAndOpen(.system(URL(string: "https://example.com")!)), "clause 9.2: expected cancelAndOpen(.system(https://example.com)), got \(d)")
        let mail = RenderedNavigation(url: URL(string: "mailto:a@b.co"), frame: .main, isLinkActivation: true)
        let m = RenderedPaneUnit.navigationDecision(for: mail, in: .markdown, baseURL: "", isLoadingPage: false, localFiles: files)
        #expect(m == .cancelAndOpen(.system(URL(string: "mailto:a@b.co")!)), "clause 9.2: expected cancelAndOpen(.system(mailto:a@b.co)), got \(m)")
        let hosts = RenderedNavigation(url: URL(string: "file:///etc/hosts"), frame: .main, isLinkActivation: true)
        let h = RenderedPaneUnit.navigationDecision(for: hosts, in: .markdown, baseURL: "", isLoadingPage: false, localFiles: files)
        #expect(h == .cancel, "clause 9.2: a link to file:///etc/hosts must do nothing, got \(h)")
    }

    // MARK: 6.4

    // clear-clause: rendered-editing#6.4
    @Test("rendered-editing#6.4: the pane opens http, https and mailto addresses of an openLink message")
    func linkToOpenAllowed() async throws {
        for url in ["https://example.com/docs", "http://example.org/x?y=1", "mailto:a@b.co"] {
            let got = RenderedPaneUnit.linkToOpen(fromMessage: url)
            #expect(got == URL(string: url), "clause 6.4: expected \(url) to be opened, got \(String(describing: got))")
        }
    }

    // clear-clause: rendered-editing#6.4
    @Test("rendered-editing#6.4: other addresses are never opened")
    func linkToOpenRefused() async throws {
        for url in ["javascript:alert(1)", "file:///etc/passwd", "ftp://example.com", "localfile://file/x", "data:text/html,hi", "", "not a url", "tel:123", "x-apple.systempreferences:"] {
            let got = RenderedPaneUnit.linkToOpen(fromMessage: url)
            #expect(got == nil, "clause 6.4: \(url.debugDescription) must not be opened, got \(String(describing: got))")
        }
    }

    // MARK: 10

    // clear-clause: rendered-editing#10.1
    @Test("rendered-editing#10.1: the pane registers with its own window's find bar (.rendered) and linked scrolling (.rendered), and no other")
    func registersWithOwnWindow() async throws {
        let a = await B2Host.ready(text: "a", withFind: true, withScroll: true)
        let b = await B2Host.ready(text: "b", withFind: true, withScroll: true)
        #expect(a.find!.registered == [.rendered], "clause 10.1: window A's find bar expected [.rendered], got \(a.find!.registered)")
        #expect(b.find!.registered == [.rendered], "clause 10.1: window B's find bar expected [.rendered], got \(b.find!.registered)")
        #expect(a.scroll!.registered == [.rendered], "clause 10.1: window A's scrolling expected [.rendered], got \(a.scroll!.registered)")
        #expect(b.scroll!.registered == [.rendered], "clause 10.1: window B's scrolling expected [.rendered], got \(b.scroll!.registered)")
    }

    // clear-clause: rendered-editing#10.2
    @Test("rendered-editing#10.2: gaining focus tells the find bar and publishes FormattingState.focused", .disabled("BACKLOG: needs a key, visible window"))
    func focusReported() async throws {
        let h = await B2Host.ready(text: "word\n", withController: true, withFind: true)
        #expect(h.controller!.formattingState.focused == false, "clause 10.2: not focused before the user clicks in")
        h.focusPane()
        try await h.js("document.getElementById('editor').focus();")
        let told = await b2Wait { h.find!.active.contains(.rendered) }
        #expect(told, "clause 10.2: expected paneDidBecomeActive(.rendered), got \(h.find!.active)")
        let published = await b2Wait { h.controller!.formattingState.focused }
        #expect(published, "clause 10.2: expected FormattingState.focused to become true")
    }

    // clear-clause: rendered-editing#10.2
    @Test("rendered-editing#10.2: a read-only pane never reports focus")
    func readOnlyNeverFocused() async throws {
        let h = await B2Host.ready(text: "word\n", editable: false, withController: true, withFind: true)
        h.focusPane()
        try await h.js("document.getElementById('editor').focus();")
        await b2Sleep(300)
        #expect(h.controller!.formattingState.focused == false, "clause 10.2: a read-only pane must not publish focus")
        #expect(!h.find!.active.contains(.rendered), "clause 10.2: a read-only pane must not tell the find bar it is active, got \(h.find!.active)")
    }
}

/// A local-file server that serves nothing, for navigation decisions.
@MainActor
final class B2NoFiles: LocalFileServing {
    func baseURL(forDocument document: URL?) -> String { "" }
    func fileURL(for url: URL) -> URL? { nil }
    func load(_ url: URL) -> LocalFileLoadResult { .notLocalFile }
    func makeSchemeHandler(onBlocked: @escaping @MainActor () -> Void) -> any WKURLSchemeHandler { fatalError("not used") }
}
