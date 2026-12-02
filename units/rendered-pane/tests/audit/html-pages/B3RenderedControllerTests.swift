import AppKit
import Foundation
import Testing
import WebKit
import HTMLEditingContract
import RenderedPaneContract
import RenderedPane

// The controller (`EditorControlling`) driving an HTML page's host: html-pages Requirement 5 as the toolbar and
// the Format menu reach it.

@MainActor
@Suite("RenderedPaneAudit html-pages formatting through the controller")
struct B3RenderedControllerTests {

    private func run(_ source: String, node: Int = 0, from: Int = 0, to: Int = 0, _ act: (any EditorControlling) -> Void) async throws -> String? {
        let h = B3Host(text: source)
        defer { h.tearDown() }
        await h.open(source)
        try await h.select(node: node, from: from, to: to)
        act(h.controller)
        return await h.nextChange()
    }

    // clear-clause: html-pages#5.2
    @Test("html-pages#5.2: Bold and Title 2 from the controller write HTML")
    func controllerBoldAndTitle() async throws {
        let bold = try await run("<p>a word b</p>", from: 2, to: 6) { $0.perform(.bold) }
        #expect(bold == "<p>a <b>word</b> b</p>", "clause 5.2: expected \"<p>a <b>word</b> b</p>\", got \(String(describing: bold))")
        let title = try await run("<p>Title</p>", from: 2, to: 2) { $0.perform(.textStyle(.title2)) }
        #expect(title == "<h2>Title</h2>", "clause 5.2: expected \"<h2>Title</h2>\", got \(String(describing: title))")
    }

    // clear-clause: html-pages#5.3
    @Test("html-pages#5.3: Block Quote from the controller quotes the block")
    func controllerQuote() async throws {
        let result = try await run("<p>x</p>") { $0.perform(.quote) }
        #expect(result == "<blockquote>x</blockquote>", "clause 5.3: expected \"<blockquote>x</blockquote>\", got \(String(describing: result))")
    }

    // clear-clause: html-pages#5.4
    @Test("html-pages#5.4: Numbered List and any bullet style write plain lists")
    func controllerLists() async throws {
        let numbered = try await run("<p>x</p>") { $0.perform(.numberedList) }
        #expect(numbered == "<ol><li>x</li></ol>", "clause 5.4: expected \"<ol><li>x</li></ol>\", got \(String(describing: numbered))")
        let circle = try await run("<p>x</p>") { $0.perform(.bullets(.circle)) }
        #expect(circle == "<ul><li>x</li></ul>", "clause 5.4: expected \"<ul><li>x</li></ul>\", got \(String(describing: circle))")
        let toggled = try await run("<p>x</p>") { $0.toggleBulletList() }
        #expect(toggled == "<ul><li>x</li></ul>", "clause 5.4: expected \"<ul><li>x</li></ul>\" from Bulleted List, got \(String(describing: toggled))")
        let removed = try await run("<ul><li>x</li></ul>") { $0.perform(.removeList) }
        #expect(removed != nil && removed?.contains("<li") == false, "clause 5.4: expected the list removed, got \(String(describing: removed))")
    }

    // clear-clause: html-pages#5.4
    @Test("html-pages#5.4: Checklist from the controller changes nothing")
    func controllerChecklistDoesNothing() async throws {
        let h = B3Host(text: "<p>x</p>")
        defer { h.tearDown() }
        await h.open("<p>x</p>")
        try await h.select(node: 0, from: 0, to: 0)
        h.controller.perform(.checklist)
        try await Task.sleep(for: .milliseconds(450))
        #expect(h.log.changes.isEmpty, "clause 5.4: expected no write for Checklist, got \(h.log.texts)")
        let html = try await h.string("return document.body.innerHTML;", page: true)
        #expect(html == "<p>x</p>", "clause 5.4: expected the page unchanged, got \(html.debugDescription)")
    }

    // clear-clause: html-pages#5.5
    @Test("html-pages#5.5: Horizontal Rule from the controller goes at the insertion point")
    func controllerRule() async throws {
        let result = try await run("<p>ab</p>", from: 1, to: 1) { $0.perform(.horizontalRule) }
        #expect(result == "<p>a</p>\n<hr>\n<p>b</p>", "clause 5.5: expected \"<p>a</p>\\n<hr>\\n<p>b</p>\", got \(String(describing: result))")
    }

    // clear-clause: html-pages#5.6
    @Test("html-pages#5.6: outline commands are ignored on an HTML page")
    func controllerOutlineIgnored() async throws {
        let h = B3Host(text: "<h1>One</h1><p>a</p><h2>Two</h2>")
        defer { h.tearDown() }
        await h.open("<h1>One</h1><p>a</p><h2>Two</h2>")
        let before = try await h.string("return document.body.innerHTML;", page: true)
        for choice in OutlineChoice.allCases { h.controller.perform(.outline(choice)) }
        h.controller.perform(.collapseAllSections)
        try await Task.sleep(for: .milliseconds(450))
        let after = try await h.string("return document.body.innerHTML;", page: true)
        let hidden = try await h.int("return Array.from(document.body.querySelectorAll('*')).filter(e => getComputedStyle(e).display === 'none').length;", page: true)
        #expect(after == before && hidden == 0, "clause 5.6: expected the page unchanged and nothing hidden, got \(after.debugDescription), \(hidden) hidden")
        #expect(h.log.changes.isEmpty, "clause 5.6: expected no write, got \(h.log.texts)")
        #expect(h.controller.formattingState.outline == .everything, "clause 5.6/5.7: expected outline state to stay at everything")
    }

    // clear-clause: html-pages#5.7
    @Test("html-pages#5.7: the insertion point in an <ol> item gives an ordered list, no task, outline 0")
    func controllerStateOrdered() async throws {
        let source = "<ol><li>x</li></ol>"
        let h = B3Host(text: source)
        defer { h.tearDown() }
        await h.open(source)
        h.window.makeKeyAndOrderFront(nil)
        try await h.select(node: 0, from: 0, to: 0)
        let got = await h.wait { h.controller.formattingState.list == .ordered }
        let s = h.controller.formattingState
        #expect(got, "clause 5.7: expected list ordered, got \(s)")
        #expect(s.task == false && s.outline == .everything, "clause 5.7: expected task false and outline 0, got \(s)")
    }

    // clear-clause: html-pages#5.7
    @Test("html-pages#5.7: a bulleted list reports the disc style and never a check box")
    func controllerStateBulleted() async throws {
        let source = "<ul><li><input type=\"checkbox\">x</li></ul>"
        let h = B3Host(text: source)
        defer { h.tearDown() }
        await h.open(source)
        try await h.select(node: 0, from: 0, to: 0)
        let got = await h.wait { h.controller.formattingState.list == .bullet }
        let s = h.controller.formattingState
        #expect(got, "clause 5.7: expected a bulleted list, got \(s)")
        #expect(s.bulletStyle == .disc && s.task == false, "clause 5.7: expected disc and no task, got \(s)")
    }

    // clear-clause: html-pages#3.1
    @Test("html-pages#3.1: the toolbar's Run Scripts button and its help texts",
          .disabled("BACKLOG: needs a UI scenario test (toolbar views have no model in the contract)"))
    func runScriptsButtonHelp() {
        // Scenario: open an HTML window; hover the right-edge icon-only "Run Scripts" button: help is "Run the page's
        // scripts, as a browser would. Editing here is paused while they run."; click it: help is "The page's scripts are
        // running, and it can't be edited here. Click to stop them and edit the page."; no Outline menu is shown.
    }

    // clear-clause: html-pages#5.1
    @Test("html-pages#5.1: the HTML toolbar has a plain Bulleted List toggle, no bullet menu and no Checklist button",
          .disabled("BACKLOG: needs a UI scenario test (toolbar views have no model in the contract)"))
    func htmlToolbarControls() {
        // Scenario: open an HTML window; the toolbar offers Bulleted List (help "Bulleted List (⇧⌘7)") as a plain
        // toggle, no bullet-style menu, no Checklist button, and Run Scripts in place of the Outline menu.
    }

    // clear-clause: html-pages#3.2
    @Test("html-pages#3.2: the toolbar's formatting controls are disabled while scripts run",
          .disabled("BACKLOG: needs a UI scenario test (toolbar enabled state has no model in the contract)"))
    func formattingDisabledWhileRunning() {
        // Scenario: turn Run Scripts on; every formatting control and the Format menu are disabled; turn it off; enabled.
    }

    // clear-clause: html-pages#6.1
    @Test("html-pages#6.1: the source pane of an HTML document is named \"HTML\"",
          .disabled("BACKLOG: needs a UI scenario test (owned by document-window and find-replace evidence)"))
    func htmlPaneNamed() {
        // Scenario: View ▸ Show or Hide HTML Pane (⌃⌘M) in an HTML window; header, button help, Align items, find bar say HTML.
    }
}
