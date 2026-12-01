import Foundation
import Testing
import MarkdownEditingContract
import MarkdownEditing

// rendered-editing, Requirement 3 (the page's state message) and 4.3.

@Suite("rendered-editing: formatting state")
@MainActor
struct B2StateTests {
    private func state(_ md: String, _ sel: B2Sel) async throws -> MarkdownEditorState {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown(md)
        try await page.focus()
        try await page.select(sel)
        await b2Sleep(60)
        return try #require(await page.lastState(), "clause 3.1: no state was posted")
    }

    // clear-clause: rendered-editing#3.1
    @Test("rendered-editing#3.1: inside bold 'word' of \"a **word** b\" the state says focused and bold, block p")
    func exampleBold() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("a **word** b")
        try await page.focus()
        try await page.select(.caret("wo|rd"))
        let s = try #require(await page.lastState(where: { $0.bold }), "clause 3.1: no bold state posted, got \(page.sink.states)")
        #expect(s.bold && s.block == "p" && !s.italic && !s.code && !s.quote && s.list == "" && !s.task && s.link == nil && s.outline == 0,
                "clause 3.1: expected {bold, block p, rest off}, got \(page.sink.states.last ?? "")")
    }

    // clear-clause: rendered-editing#3.1
    @Test("rendered-editing#3.1: with the editor focused in a focused window the state says focused", .disabled("BACKLOG: needs a key, visible window"))
    func focusedTrueNeedsKeyWindow() async throws {
        // Scenario: insertion point inside "word" of "a **word** b" in a key window → {"focused":true,"bold":true,…}.
    }

    // clear-clause: rendered-editing#3.1
    @Test("rendered-editing#3.1: inside the second item of \"* a\\n* b\" the state has list bullet and marker *")
    func exampleList() async throws {
        let s = try await state("* a\n* b", .caret("b|"))
        #expect(s.list == "bullet" && s.marker == "*", "clause 3.1: expected list bullet, marker *, got list \(s.list.debugDescription) marker \(s.marker.debugDescription)")
    }

    // clear-clause: rendered-editing#3.1
    @Test("rendered-editing#3.1: ordered list state, default markers and task items")
    func listMarkersAndTask() async throws {
        var s = try await state("1. a\n2. b", .caret("a|"))
        #expect(s.list == "ordered" && s.marker == ".", "clause 3.1: expected ordered with marker '.', got \(s.list) \(s.marker)")
        s = try await state("1) a\n2) b", .caret("a|"))
        #expect(s.list == "ordered" && s.marker == ")", "clause 3.1: expected ordered with marker ')', got \(s.list) \(s.marker)")
        s = try await state("- [ ] a\n- b", .caret("a|"))
        #expect(s.task && s.list == "bullet", "clause 3.1: expected a task item in a bullet list, got task \(s.task) list \(s.list)")
        s = try await state("- [ ] a\n- b", .caret("b|"))
        #expect(!s.task, "clause 3.1: the second item is not a task item")
    }

    // clear-clause: rendered-editing#3.1
    @Test("rendered-editing#3.1: bold in a heading only inside strong/b; italic; strikethrough; inline code")
    func characterFormats() async throws {
        var s = try await state("## Head\n", .caret("He|ad"))
        #expect(!s.bold && s.block == "h2", "clause 3.1: a plain heading is not bold; expected block h2, got bold \(s.bold) block \(s.block)")
        s = try await state("## **Head**\n", .caret("He|ad"))
        #expect(s.bold && s.block == "h2", "clause 3.1: a strong heading is bold, got bold \(s.bold) block \(s.block)")
        s = try await state("a *it* b", .caret("i|t"))
        #expect(s.italic && !s.bold, "clause 3.1: expected italic only, got italic \(s.italic) bold \(s.bold)")
        s = try await state("a ~~gone~~ b", .caret("go|ne"))
        #expect(s.strikethrough, "clause 3.1: expected strikethrough")
        s = try await state("a `co` b", .caret("c|o"))
        #expect(s.code && s.block == "p", "clause 3.1: expected inline code in a paragraph, got code \(s.code) block \(s.block)")
    }

    // clear-clause: rendered-editing#3.1
    @Test("rendered-editing#3.1: a code block is block pre and not inline code; a quote; a link's address")
    func blocksQuotesLinks() async throws {
        var s = try await state("```\nab\n```\n", .caret("a|b"))
        #expect(s.block == "pre" && !s.code, "clause 3.1: in a code block expected block pre and code false, got \(s.block) \(s.code)")
        s = try await state("> quoted\n", .caret("quo|ted"))
        #expect(s.quote, "clause 3.1: expected quote true")
        s = try await state("see [docs](https://example.com/d) now", .caret("do|cs"))
        #expect(s.link == "https://example.com/d", "clause 3.1: expected link https://example.com/d, got \(String(describing: s.link))")
    }

    // clear-clause: rendered-editing#3.1
    @Test("rendered-editing#3.1: focused is false while the page is read-only or the editor has no focus")
    func focusedFlag() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("a b")
        try await page.js("document.activeElement && document.activeElement.blur();")
        try await page.js("getSelection().removeAllRanges();")
        await b2Sleep(100)
        if let last = page.sink.decodedStates.last { #expect(!last.focused, "clause 3.1: not focused expected, got \(page.sink.states.last ?? "")") }
        let ro = try await B2EditorPage.make(editable: false)
        try await ro.setMarkdown("a b")
        try await ro.js("document.getElementById('editor').focus();")
        await b2Sleep(100)
        #expect(ro.sink.decodedStates.allSatisfy { !$0.focused }, "clause 3.1: a read-only page is never focused, got \(ro.sink.states)")
    }

    // clear-clause: rendered-editing#3.1
    @Test("rendered-editing#3.1: the same state is never posted twice in a row (generated selections)")
    func noDuplicates() async throws {
        let seed = b2Seed()
        var rng = B2SplitMix64(seed: seed)
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("# Head\n\nplain **bold** *it* `code` [l](https://x.y)\n\n- one\n- two\n\n> quote\n\n```\ncode\n```\n")
        try await page.focus()
        let spots = ["Hea|d", "pl|ain", "bo|ld", "i|t", "co|de", "|l", "on|e", "tw|o", "quo|te", "pl|ain"]
        for _ in 0..<100 {
            let spot = spots.randomElement(using: &rng)!
            try await page.select(.caret(spot))
            await b2Sleep(5)
        }
        await b2Sleep(100)
        let raw = page.sink.states
        for (a, b) in zip(raw, raw.dropFirst()) {
            #expect(a != b, "clause 3.1: the state \(a) was posted twice in a row (seed \(seed))")
        }
        #expect(!raw.isEmpty, "clause 3.1: no state was posted (seed \(seed))")
    }

    // clear-clause: rendered-editing#3.1
    @Test("rendered-editing#3.1: every posted state names the same facts as the document at the insertion point (generated)")
    func stateMatchesDocument() async throws {
        let seed = b2Seed()
        var rng = B2SplitMix64(seed: seed)
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("plain **bold** *it* ~~del~~ `code`\n\n- one\n\n1. two\n")
        try await page.focus()
        let table: [(String, (MarkdownEditorState) -> Bool)] = [
            ("pl|ain", { !$0.bold && !$0.italic && !$0.code && $0.list == "" }),
            ("bo|ld", { $0.bold && !$0.italic }),
            ("i|t", { $0.italic && !$0.bold }),
            ("de|l", { $0.strikethrough }),
            ("co|de", { $0.code }),
            ("on|e", { $0.list == "bullet" && $0.marker == "-" }),
            ("tw|o", { $0.list == "ordered" && $0.marker == "." }),
        ]
        for _ in 0..<100 {
            let (spot, check) = table.randomElement(using: &rng)!
            let mark = page.sink.states.count
            try await page.select(.caret(spot))
            _ = await b2Wait(timeout: .milliseconds(300)) { page.sink.states.count > mark || page.sink.decodedStates.last.map(check) == true }
            let s = page.sink.decodedStates.last!
            #expect(check(s), "clause 3.1: at \(spot) got state \(page.sink.states.last ?? "") (seed \(seed))")
        }
    }

    // clear-clause: rendered-editing#3.1, outline-folding#2.6
    @Test("rendered-editing#3.1: the state carries outline 0 at the start")
    func outlineInState() async throws {
        let s = try await state("# A\n\nx\n", .caret("x|"))
        #expect(s.outline == 0, "clause 3.1/outline-folding#2.6: expected outline 0, got \(s.outline)")
    }

    // clear-clause: rendered-editing#4.3
    @Test("rendered-editing#4.3: selecting word and pressing Command-B writes bold; Command-I writes italic")
    func commandBI() async throws {
        for (key, expected) in [("b", "a **word** b\n"), ("i", "a *word* b\n")] {
            let page = try await B2EditorPage.make()
            try await page.setMarkdown("a word b")
            try await page.select(.select("word"))
            let mark = page.sink.markdown.count
            try await page.key(key, .init(meta: true))
            let got = await page.nextWrite(after: mark)
            #expect(got == expected, "clause 4.3: ⌘\(key.uppercased()) expected \(expected.debugDescription), got \(String(describing: got))")
        }
    }

    // clear-clause: rendered-editing#4.3
    @Test("rendered-editing#4.3: ⌘B and ⌘I with Shift, Option or Control held do nothing")
    func commandBIWithOtherModifiers() async throws {
        for key in ["b", "i"] {
            for mods in [B2EditorPage.Mods(meta: true, shift: true), .init(meta: true, alt: true), .init(meta: true, ctrl: true)] {
                let page = try await B2EditorPage.make()
                try await page.setMarkdown("a word b")
                try await page.select(.select("word"))
                let mark = page.sink.markdown.count
                try await page.key(key, mods)
                let got = await page.nextWrite(after: mark, wait: 300)
                #expect(got == nil, "clause 4.3: ⌘\(key) with \(mods) must not format, but wrote \(String(describing: got))")
            }
        }
    }
}
