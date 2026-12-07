import Foundation
import Testing
import MarkdownEditingContract
import MarkdownEditing

// rendered-editing#2.5: a key pressed with ⌘ writes the waiting edit as the key reaches the page.
//
// The tests don't hang on wall-clock timing. Typing, the ⌘ keydown and (where it matters) one more edit run in ONE
// script call, so no timer can fire between them: if the write is made at the key, the first write holds the text
// typed before the key only; if it waited for the 120 ms, the first write would hold the later edit too.

/// Types `typed`, presses `key` with `mods`, then types `after` (if any), all in one script call.
@MainActor
func ms2TypeKeyType(_ page: B2EditorPage, typed: String, key: String, mods: B2EditorPage.Mods, after: String = "") async throws {
    try await page.js("""
        __b2.type(typed);
        __b2.key(key, m);
        if (after) __b2.type(after);
        """,
        ["typed": typed, "key": key, "after": after,
         "m": ["meta": mods.meta, "shift": mods.shift, "alt": mods.alt, "ctrl": mods.ctrl]])
}

@MainActor
func ms2Writes(_ page: B2EditorPage, after mark: Int, atLeast n: Int, timeoutMs: Int = 3000) async -> [String] {
    _ = await b2Wait(timeout: .milliseconds(timeoutMs)) { page.sink.markdown.count >= mark + n }
    return Array(page.sink.markdown.dropFirst(mark))
}

@Suite("rendered-editing: a ⌘ key writes the waiting edit (2.5)")
@MainActor
struct MS2WaitingEditTests {
    private static let cmd = B2EditorPage.Mods(meta: true)

    /// Typed "!" at the end of "Hello", then `key` with `mods` at once, then "?" in the same script call.
    private func helloKey(_ key: String, _ mods: B2EditorPage.Mods, clause: String = "2.5") async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("Hello")
        try await page.select(.caret("Hello|"))
        let mark = page.sink.markdown.count
        try await ms2TypeKeyType(page, typed: "!", key: key, mods: mods, after: "?")
        let writes = await ms2Writes(page, after: mark, atLeast: 2)
        #expect(writes.first == "Hello!\n", "clause \(clause): ⌘ key \(key) \(mods): expected the first write \"Hello!\\n\" at the key, got \(writes.debugDescription)")
        #expect(writes.count == 2 && writes.last == "Hello!?\n", "clause \(clause): expected the later edit written by 2.1 as \"Hello!?\\n\", got \(writes.debugDescription)")
    }

    // clear-clause: rendered-editing#2.5
    @Test("rendered-editing#2.5: typing ! at the end of Hello and pressing ⌘S at once writes \"Hello!\\n\"")
    func commandS() async throws {
        try await helloKey("s", Self.cmd)
    }

    // clear-clause: rendered-editing#2.5
    @Test("rendered-editing#2.5: typing ! at the end of Hello and pressing ⌘W at once writes \"Hello!\\n\" before the window closes")
    func commandW() async throws {
        try await helloKey("w", Self.cmd)
    }

    // clear-clause: rendered-editing#2.5
    @Test("rendered-editing#2.5: typing ! at the end of Hello and pressing ⌘Q at once writes \"Hello!\\n\" before the app quits")
    func commandQ() async throws {
        try await helloKey("q", Self.cmd)
    }

    // clear-clause: rendered-editing#2.5
    @Test("rendered-editing#2.5: ⇧⌘S and ⌥⌘W (every save and close shortcut) write the waiting edit at the key")
    func otherSaveAndCloseShortcuts() async throws {
        try await helloKey("s", .init(meta: true, shift: true))
        try await helloKey("w", .init(meta: true, alt: true))
    }

    // clear-clause: rendered-editing#2.5
    @Test("rendered-editing#2.5: typing abc quickly at the end of x, then ⌘C at once, writes \"xabc\\n\" at ⌘C")
    func commandCExample() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("x")
        try await page.select(.caret("x|"))
        let mark = page.sink.markdown.count
        try await page.js("__b2.type('a'); __b2.type('b'); __b2.type('c'); __b2.key('c', { meta: true }); __b2.type('d');")
        let writes = await ms2Writes(page, after: mark, atLeast: 2)
        #expect(writes.first == "xabc\n", "clause 2.5: expected the first write \"xabc\\n\" at ⌘C, got \(writes.debugDescription)")
        #expect(writes.dropFirst().last == "xabcd\n", "clause 2.5: expected the edit after ⌘C written by 2.1 as \"xabcd\\n\", got \(writes.debugDescription)")
    }

    // clear-clause: rendered-editing#2.5
    @Test("rendered-editing#2.5: ⌘C writes \"xabc\\n\" once, and nothing 120 ms later")
    func noSecondWrite() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("x")
        try await page.select(.caret("x|"))
        let mark = page.sink.markdown.count
        try await ms2TypeKeyType(page, typed: "abc", key: "c", mods: Self.cmd)
        _ = await ms2Writes(page, after: mark, atLeast: 1)
        await b2Sleep(500)
        let writes = Array(page.sink.markdown.dropFirst(mark))
        #expect(writes == ["xabc\n"], "clause 2.5: expected exactly one write [\"xabc\\n\"], got \(writes.debugDescription)")
    }

    // clear-clause: rendered-editing#2.5
    @Test("rendered-editing#2.5: ⌘S with nothing typed since the last write writes nothing")
    func nothingTypedWritesNothing() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("Hello")
        try await page.select(.caret("Hello|"))
        let mark = page.sink.markdown.count
        try await page.key("s", Self.cmd)
        await b2Sleep(400)
        let writes = Array(page.sink.markdown.dropFirst(mark))
        #expect(writes.isEmpty, "clause 2.5: expected no write for ⌘S with nothing typed, got \(writes.debugDescription)")
    }

    // clear-clause: rendered-editing#2.5
    @Test("rendered-editing#2.5: ⌘S after the edit was already written writes nothing more")
    func afterWriteWritesNothing() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("Hello")
        try await page.select(.caret("Hello|"))
        let mark = page.sink.markdown.count
        try await page.type("!")
        let first = await page.nextWrite(after: mark, wait: 3000)
        #expect(first == "Hello!\n", "clause 2.5: expected 2.1's write \"Hello!\\n\", got \(String(describing: first))")
        await b2Sleep(300)
        let before = page.sink.markdown.count
        try await page.key("s", Self.cmd)
        await b2Sleep(400)
        let writes = Array(page.sink.markdown.dropFirst(before))
        #expect(writes.isEmpty, "clause 2.5: expected no write for ⌘S after the last write, got \(writes.debugDescription)")
    }

    // clear-clause: rendered-editing#2.5
    @Test("rendered-editing#2.5: typing ! then Backspace then ⌘S writes what 2.1 would write, \"Hello\\n\", once, at ⌘S")
    func typedAndDeletedWritesAtCommandS() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("Hello")
        try await page.select(.caret("Hello|"))
        let mark = page.sink.markdown.count
        try await page.js("__b2.type('!'); __b2.key('Backspace'); __b2.key('s', { meta: true }); __b2.type('?');")
        let writes = await ms2Writes(page, after: mark, atLeast: 2)
        #expect(writes == ["Hello\n", "Hello?\n"], "clause 2.5: expected the write 2.1 would make, \"Hello\\n\", at ⌘S and then \"Hello?\\n\" for the later edit, got \(writes.debugDescription)")
    }

    // clear-clause: rendered-editing#2.5
    @Test("rendered-editing#2.5: the write at ⌘S is the whole document in the converter's style, as 2.1 writes it")
    func writesWhatTwoOneWrites() async throws {
        let page = try await B2EditorPage.make()
        try await page.setMarkdown("# Title\n\nFirst\n\n- a\n- b\n\nHello")
        try await page.select(.caret("Hello|"))
        let mark = page.sink.markdown.count
        try await ms2TypeKeyType(page, typed: "!", key: "s", mods: Self.cmd)
        let writes = await ms2Writes(page, after: mark, atLeast: 1)
        let dom = try await page.fromDOM()
        #expect(writes.first == dom, "clause 2.5: expected the write to equal Markdown.fromDOM \(dom.debugDescription), got \(writes.debugDescription)")
        #expect(writes.first == "# Title\n\nFirst\n\n- a\n- b\n\nHello!\n", "clause 2.5: expected the whole document with \"!\", got \(writes.debugDescription)")
    }

    // clear-clause: rendered-editing#2.5
    @Test("rendered-editing#2.5: a key with Shift, Option or Control but no ⌘ does not write early")
    func noCommandNoEarlyWrite() async throws {
        for mods in [B2EditorPage.Mods(shift: true), .init(alt: true), .init(ctrl: true), .init()] {
            let page = try await B2EditorPage.make()
            try await page.setMarkdown("Hello")
            try await page.select(.caret("Hello|"))
            let mark = page.sink.markdown.count
            try await ms2TypeKeyType(page, typed: "!", key: "s", mods: mods, after: "?")
            let writes = await ms2Writes(page, after: mark, atLeast: 1)
            #expect(writes == ["Hello!?\n"], "clause 2.5: key s with \(mods) and no ⌘ must leave the write to 2.1, expected [\"Hello!?\\n\"], got \(writes.debugDescription)")
        }
    }

    // clear-clause: rendered-editing#2.5
    @Test("rendered-editing#2.5: for 100 generated edits and ⌘ keys the first write is the edit as typed before the key (property)")
    func generatedEdits() async throws {
        let seed = b2Seed()
        var rng = B2SplitMix64(seed: seed)
        let letters = Array("abcdefghijklmnopqrstuvwxyz0123456789")
        func word(_ n: Int) -> String { String((0..<n).map { _ in letters.randomElement(using: &rng)! }) }
        // Keys the editor page has no command for: they only reach the app's menus.
        let keys = ["s", "w", "q", "c", "n", "o", "p", "t", "h", "m", "j", "l"]
        let page = try await B2EditorPage.make()
        var failures: [String] = []
        for i in 0..<100 {
            let base = (1...Int.random(in: 1...3, using: &rng)).map { _ in word(Int.random(in: 1...6, using: &rng)) }.joined(separator: " ")
            let typed = word(Int.random(in: 1...5, using: &rng))
            let key = keys.randomElement(using: &rng)!
            let mods = B2EditorPage.Mods(meta: true, shift: Bool.random(using: &rng), alt: Bool.random(using: &rng), ctrl: Bool.random(using: &rng))
            let end = "END" + String(i)
            try await page.setMarkdown(base + " " + end)
            try await page.select(.caret(end + "|"))
            let mark = page.sink.markdown.count
            try await ms2TypeKeyType(page, typed: typed, key: key, mods: mods, after: "Z")
            let writes = await ms2Writes(page, after: mark, atLeast: 2)
            let expectedFirst = base + " " + end + typed + "\n"
            let expectedSecond = base + " " + end + typed + "Z\n"
            if writes != [expectedFirst, expectedSecond] {
                failures.append("case \(i) key ⌘\(key) \(mods): expected \([expectedFirst, expectedSecond].debugDescription), got \(writes.debugDescription)")
            }
        }
        #expect(failures.isEmpty, "clause 2.5: seed \(seed) (set CLEAR_SEED to reproduce): \(failures.prefix(3).joined(separator: "; ")) (\(failures.count) of 100 failed)")
    }

    // The lines below can only be seen in the running app (the file saved, the window closing, the app quitting).

    // clear-clause: rendered-editing#2.5
    @Test("rendered-editing#2.5: ⌘S after typing ! at the end of Hello saves the file with the ! and leaves the document unchanged afterwards",
          .disabled("BACKLOG: needs a UI scenario test"))
    func fileSavedWithEditOnCommandS() async throws {}

    // clear-clause: rendered-editing#2.5
    @Test("rendered-editing#2.5: ⌘W or ⌘Q after typing ! at the end of Hello closes or quits without asking, with the ! in the saved file",
          .disabled("BACKLOG: needs a UI scenario test"))
    func fileSavedWithEditOnCloseAndQuit() async throws {}
}
