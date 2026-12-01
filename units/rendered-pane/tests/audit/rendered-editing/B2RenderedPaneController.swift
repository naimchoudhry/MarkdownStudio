import AppKit
import Foundation
import Testing
import RenderedPaneContract
import MarkdownEditingContract
import RenderedPane

// rendered-editing: the controller (commands, focus, formatting state), Requirement 3.8, 4 and 5's controller side.

private func b2Flatten(_ entries: [MenuEntry], prefix: String = "") -> [(String, MenuShortcut?, MenuAction)] {
    var out: [(String, MenuShortcut?, MenuAction)] = []
    for e in entries {
        switch e {
        case .item(let t, let s, let a): out.append((prefix + t, s, a))
        case .divider: break
        case .submenu(let t, let sub): out += b2Flatten(sub, prefix: prefix + t + " ▸ ")
        }
    }
    return out
}

@Suite("rendered-editing: controller, toolbar and Format menu")
@MainActor
struct B2ControllerTests {
    // MARK: 4.1

    // clear-clause: rendered-editing#4.1
    @Test("rendered-editing#4.1: the Format menu holds exactly the listed items and shortcuts, in order")
    func formatMenuItems() async throws {
        let cmd = MenuModifiers.command, shift = MenuModifiers.shift, opt = MenuModifiers.option
        let expected: [(String, MenuShortcut?)] = [
            ("Bold", MenuShortcut("b", cmd)), ("Italic", MenuShortcut("i", cmd)),
            ("Strikethrough", MenuShortcut("x", [cmd, shift])), ("Inline Code", MenuShortcut("c", [cmd, opt])),
            ("Link…", MenuShortcut("k", cmd)),
            ("Text Style ▸ Body", MenuShortcut("0", [cmd, opt])),
            ("Text Style ▸ Title 1", MenuShortcut("1", [cmd, opt])), ("Text Style ▸ Title 2", MenuShortcut("2", [cmd, opt])),
            ("Text Style ▸ Title 3", MenuShortcut("3", [cmd, opt])), ("Text Style ▸ Title 4", MenuShortcut("4", [cmd, opt])),
            ("Text Style ▸ Title 5", MenuShortcut("5", [cmd, opt])), ("Text Style ▸ Title 6", MenuShortcut("6", [cmd, opt])),
            ("Text Style ▸ Code Block", nil),
            ("Lists ▸ Bulleted List", MenuShortcut("7", [cmd, shift])),
            ("Lists ▸ Bullet Style: • Disc", nil), ("Lists ▸ Bullet Style: ◦ Circle", nil), ("Lists ▸ Bullet Style: ▪ Square", nil),
            ("Lists ▸ Numbered List", MenuShortcut("9", [cmd, shift])), ("Lists ▸ Checklist", MenuShortcut("l", [cmd, shift])),
            ("Lists ▸ Remove List", nil),
            ("Block Quote", MenuShortcut("'", cmd)), ("Horizontal Rule", nil), ("Clear Formatting", nil),
        ]
        let got = b2Flatten(RenderedPaneMenus.format).map { ($0.0, $0.1) }
        #expect(got.count == expected.count, "clause 4.1: expected \(expected.count) items, got \(got.count): \(got.map(\.0))")
        for (g, e) in zip(got, expected) {
            #expect(g.0 == e.0 && g.1 == e.1, "clause 4.1: expected \(e.0) \(String(describing: e.1)), got \(g.0) \(String(describing: g.1))")
        }
    }

    // clear-clause: rendered-editing#4.1
    @Test("rendered-editing#4.1: Format ▸ Text Style ▸ Title 3 shows ⌥⌘3 and runs Title 3")
    func title3Shortcut() async throws {
        let item = b2Flatten(RenderedPaneMenus.format).first { $0.0 == "Text Style ▸ Title 3" }
        #expect(item?.1 == MenuShortcut("3", [.command, .option]), "clause 4.1: expected ⌥⌘3, got \(String(describing: item?.1))")
        #expect(item?.2 == .command(.textStyle(.title3)), "clause 4.1: expected the Title 3 command, got \(String(describing: item?.2))")
    }

    // clear-clause: rendered-editing#4.1
    @Test("rendered-editing#4.1: the actions of the menu items match their titles (bullet styles, lists, quote, rule, clear, link)")
    func menuActions() async throws {
        let items = Dictionary(uniqueKeysWithValues: b2Flatten(RenderedPaneMenus.format).map { ($0.0, $0.2) })
        let expected: [String: MenuAction] = [
            "Bold": .command(.bold), "Italic": .command(.italic), "Strikethrough": .command(.strikethrough), "Inline Code": .command(.inlineCode),
            "Link…": .editLink, "Text Style ▸ Body": .command(.textStyle(.body)), "Text Style ▸ Code Block": .command(.textStyle(.codeBlock)),
            "Lists ▸ Bulleted List": .toggleBulletList, "Lists ▸ Bullet Style: • Disc": .command(.bullets(.disc)),
            "Lists ▸ Bullet Style: ◦ Circle": .command(.bullets(.circle)), "Lists ▸ Bullet Style: ▪ Square": .command(.bullets(.square)),
            "Lists ▸ Numbered List": .toggleNumberedList, "Lists ▸ Checklist": .command(.checklist), "Lists ▸ Remove List": .command(.removeList),
            "Block Quote": .command(.quote), "Horizontal Rule": .command(.horizontalRule), "Clear Formatting": .command(.clearFormatting),
        ]
        for (title, action) in expected {
            #expect(items[title] == action, "clause 4.1: \(title) expected \(action), got \(String(describing: items[title]))")
        }
    }

    // clear-clause: rendered-editing#4.1
    @Test("rendered-editing#4.1: the Format menu has dividers between its groups")
    func formatMenuDividers() async throws {
        let dividers = RenderedPaneMenus.format.filter { $0 == .divider }.count
        #expect(dividers >= 2, "clause 4.1: expected dividers between the groups, got \(dividers)")
        #expect(RenderedPaneMenus.format.first != .divider && RenderedPaneMenus.format.last != .divider, "clause 4.1: the menu must not start or end with a divider")
    }

    // clear-clause: rendered-editing#4.2
    @Test("rendered-editing#4.2: Format items are enabled only while the rendered pane has keyboard focus", .disabled("BACKLOG: needs a UI scenario test; enabling is done by app/ from FormattingState.focused"))
    func menuEnabling() async throws {
        // Scenario: put the insertion point in the Markdown pane: Format ▸ Bold is disabled and ⌘B does nothing; click in the
        // rendered pane: it is enabled; with two document windows, the command acts on the front window's pane.
    }

    // MARK: 3.2–3.7: the toolbar

    // clear-clause: rendered-editing#3.2
    @Test("rendered-editing#3.2: the toolbar is 36 points high, scrolls its editing controls, keeps the Outline menu at the right edge", .disabled("BACKLOG: needs a UI scenario test; the toolbar is a SwiftUI view with no model in the contract"))
    func toolbarLayout() async throws {}

    // clear-clause: rendered-editing#3.3
    @Test("rendered-editing#3.3: the leading accessory comes first followed by a separator, none without an accessory", .disabled("BACKLOG: needs a UI scenario test; RenderedPaneConfiguration.leadingAccessory is an AnyView"))
    func toolbarAccessory() async throws {}

    // clear-clause: rendered-editing#3.4
    @Test("rendered-editing#3.4: the toolbar's controls, order, icon-only buttons and help tags", .disabled("BACKLOG: needs a UI scenario test; the help tags and the order are not in the contract"))
    func toolbarControls() async throws {
        // Scenario: hover each button and read its help tag: "Bold (⌘B)", "Italic (⌘I)", "Strikethrough (⇧⌘X)", "Inline Code (⌥⌘C)",
        // "Clear Formatting", "Bulleted List (⇧⌘7) — click the arrow for bullet styles", "Numbered List (⇧⌘9)", "Checklist (⇧⌘L)",
        // "Block Quote (⌘')", "Code Block", "Link (⌘K)", "Horizontal Rule"; the pop-up's help is "Text style".
    }

    // clear-clause: rendered-editing#3.5
    @Test("rendered-editing#3.5: toggles show on while the formatting state has them", .disabled("BACKLOG: needs a UI scenario test; toggles are drawn by the toolbar view"))
    func toolbarToggles() async throws {}

    // clear-clause: rendered-editing#3.6
    @Test("rendered-editing#3.6: the Bulleted List arrow menu (styles, check mark, Remove List disabled outside a list)", .disabled("BACKLOG: needs a UI scenario test; the menu is part of the toolbar view"))
    func bulletMenu() async throws {}

    // clear-clause: rendered-editing#3.7
    @Test("rendered-editing#3.7: the Link popover (title, field, Remove Link, Cancel, Apply, trimming)", .disabled("BACKLOG: needs a UI scenario test; the popover is a SwiftUI view. Whether the address is trimmed by the view or by perform(.link) is not in the contract"))
    func linkPopover() async throws {}

    // MARK: 3.6 example through the controller

    // clear-clause: rendered-editing#3.6
    @Test("rendered-editing#3.6: inside \"* a\" choosing ▪ Square writes \"+ a\" and the state shows the bullet style")
    func squareFromCircle() async throws {
        let h = await B2Host.ready(text: "* a\n", withController: true)
        try await h.caret(after: "a")
        let circle = await b2Wait { h.controller!.formattingState.bulletStyle == .circle }
        #expect(circle, "clause 3.6: expected the state to show ◦ Circle inside \"* a\", got \(String(describing: h.controller!.formattingState.bulletStyle))")
        h.controller!.perform(.bullets(.square))
        _ = await b2Wait { h.written.last == "+ a\n" }
        #expect(h.written.last == "+ a\n", "clause 3.6: expected \"+ a\\n\", got \(h.written)")
    }

    // MARK: 3.8

    // clear-clause: rendered-editing#3.8
    @Test("rendered-editing#3.8: a command gives the pane focus and uses the selection it last had: Bold on 'word' gives \"a **word** b\"")
    func commandRestoresSelectionAndFocus() async throws {
        let h = await B2Host.ready(text: "a word b\n", withController: true)
        h.focusPane()
        try await h.select("word")
        await b2Sleep(100)
        // Focus moves elsewhere (a toolbar control or the source pane).
        let other = NSTextField(frame: CGRect(x: 0, y: 0, width: 100, height: 20))
        h.host.webView.superview?.addSubview(other)
        h.window.makeFirstResponder(other)
        try await h.js("getSelection().removeAllRanges(); document.activeElement && document.activeElement.blur();")
        h.controller!.perform(.bold)
        _ = await b2Wait { h.written.last == "a **word** b\n" }
        #expect(h.written.last == "a **word** b\n", "clause 3.8: expected \"a **word** b\\n\", got \(h.written)")
        let inPane = h.window.firstResponder === h.host.webView || (h.window.firstResponder as? NSView)?.isDescendant(of: h.host.webView) == true
        #expect(inPane, "clause 3.8: the pane must have keyboard focus after a command, first responder is \(String(describing: h.window.firstResponder))")
    }

    // clear-clause: rendered-editing#3.8
    @Test("rendered-editing#3.8: after a command the new formatting state is posted")
    func stateAfterCommand() async throws {
        let h = await B2Host.ready(text: "a word b\n", withController: true)
        try await h.select("word")
        h.focusPane()
        h.controller!.perform(.bold)
        let bold = await b2Wait { h.controller!.formattingState.bold }
        #expect(bold, "clause 3.8: expected formattingState.bold after Bold")
        h.controller!.perform(.bold)
        let off = await b2Wait { !h.controller!.formattingState.bold }
        #expect(off, "clause 3.8: expected formattingState.bold to go off after Bold again")
    }

    // MARK: 5 via the controller

    // clear-clause: rendered-editing#5.5
    @Test("rendered-editing#5.5: toggleBulletList on a paragraph makes a Disc list; in a bulleted list it removes the list")
    func toggleBulletList() async throws {
        let a = await B2Host.ready(text: "para\n", withController: true)
        try await a.caret(after: "para")
        a.controller!.toggleBulletList()
        _ = await b2Wait { a.written.last == "- para\n" }
        #expect(a.written.last == "- para\n", "clause 5.5: expected \"- para\\n\", got \(a.written)")
        let b = await B2Host.ready(text: "- a\n- b\n", withController: true)
        try await b.caret(after: "a")
        _ = await b2Wait { b.controller!.formattingState.list == .bullet }
        b.controller!.toggleBulletList()
        _ = await b2Wait { b.written.last == "a\n\n- b\n" }
        #expect(b.written.last == "a\n\n- b\n", "clause 5.5: expected \"a\\n\\n- b\\n\", got \(b.written)")
        let c = await B2Host.ready(text: "* a\n", withController: true)
        try await c.caret(after: "a")
        _ = await b2Wait { c.controller!.formattingState.list == .bullet }
        c.controller!.toggleBulletList()
        _ = await b2Wait { c.written.last == "a\n" }
        #expect(c.written.last == "a\n", "clause 5.5: expected \"a\\n\", got \(c.written)")
    }

    // clear-clause: rendered-editing#5.5
    @Test("rendered-editing#5.5: toggleBulletList in a numbered list makes it bulleted, never removes it")
    func toggleBulletOnNumbered() async throws {
        let h = await B2Host.ready(text: "1. a\n2. b\n", withController: true)
        try await h.caret(after: "a")
        _ = await b2Wait { h.controller!.formattingState.list == .ordered }
        h.controller!.toggleBulletList()
        _ = await b2Wait { !h.written.isEmpty }
        #expect(h.written.last?.hasPrefix("- a") == true, "clause 5.5: a numbered list must become bulleted, got \(h.written)")
    }

    // clear-clause: rendered-editing#5.6
    @Test("rendered-editing#5.6: toggleNumberedList: paragraph → \"1. para\"; bulleted → numbered; numbered item → removed")
    func toggleNumberedList() async throws {
        let a = await B2Host.ready(text: "para\n", withController: true)
        try await a.caret(after: "para")
        a.controller!.toggleNumberedList()
        _ = await b2Wait { a.written.last == "1. para\n" }
        #expect(a.written.last == "1. para\n", "clause 5.6: expected \"1. para\\n\", got \(a.written)")
        let b = await B2Host.ready(text: "- a\n- b\n", withController: true)
        try await b.caret(after: "a")
        _ = await b2Wait { b.controller!.formattingState.list == .bullet }
        b.controller!.toggleNumberedList()
        _ = await b2Wait { !b.written.isEmpty }
        #expect(b.written.last?.hasPrefix("1. a") == true, "clause 5.6: a bulleted list must become numbered, got \(b.written)")
        let c = await B2Host.ready(text: "1. a\n2. b\n", withController: true)
        try await c.caret(after: "a")
        _ = await b2Wait { c.controller!.formattingState.list == .ordered }
        c.controller!.toggleNumberedList()
        _ = await b2Wait { c.written.last == "a\n\n1. b\n" }
        #expect(c.written.last == "a\n\n1. b\n", "clause 5.6: expected \"a\\n\\n1. b\\n\", got \(c.written)")
    }

    // clear-clause: rendered-editing#5.1
    @Test("rendered-editing#5.1: each EditorCommand reaches the page (bold, italic, strikethrough, inline code, text style, quote, link, rule, clear)")
    func commandsReachPage() async throws {
        let cases: [(EditorCommand, String, String)] = [
            (.bold, "a word b\n", "a **word** b\n"), (.italic, "a word b\n", "a *word* b\n"), (.strikethrough, "a word b\n", "a ~~word~~ b\n"),
            (.inlineCode, "a word b\n", "a `word` b\n"), (.textStyle(.title2), "word\n", "## word\n"), (.quote, "word\n", "> word\n"),
            (.link("https://example.com"), "a word b\n", "a [word](https://example.com) b\n"), (.bullets(.circle), "word\n", "* word\n"),
            (.checklist, "word\n", "- [ ] word\n"), (.numberedList, "word\n", "1. word\n"), (.clearFormatting, "# word\n", "word\n"),
        ]
        for (command, text, expected) in cases {
            let h = await B2Host.ready(text: text, withController: true)
            try await h.select("word")
            h.controller!.perform(command)
            _ = await b2Wait { h.written.last == expected }
            #expect(h.written.last == expected, "clause 5.1: \(command) on \(text.debugDescription) expected \(expected.debugDescription), got \(h.written)")
        }
    }

    // clear-clause: rendered-editing#5.8
    @Test("rendered-editing#5.8: removeList turns the selected item into a paragraph")
    func removeListCommand() async throws {
        let h = await B2Host.ready(text: "- a\n- b\n", withController: true)
        try await h.caret(after: "b")
        h.controller!.perform(.removeList)
        _ = await b2Wait { h.written.last == "- a\n\nb\n" }
        #expect(h.written.last == "- a\n\nb\n", "clause 5.8: expected \"- a\\n\\nb\\n\", got \(h.written)")
    }

    // clear-clause: rendered-editing#5.11
    @Test("rendered-editing#5.11: horizontalRule command writes a rule after the block")
    func ruleCommand() async throws {
        let h = await B2Host.ready(text: "# Title\n\nnext\n", withController: true)
        try await h.caret(after: "Ti")
        h.controller!.perform(.horizontalRule)
        _ = await b2Wait { h.written.last == "# Title\n\n---\n\nnext\n" }
        #expect(h.written.last == "# Title\n\n---\n\nnext\n", "clause 5.11: expected the rule after the title, got \(h.written)")
    }

    // clear-clause: rendered-editing#5.13
    @Test("rendered-editing#5.13: while the pane is read-only every formatting command is ignored, with no focus or selection moved")
    func readOnlyIgnoresCommands() async throws {
        let h = await B2Host.ready(text: "plain\n", editable: false, withController: true)
        let before = try await h.string("return document.getElementById('editor').innerHTML;")
        let other = NSTextField(frame: CGRect(x: 0, y: 0, width: 100, height: 20))
        h.host.webView.superview?.addSubview(other)
        h.window.makeFirstResponder(other)
        let commands: [EditorCommand] = [.bold, .italic, .strikethrough, .inlineCode, .textStyle(.title1), .bullets(.disc), .numberedList, .checklist,
                                         .removeList, .quote, .link("https://x.y"), .horizontalRule, .clearFormatting]
        for c in commands { h.controller!.perform(c) }
        h.controller!.toggleBulletList()
        h.controller!.toggleNumberedList()
        await b2Sleep(300)
        let after = try await h.string("return document.getElementById('editor').innerHTML;")
        #expect(after == before, "clause 5.13: the read-only page changed")
        #expect(h.written.isEmpty, "clause 5.13: nothing may be written, got \(h.written)")
        #expect(h.window.firstResponder === other || (h.window.firstResponder as? NSText)?.delegate === other, "clause 5.13: an ignored command must not move the focus, first responder is \(String(describing: h.window.firstResponder))")
        let sel = try await h.bool("return getSelection().rangeCount === 0 || getSelection().isCollapsed;")
        #expect(sel, "clause 5.13: the selection must not move")
    }
}
