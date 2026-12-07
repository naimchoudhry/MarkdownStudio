import Foundation
import Testing
import MarkdownEditingContract
import MarkdownEditing

// rendered-editing#1.9: the front matter panel.

@Suite("rendered-editing: the front matter panel (editor page)")
@MainActor
struct B2FrontMatterTests {
    private static let panel = "document.querySelector('#editor .md-front-matter')"
    private static let kindAdd = "---\nkind: add\nticket: MS-1\n---\nWhy\n"

    /// A JSON object about the panel, or nil when the page has none.
    private func info(_ page: B2EditorPage) async throws -> [String: Any]? {
        let s = try await page.string("""
            const p = \(Self.panel);
            if (!p) return 'null';
            const cs = getComputedStyle(p), r = p.getBoundingClientRect();
            const dts = [...p.querySelectorAll('dt')], dds = [...p.querySelectorAll('dd')];
            const textWidth = el => { const g = document.createRange(); g.selectNodeContents(el); return g.getBoundingClientRect().width; };
            const rect = el => { const b = el.getBoundingClientRect(); return { left: b.left, right: b.right, top: b.top, bottom: b.bottom, width: b.width, height: b.height }; };
            const para = document.querySelector('#editor p');
            return JSON.stringify({
              display: cs.display, visibility: cs.visibility, hidden: p.classList.contains('md-hidden'),
              borderTop: cs.borderTopWidth + ' ' + cs.borderTopStyle + ' ' + cs.borderTopColor,
              borderRight: cs.borderRightWidth + ' ' + cs.borderRightStyle + ' ' + cs.borderRightColor,
              borderBottom: cs.borderBottomWidth + ' ' + cs.borderBottomStyle + ' ' + cs.borderBottomColor,
              borderLeft: cs.borderLeftWidth + ' ' + cs.borderLeftStyle + ' ' + cs.borderLeftColor,
              radius: [cs.borderTopLeftRadius, cs.borderTopRightRadius, cs.borderBottomRightRadius, cs.borderBottomLeftRadius],
              padding: [cs.paddingTop, cs.paddingRight, cs.paddingBottom, cs.paddingLeft],
              fontSize: cs.fontSize, lineHeight: cs.lineHeight, editableAttr: p.getAttribute('contenteditable'), isContentEditable: p.isContentEditable,
              rect: rect(p), editorRect: rect(document.getElementById('editor')), paragraph: para ? rect(para) : null,
              headings: document.querySelectorAll('#editor h1, #editor h2, #editor h3, #editor h4, #editor h5, #editor h6, #editor hr').length,
              first: document.getElementById('editor').firstElementChild === p,
              dts: dts.map(e => ({ text: e.textContent, color: getComputedStyle(e).color, rect: rect(e), textWidth: textWidth(e) })),
              dds: dds.map(e => { const c = getComputedStyle(e); return { text: e.textContent, color: c.color, family: c.fontFamily, size: c.fontSize, whiteSpace: c.whiteSpace, rect: rect(e) }; })
            });
            """)
        if s == "null" { return nil }
        return try JSONSerialization.jsonObject(with: Data(s.utf8)) as? [String: Any]
    }

    private func number(_ any: Any?) -> Double { (any as? NSNumber)?.doubleValue ?? .nan }
    private func px(_ any: Any?) -> Double { Double((any as? String)?.replacingOccurrences(of: "px", with: "") ?? "") ?? .nan }
    private func rect(_ any: Any?) -> [String: Double] { (any as? [String: Any] ?? [:]).mapValues { number($0) } }

    /// Whether the page shows a panel: an element that takes room.
    private func panelShown(_ page: B2EditorPage) async throws -> Bool {
        guard let o = try await info(page) else { return false }
        let r = rect(o["rect"])
        return o["display"] as? String != "none" && (r["height"] ?? 0) > 0
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: the panel shows each name beside its value, above the paragraph, and typing after Why writes the front matter first")
    func exampleKindAdd() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown(Self.kindAdd)
        let o = try #require(try await info(page), "clause 1.9: expected a front matter panel in \(Self.kindAdd.debugDescription), got none")
        let dts = o["dts"] as? [[String: Any]] ?? [], dds = o["dds"] as? [[String: Any]] ?? []
        #expect(dts.map { $0["text"] as? String ?? "" } == ["kind", "ticket"], "clause 1.9: expected the names kind and ticket, got \(dts.map { $0["text"] ?? "" })")
        #expect(dds.map { $0["text"] as? String ?? "" } == ["add", "MS-1"], "clause 1.9: expected the values add and MS-1, got \(dds.map { $0["text"] ?? "" })")
        for i in 0..<min(dts.count, dds.count) {
            let t = rect(dts[i]["rect"]), d = rect(dds[i]["rect"])
            #expect(abs((t["top"] ?? 0) - (d["top"] ?? 99)) <= 2 && (t["right"] ?? 0) <= (d["left"] ?? 0) + 0.5,
                    "clause 1.9: expected name \(i) beside its value, got name \(t) value \(d)")
        }
        let panel = rect(o["rect"]), paragraph = rect(o["paragraph"])
        #expect((panel["bottom"] ?? 1000) <= (paragraph["top"] ?? 0) + 0.5, "clause 1.9: expected the panel above the paragraph, got panel \(panel) paragraph \(paragraph)")
        #expect(o["first"] as? Bool == true, "clause 1.9: expected the panel at the top of the page")
        #expect(number(o["headings"]) == 0, "clause 1.9: the fields must not be shown as a heading (or a rule), got \(String(describing: o["headings"])) headings and rules")
        let editable = o["editableAttr"] as? String
        #expect(editable == "false", "clause 1.9: expected the panel not editable (contenteditable=false), got \(String(describing: editable))")
        try await page.select(.caret("Why|"))
        let mark = page.sink.markdown.count
        try await page.type("!")
        let got = await page.nextWrite(after: mark)
        #expect(got == "---\nkind: add\nticket: MS-1\n---\n\nWhy!\n", "clause 1.9: expected \"---\\nkind: add\\nticket: MS-1\\n---\\n\\nWhy!\\n\", got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: Replace All of add with x leaves the front matter alone")
    func exampleReplaceAll() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("---\nkind: add\n---\n\nadd\n")
        _ = try await page.string("return findSearch({query:'add', isRegex:false, matchCase:true, mode:'contains'})")
        let mark = page.sink.markdown.count
        _ = try await page.string("return findReplaceAll('x')")
        let got = await page.nextWrite(after: mark)
        #expect(got == "---\nkind: add\n---\n\nx\n", "clause 1.9: expected \"---\\nkind: add\\n---\\n\\nx\\n\", got \(String(describing: got))")
        let value = try await page.string("return \(Self.panel)?.querySelector('dd')?.textContent ?? 'none'")
        #expect(value == "add", "clause 1.9: expected the panel's value unchanged (add), got \(value.debugDescription)")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: Replace of a match inside the panel changes nothing")
    func replaceInPanel() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("---\nkind: add\n---\n\nadd\n")
        let found = try await page.string("return findSearch({query:'add', isRegex:false, matchCase:true, mode:'contains'})")
        #expect(found.contains("\"count\":2") || found.contains("\"count\": 2"), "clause 1.9 premise: expected 2 matches (the panel's and the paragraph's), got \(found)")
        let mark = page.sink.markdown.count
        _ = try await page.string("return findReplace(0, 'x')")
        await b2Sleep(300)
        #expect(page.sink.markdown.count == mark, "clause 1.9: Replace must not change the panel, got writes \(page.sink.markdown.suffix(from: mark))")
        let value = try await page.string("return \(Self.panel)?.querySelector('dd')?.textContent ?? 'none'")
        #expect(value == "add", "clause 1.9: expected the panel's value unchanged (add), got \(value.debugDescription)")
        let source = try await page.fromDOM()
        #expect(source == "---\nkind: add\n---\n\nadd\n", "clause 1.9: expected the document unchanged, got \(source.debugDescription)")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: in Dark Mode the panel's border is #3d444d and a field's name #9198a1")
    func exampleDarkMode() async throws {
        let page = try await B2EditorPage.make(dark: true)
        try await page.setMarkdown(Self.kindAdd)
        let o = try #require(try await info(page), "clause 1.9: expected a front matter panel")
        for side in ["borderTop", "borderRight", "borderBottom", "borderLeft"] {
            #expect(o[side] as? String == "1px solid rgb(61, 68, 77)", "clause 1.9: expected \(side) 1px solid #3d444d, got \(String(describing: o[side]))")
        }
        let dts = o["dts"] as? [[String: Any]] ?? []
        #expect(dts.first?["color"] as? String == "rgb(145, 152, 161)", "clause 1.9: expected the name's colour #9198a1, got \(String(describing: dts.first?["color"]))")
        let dds = o["dds"] as? [[String: Any]] ?? []
        #expect(dds.first?["color"] as? String == "rgb(230, 237, 243)", "clause 1.9: expected the value's colour (the text colour) #e6edf3, got \(String(describing: dds.first?["color"]))")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: light colours, border, corners, padding, text size and line height")
    func lightBox() async throws {
        let page = try await B2EditorPage.make(dark: false)
        try await page.setMarkdown(Self.kindAdd)
        let o = try #require(try await info(page), "clause 1.9: expected a front matter panel")
        for side in ["borderTop", "borderRight", "borderBottom", "borderLeft"] {
            #expect(o[side] as? String == "1px solid rgb(209, 217, 224)", "clause 1.9: expected \(side) 1px solid #d1d9e0, got \(String(describing: o[side]))")
        }
        let radius = (o["radius"] as? [String] ?? []).map { px($0) }
        #expect(radius == [6, 6, 6, 6], "clause 1.9: expected 6-point rounded corners, got \(radius)")
        let padding = (o["padding"] as? [String] ?? []).map { px($0) }
        #expect(padding == [8, 14, 8, 14], "clause 1.9: expected padding 8 × 14 (top, right, bottom, left 8, 14, 8, 14), got \(padding)")
        let size = px(o["fontSize"])
        #expect(abs(size - 12.75) < 0.02, "clause 1.9: expected text at 0.85 of 15 points (12.75px), got \(String(describing: o["fontSize"]))")
        let lh = o["lineHeight"] as? String ?? ""
        let lineHeight = lh.hasSuffix("px") ? px(lh) : (Double(lh) ?? .nan) * size
        #expect(abs(lineHeight - 19.125) < 0.05, "clause 1.9: expected line height 1.5 (19.125px), got \(lh)")
        let dts = o["dts"] as? [[String: Any]] ?? [], dds = o["dds"] as? [[String: Any]] ?? []
        for dt in dts { #expect(dt["color"] as? String == "rgb(89, 99, 110)", "clause 1.9: expected the name's colour #59636e, got \(String(describing: dt["color"]))") }
        for dd in dds {
            #expect(dd["color"] as? String == "rgb(31, 35, 40)", "clause 1.9: expected the value's colour (the text colour) #1f2328, got \(String(describing: dd["color"]))")
            #expect((dd["family"] as? String ?? "").contains("ui-monospace"), "clause 1.9: expected the code font ui-monospace, got \(String(describing: dd["family"]))")
            #expect(abs(px(dd["size"]) - 12.75) < 0.02, "clause 1.9: expected the value at 12.75px, got \(String(describing: dd["size"]))")
        }
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: names in a column as wide as the widest name, 16 points before the values")
    func nameColumn() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("---\na: 1\nlonger_name: 2\nmid: 3\n---\ntext\n")
        let o = try #require(try await info(page), "clause 1.9: expected a front matter panel")
        let dts = o["dts"] as? [[String: Any]] ?? [], dds = o["dds"] as? [[String: Any]] ?? []
        #expect(dts.count == 3 && dds.count == 3, "clause 1.9: expected 3 fields, got \(dts.count) names and \(dds.count) values")
        let widest = dts.map { number($0["textWidth"]) }.max() ?? 0
        for i in 0..<min(dts.count, dds.count) {
            let t = rect(dts[i]["rect"]), d = rect(dds[i]["rect"])
            #expect(abs((t["width"] ?? 0) - widest) <= 1, "clause 1.9: expected name \(i) in a column \(widest) wide (the widest name), got \(t["width"] ?? .nan)")
            #expect(abs((t["left"] ?? 0) - (rect(dts[0]["rect"])["left"] ?? 0)) <= 0.5, "clause 1.9: expected the names in one column, got left \(t["left"] ?? .nan)")
            #expect(abs((d["left"] ?? 0) - (t["right"] ?? 0) - 16) <= 0.5, "clause 1.9: expected the value 16 points after the name column, got \((d["left"] ?? 0) - (t["right"] ?? 0))")
        }
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: values keep line breaks and spaces, and long lines wrap inside the panel")
    func valueWrapping() async throws {
        let page = try await B2EditorPage.make(size: CGSize(width: 600, height: 700))
        let long = String(repeating: "word ", count: 80) + String(repeating: "x", count: 200)
        try await page.setMarkdown("---\nshort: one\nmulti:\n  a\n  b   c\nlong: \(long)\n---\ntext\n")
        let o = try #require(try await info(page), "clause 1.9: expected a front matter panel")
        let dds = o["dds"] as? [[String: Any]] ?? []
        #expect(dds.count == 3, "clause 1.9: expected 3 values, got \(dds.count)")
        for dd in dds {
            let space = dd["whiteSpace"] as? String ?? ""
            #expect(space == "pre-wrap" || space == "break-spaces", "clause 1.9: expected values to keep their spaces and line breaks and wrap (white-space pre-wrap), got \(space)")
        }
        let line = px((o["lineHeight"] as? String) ?? "") .isNaN ? 19.125 : px(o["lineHeight"])
        if dds.count == 3 {
            let multi = rect(dds[1]["rect"]), short = rect(dds[0]["rect"])
            #expect((multi["height"] ?? 0) >= 1.9 * line, "clause 1.9: expected the two-line value 'a\\nb   c' at least two lines high, got \(multi["height"] ?? .nan)")
            #expect((short["height"] ?? 0) <= 1.1 * line, "clause 1.9: expected the one-line value one line high, got \(short["height"] ?? .nan)")
            let longRect = rect(dds[2]["rect"]), panel = rect(o["rect"])
            #expect((longRect["height"] ?? 0) >= 3 * line, "clause 1.9: expected the long value to wrap onto several lines, got height \(longRect["height"] ?? .nan)")
            #expect((longRect["right"] ?? 1e9) <= (panel["right"] ?? 0) + 0.5, "clause 1.9: expected the long value to stay inside the panel, got right \(longRect["right"] ?? .nan) beyond \(panel["right"] ?? .nan)")
        }
        let overflow = try await page.double("return document.documentElement.scrollWidth - document.documentElement.clientWidth")
        #expect(overflow <= 1, "clause 1.9: expected no horizontal scrolling, got \(overflow) points of overflow")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: a front matter with no fields shows no panel; typing after text writes the empty front matter back")
    func exampleNoFields() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("---\n---\n\ntext\n")
        let shown = try await panelShown(page)
        #expect(!shown, "clause 1.9: expected no panel for a front matter with no fields")
        try await page.select(.caret("text|"))
        let mark = page.sink.markdown.count
        try await page.type("!")
        let got = await page.nextWrite(after: mark)
        #expect(got == "---\n---\n\ntext!\n", "clause 1.9: expected \"---\\n---\\n\\ntext!\\n\", got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: pasting plain text with front matter into an empty document shows the panel above the paragraph and writes it")
    func examplePaste() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("")
        try await page.select(.start)
        let mark = page.sink.markdown.count
        _ = try await page.clip("paste", plain: "---\na: 1\n---\n\nx")
        let got = await page.nextWrite(after: mark)
        #expect(got == "---\na: 1\n---\n\nx\n", "clause 1.9: expected \"---\\na: 1\\n---\\n\\nx\\n\", got \(String(describing: got))")
        let o = try #require(try await info(page), "clause 1.9: expected a front matter panel after the paste")
        let dts = o["dts"] as? [[String: Any]] ?? [], dds = o["dds"] as? [[String: Any]] ?? []
        #expect(dts.map { $0["text"] as? String ?? "" } == ["a"] && dds.map { $0["text"] as? String ?? "" } == ["1"], "clause 1.9: expected \"a\" beside \"1\", got \(dts.map { $0["text"] ?? "" }) and \(dds.map { $0["text"] ?? "" })")
        let panel = rect(o["rect"]), paragraph = rect(o["paragraph"])
        #expect((panel["bottom"] ?? 1000) <= (paragraph["top"] ?? 0) + 0.5, "clause 1.9: expected the panel above the paragraph, got panel \(panel) paragraph \(paragraph)")
        let text = try await page.string("return document.querySelector('#editor p')?.textContent ?? 'none'")
        #expect(text == "x", "clause 1.9: expected the paragraph \"x\", got \(text.debugDescription)")
        #expect(o["first"] as? Bool == true, "clause 1.9: expected the panel at the top of the page")
    }

    /// The Markdown the page ends with after `act`: the last write, or the page's Markdown when it wrote nothing.
    private func after(_ md: String, _ act: (B2EditorPage) async throws -> Void) async throws -> String {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown(md)
        let mark = page.sink.markdown.count
        try await act(page)
        return try await page.result(after: mark)
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: must not change the document by typing with the selection set inside the panel")
    func typingInsidePanel() async throws {
        let md = "---\nkind: add\n---\n\nWhy\n"
        let page = try await B2EditorPage.make()
        try await page.setMarkdown(md)
        let mark = page.sink.markdown.count
        try await page.select(.caret("ki|nd"))
        try await page.type("Q")
        let got = try await page.result(after: mark)
        #expect(got == md, "clause 1.9: typing inside the panel expected the document unchanged \(md.debugDescription), got \(got.debugDescription)")
        let dt = try await page.string("return \(Self.panel)?.querySelector('dt')?.textContent ?? 'none'")
        #expect(dt == "kind", "clause 1.9: expected the panel's name unchanged (kind), got \(dt.debugDescription)")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: must not change the document by typing over the panel's value")
    func typingOverValue() async throws {
        let md = "---\nkind: add\n---\n\nWhy\n"
        let got = try await after(md) { page in
            try await page.select(.select("add"))
            try await page.type("zzz")
        }
        #expect(got == md, "clause 1.9: typing over the panel's value expected the document unchanged \(md.debugDescription), got \(got.debugDescription)")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: must not change the document by Backspace at the start of the paragraph below the panel")
    func backspaceBelowPanel() async throws {
        let md = "---\nkind: add\n---\n\nWhy\n"
        let got = try await after(md) { page in
            try await page.select(.caret("|Why"))
            try await page.key("Backspace")
        }
        #expect(got == md, "clause 1.9: Backspace below the panel expected the document unchanged \(md.debugDescription), got \(got.debugDescription)")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: typing over the whole page keeps the front matter and replaces the rest")
    func typingOverEverything() async throws {
        let md = "---\nkind: add\n---\n\nWhy\n"
        let got = try await after(md) { page in
            try await page.select(.all)
            try await page.type("new")
        }
        #expect(got == "---\nkind: add\n---\n\nnew\n", "clause 1.9: expected the front matter kept and the text replaced \"---\\nkind: add\\n---\\n\\nnew\\n\", got \(got.debugDescription)")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: typing Z with the insertion point at the very start of the page, before the panel, writes ZWhy")
    func typingAtStart() async throws {
        let md = "---\nkind: add\n---\n\nWhy\n"
        let got = try await after(md) { page in
            // the insertion point on the editor element itself, before its first child (the panel)
            try await page.js("const e = document.getElementById('editor'); e.focus(); getSelection().collapse(e, 0);")
            try await page.type("Z")
        }
        #expect(got == "---\nkind: add\n---\n\nZWhy\n", "clause 1.9: expected \"---\\nkind: add\\n---\\n\\nZWhy\\n\", got \(got.debugDescription)")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: must not change the document by typing Z with a script-made insertion point inside the panel")
    func typingAtStartOfPanel() async throws {
        let md = "---\nkind: add\n---\n\nWhy\n"
        let got = try await after(md) { page in
            try await page.select(.start)   // collapses in the first element, which is the panel
            try await page.type("Z")
        }
        #expect(got == md, "clause 1.9: typing in the panel expected the document unchanged \(md.debugDescription), got \(got.debugDescription)")
    }

    // MARK: Select All

    private static let selectAllMarkdown = "---\nkind: add\n---\n\nWhy\n\nMore\n"

    /// Edit ▸ Select All as the app does it, in the editor, and the text that selects.
    private func selectAll(_ page: B2EditorPage) async throws -> String {
        try await page.js("document.getElementById('editor').focus(); document.execCommand('selectAll');")
        return try await page.string("return getSelection().toString();")
    }

    private func expectSelectsWhyToMore(_ text: String, _ where_: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        #expect(t.hasPrefix("Why") && t.hasSuffix("More"), "clause 1.9: Select All \(where_) expected to select from \"Why\" to \"More\", got \(text.debugDescription)")
        #expect(!text.contains("kind") && !text.contains("add"), "clause 1.9: Select All \(where_) must not take the panel's text, got \(text.debugDescription)")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: Select All selects from Why to More, typing new then writes the front matter and new; from a caret in the text")
    func exampleSelectAllTypingFromCaret() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown(Self.selectAllMarkdown)
        try await page.select(.caret("Wh|y"))
        expectSelectsWhyToMore(try await selectAll(page), "from a caret in the text")
        let mark = page.sink.markdown.count
        try await page.type("new")
        let got = await page.nextWrite(after: mark)
        #expect(got == "---\nkind: add\n---\n\nnew\n", "clause 1.9: typing \"new\" over Select All expected \"---\\nkind: add\\n---\\n\\nnew\\n\", got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: Select All on the page just loaded selects from Why to More, typing new writes the front matter and new")
    func exampleSelectAllTypingJustLoaded() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown(Self.selectAllMarkdown)
        expectSelectsWhyToMore(try await selectAll(page), "on the page just loaded")
        let mark = page.sink.markdown.count
        try await page.type("new")
        let got = await page.nextWrite(after: mark)
        #expect(got == "---\nkind: add\n---\n\nnew\n", "clause 1.9: typing \"new\" over Select All expected \"---\\nkind: add\\n---\\n\\nnew\\n\", got \(String(describing: got))")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: Select All then Delete writes the front matter alone, from a caret and on the page just loaded")
    func exampleSelectAllDelete() async throws {
        for (name, caret) in [("from a caret in the text", true), ("on the page just loaded", false)] {
            let page = try await B2EditorPage.make()
            try await page.setMarkdown(Self.selectAllMarkdown)
            if caret { try await page.select(.caret("Mo|re")) }
            expectSelectsWhyToMore(try await selectAll(page), name)
            let mark = page.sink.markdown.count
            try await page.key("Delete")
            let got = await page.nextWrite(after: mark)
            #expect(got == "---\nkind: add\n---\n", "clause 1.9: Delete over Select All (\(name)) expected \"---\\nkind: add\\n---\\n\", got \(String(describing: got))")
        }
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: must not let the panel's text be selected, by Select All or by a script selection")
    func panelTextCannotBeSelected() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown(Self.selectAllMarkdown)
        // a selection over the whole page
        let all = try await selectAll(page)
        #expect(!all.contains("kind") && !all.contains("add"), "clause 1.9: Select All must not select the panel's text, got \(all.debugDescription)")
        // a script selection of the panel's text
        for sel in [B2Sel.select("kind"), B2Sel.select("add"), B2Sel.caret("ki|nd")] {
            try await page.select(sel)
            let text = try await page.string("return getSelection().toString();")
            #expect(text.isEmpty, "clause 1.9: expected no selected text from the panel for \(sel), got \(text.debugDescription)")
        }
        // selecting all of the panel's contents, and a range from the panel to the paragraph
        let inside = try await page.string("""
            const p = \(Self.panel), s = getSelection();
            s.selectAllChildren(p);
            const a = s.toString();
            const para = document.querySelector('#editor p');
            s.setBaseAndExtent(p.querySelector('dt').firstChild, 0, para.firstChild, 3);
            return JSON.stringify([a, s.toString()]);
            """)
        let parts = try JSONDecoder().decode([String].self, from: Data(inside.utf8))
        #expect(parts.first == "", "clause 1.9: expected no text selected over the panel's contents, got \(String(describing: parts.first).debugDescription)")
        let across = parts.last ?? ""
        #expect(!across.contains("kind") && !across.contains("add"), "clause 1.9: a selection from the panel into the text must take only the text around it, got \(across.debugDescription)")
    }

    // MARK: paste

    private static let pasteMarkdown = "---\na: 1\n---\n\nx"

    /// Replaces the page's blocks with `html` and puts the insertion point at the start of its last block.
    private func arrange(_ page: B2EditorPage, _ html: String) async throws {
        try await page.js("""
            const e = document.getElementById('editor');
            e.innerHTML = h;
            e.focus();
            getSelection().collapse(e.lastElementChild, 0);
            """, ["h": html])
    }

    /// `tag:text` for each block of the editor, a front matter panel as `fm`.
    private func blocks(_ page: B2EditorPage) async throws -> [String] {
        let s = try await page.string("""
            return JSON.stringify([...document.getElementById('editor').children].map(e => e.classList.contains('md-front-matter') ? 'fm' : e.tagName.toLowerCase() + ':' + e.textContent));
            """)
        return try JSONDecoder().decode([String].self, from: Data(s.utf8))
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: pasting front matter with several empty paragraphs above removes them, so the panel is first")
    func pasteRemovesEmptyParagraphsAbove() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("")
        try await arrange(page, "<p><br></p><p><br></p><p><br></p>")
        let mark = page.sink.markdown.count
        _ = try await page.clip("paste", plain: Self.pasteMarkdown)
        let got = await page.nextWrite(after: mark)
        #expect(got == "---\na: 1\n---\n\nx\n", "clause 1.9: expected \"---\\na: 1\\n---\\n\\nx\\n\", got \(String(describing: got))")
        let shape = try await blocks(page)
        #expect(shape.first == "fm", "clause 1.9: expected the panel first after the paste, got \(shape)")
        #expect(shape.contains("p:x"), "clause 1.9: expected the pasted paragraph x, got \(shape)")
        let o = try #require(try await info(page), "clause 1.9: expected a front matter panel")
        #expect(o["first"] as? Bool == true, "clause 1.9: expected the panel at the top of the page")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: must not remove text or other blocks above a pasted panel")
    func pasteKeepsTextAbove() async throws {
        // text above
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("keep\n\nmore\n")
        try await page.select(.caret("keep|"))
        let mark = page.sink.markdown.count
        _ = try await page.clip("paste", plain: Self.pasteMarkdown)
        let got = await page.nextWrite(after: mark)
        // the document had no front matter, so the pasted one is written first (markdown-conversion#15.3)
        #expect(got == "---\na: 1\n---\n\nkeep\n\nx\n\nmore\n", "clause 1.9: expected \"keep\" and \"more\" kept, got \(String(describing: got))")
        let shape = try await blocks(page)
        #expect(shape.first == "p:keep" && shape.contains("fm") && shape.contains("p:more") && shape.contains("p:x"), "clause 1.9: expected keep, the panel, x and more, in that order, got \(shape)")
        // an empty paragraph above a title: something else is above the panel, so nothing is removed
        let other = try await B2EditorPage.make()
        try await other.setMarkdown("")
        try await arrange(other, "<p><br></p><h1>Title</h1><p><br></p>")
        _ = try await other.clip("paste", plain: Self.pasteMarkdown)
        await b2Sleep(300)
        let shape2 = try await blocks(other)
        #expect(Array(shape2.prefix(2)) == ["p:", "h1:Title"], "clause 1.9: expected the empty paragraph and the title kept above the panel, got \(shape2)")
        #expect(shape2.contains("fm") && shape2.contains("p:x"), "clause 1.9: expected the pasted panel and paragraph, got \(shape2)")
        // an empty paragraph, then text, then the paste
        let third = try await B2EditorPage.make()
        try await third.setMarkdown("")
        try await arrange(third, "<p><br></p><p>keep</p><p><br></p>")
        _ = try await third.clip("paste", plain: Self.pasteMarkdown)
        await b2Sleep(300)
        let shape3 = try await blocks(third)
        #expect(Array(shape3.prefix(2)) == ["p:", "p:keep"], "clause 1.9: expected the empty paragraph and keep above the panel, got \(shape3)")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: must not tidy above a panel that was already in the document when another is pasted below the text")
    func pasteSecondPanelKeepsEmptyParagraphAboveFirst() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("---\nk: v\n---\n\ntext\n")
        try await page.js("""
            const e = document.getElementById('editor');
            const p = document.createElement('p'); p.innerHTML = '<br>';
            e.insertBefore(p, e.firstChild);
            """)
        try await page.select(.caret("text|"))
        _ = try await page.clip("paste", plain: "---\nb: 2\n---\n\nx")
        await b2Sleep(300)
        let shape = try await blocks(page)
        #expect(Array(shape.prefix(3)) == ["p:", "fm", "p:text"], "clause 1.9: expected the empty paragraph kept above the first panel, got \(shape)")
        #expect(shape.filter { $0 == "fm" }.count == 2 && shape.contains("p:x"), "clause 1.9: expected both panels and the pasted paragraph, got \(shape)")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: must not tidy after a paste of a raw HTML block that only mentions md-front-matter")
    func pasteRawBlockMentioningClassRemovesNothing() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("")
        try await arrange(page, "<p><br></p><p><br></p><p><br></p>")
        _ = try await page.clip("paste", plain: "<div class=\"md-front-matter\">x</div>")
        await b2Sleep(300)
        let tags = try await page.string("""
            return JSON.stringify([...document.getElementById('editor').children].map(e => e.tagName.toLowerCase() + ':' + e.textContent));
            """)
        let shape = try JSONDecoder().decode([String].self, from: Data(tags.utf8))
        let index = shape.firstIndex { $0.hasSuffix(":x") }
        #expect(index != nil && index! >= 2 && shape.prefix(2).allSatisfy { $0 == "p:" }, "clause 1.9: expected the empty paragraphs above the pasted block kept, got \(shape)")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: must not remove anything after a paste that brings no front matter")
    func pasteWithoutFrontMatterRemovesNothing() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("")
        try await arrange(page, "<p><br></p><p><br></p><p><br></p>")
        _ = try await page.clip("paste", plain: "# Head\n\n- item")
        await b2Sleep(300)
        let shape = try await blocks(page)
        let heading = shape.firstIndex(of: "h1:Head")
        #expect(heading != nil && heading! >= 2 && shape.prefix(2).allSatisfy { $0 == "p:" }, "clause 1.9: expected the empty paragraphs above the pasted heading kept, got \(shape)")
        #expect(!shape.contains("fm"), "clause 1.9: expected no panel, got \(shape)")
        // an inline paste leaves the blocks around it
        let inline = try await B2EditorPage.make()
        try await inline.setMarkdown("")
        try await arrange(inline, "<p><br></p><p><br></p><p>ab</p>")
        try await inline.select(.caret("a|b"))
        _ = try await inline.clip("paste", plain: "Z")
        await b2Sleep(300)
        let shape2 = try await blocks(inline)
        #expect(shape2 == ["p:", "p:", "p:aZb"], "clause 1.9: expected [p:, p:, p:aZb], got \(shape2)")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: pasting front matter alone into an empty document shows the panel alone and writes it")
    func examplePasteAlone() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("")
        try await page.select(.start)
        let mark = page.sink.markdown.count
        _ = try await page.clip("paste", plain: "---\na: 1\n---")
        let got = await page.nextWrite(after: mark)
        #expect(got == "---\na: 1\n---\n", "clause 1.9: expected \"---\\na: 1\\n---\\n\", got \(String(describing: got))")
        let shape = try await blocks(page)
        #expect(shape.first == "fm" && shape.dropFirst().allSatisfy { $0 == "p:" }, "clause 1.9: expected the panel alone (empty paragraphs aside), got \(shape)")
        let o = try #require(try await info(page), "clause 1.9: expected a front matter panel")
        let dts = o["dts"] as? [[String: Any]] ?? [], dds = o["dds"] as? [[String: Any]] ?? []
        #expect(dts.map { $0["text"] as? String ?? "" } == ["a"] && dds.map { $0["text"] as? String ?? "" } == ["1"], "clause 1.9: expected \"a\" beside \"1\"")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: the panel is not hidden by folding, and the fields are not shown as a heading")
    func foldingKeepsPanel() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("---\nkind: add\n---\n\n# Top\n\ntext\n\n## Sub\n\nmore\n")
        try await page.js("editorCommand('outline', 'collapse');")
        let shown = try await panelShown(page)
        #expect(shown, "clause 1.9: expected the panel shown while every section is folded")
        let o = try #require(try await info(page), "clause 1.9: expected a front matter panel")
        #expect(o["hidden"] as? Bool == false, "clause 1.9: the panel must not be hidden by folding")
        let headings = try await page.string("return JSON.stringify([...document.querySelectorAll('#editor h1, #editor h2')].map(h => h.textContent))")
        #expect(headings == "[\"Top\",\"Sub\"]", "clause 1.9: expected only the document's own headings, got \(headings)")
    }

    // clear-clause: rendered-editing#1.9
    @Test("rendered-editing#1.9: front matter closed by ... with comments and nested lines is a panel, not a heading")
    func notAHeading() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("---\ntitle: Post\ntags:\n- a\n- b\n...\n\nBody\n")
        let o = try #require(try await info(page), "clause 1.9: expected a front matter panel")
        #expect(number(o["headings"]) == 0, "clause 1.9: the fields must not be shown as a heading, got \(String(describing: o["headings"])) headings and rules")
        let dts = o["dts"] as? [[String: Any]] ?? [], dds = o["dds"] as? [[String: Any]] ?? []
        #expect(dts.map { $0["text"] as? String ?? "" } == ["title", "tags"], "clause 1.9: expected the names title and tags, got \(dts.map { $0["text"] ?? "" })")
        #expect(dds.map { $0["text"] as? String ?? "" } == ["Post", "- a\n- b"], "clause 1.9: expected the values Post and \"- a\\n- b\", got \(dds.map { $0["text"] ?? "" })")
    }
}
