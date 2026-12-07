import Foundation
import Testing
import HTMLEditingContract
import HTMLEditing

// html-pages#2.11: a key pressed with ⌘ writes the waiting edit as the key reaches the page.
//
// The tests don't hang on wall-clock timing. Typing, the ⌘ keydown and (where it matters) one more edit run in ONE
// script call, so no timer can fire between them: if the write is made at the key, the first write holds the text
// typed before the key only; if it waited for the 120 ms, the first write would hold the later edit too.

struct MS2Mods {
    var meta = false, shift = false, alt = false, ctrl = false
}

/// Types `typed` at the end of text node `index`, presses `key` with `mods` (a `keydown` on the element holding the
/// caret), then types `after` (if any), all in one script call.
@MainActor
func ms2TypeKeyType(_ page: B3Page, node index: Int, typed: String, key: String, mods: MS2Mods, after: String = "") async throws {
    _ = try await page.run(B3JS.prelude + """
        const n = B3textNodes()[index]; B3caret(n, n.data.length);
        document.execCommand('insertText', false, typed);
        const target = getSelection().anchorNode ? (getSelection().anchorNode.parentElement || document.body) : document.body;
        target.dispatchEvent(new KeyboardEvent('keydown', { key: key, code: 'Key' + key.toUpperCase(),
            metaKey: m.meta, shiftKey: m.shift, altKey: m.alt, ctrlKey: m.ctrl, bubbles: true, cancelable: true }));
        if (after) document.execCommand('insertText', false, after);
        """,
        ["index": index, "typed": typed, "key": key, "after": after,
         "m": ["meta": mods.meta, "shift": mods.shift, "alt": mods.alt, "ctrl": mods.ctrl]])
}

/// A `keydown` with ⌘ (and `mods`) on the element holding the caret, without typing.
@MainActor
func ms2Key(_ page: B3Page, node index: Int, key: String, mods: MS2Mods) async throws {
    _ = try await page.run(B3JS.prelude + """
        const n = B3textNodes()[index]; B3caret(n, n.data.length);
        n.parentElement.dispatchEvent(new KeyboardEvent('keydown', { key: key, code: 'Key' + key.toUpperCase(),
            metaKey: m.meta, shiftKey: m.shift, altKey: m.alt, ctrlKey: m.ctrl, bubbles: true, cancelable: true }));
        """,
        ["index": index, "key": key,
         "m": ["meta": mods.meta, "shift": mods.shift, "alt": mods.alt, "ctrl": mods.ctrl]])
}

@MainActor
func ms2WaitForSources(_ page: B3Page, atLeast n: Int, timeout: Duration = .seconds(3)) async {
    let deadline = ContinuousClock.now + timeout
    while page.sources.count < n && ContinuousClock.now < deadline {
        try? await Task.sleep(for: .milliseconds(10))
    }
}

private let ms2Small = "<p>Second</p>"

@MainActor
@Suite("HTMLEditingAudit html-pages 2.11 a ⌘ key writes the waiting edit")
struct MS2HTMLWaitingEditTests {
    private let cmd = MS2Mods(meta: true)

    /// Typed "!" at the end of "Second", then `key` with `mods` at once, then "?" in the same script call.
    private func secondKey(_ key: String, _ mods: MS2Mods) async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load(ms2Small)
        try await ms2TypeKeyType(page, node: 0, typed: "!", key: key, mods: mods, after: "?")
        await ms2WaitForSources(page, atLeast: 2)
        let writes = page.sources
        #expect(writes.first == "<p>Second!</p>", "clause 2.11: ⌘ key \(key) \(mods): expected the first write \"<p>Second!</p>\" at the key, got \(writes.debugDescription)")
        #expect(writes.count == 2 && writes.last == "<p>Second!?</p>", "clause 2.11: expected the later edit written by 2.1 as \"<p>Second!?</p>\", got \(writes.debugDescription)")
    }

    // clear-clause: html-pages#2.11
    @Test("html-pages#2.11: typing ! at the end of Second and pressing ⌘S at once writes \"<p>Second!</p>\"")
    func commandS() async throws {
        try await secondKey("s", cmd)
    }

    // clear-clause: html-pages#2.11
    @Test("html-pages#2.11: ⌘W and ⌘Q pressed right after typing write the waiting edit at the key")
    func commandWAndQ() async throws {
        try await secondKey("w", cmd)
        try await secondKey("q", cmd)
    }

    // clear-clause: html-pages#2.11
    @Test("html-pages#2.11: ⇧⌘S and ⌥⌘W (every save and close shortcut) write the waiting edit at the key")
    func otherSaveAndCloseShortcuts() async throws {
        try await secondKey("s", MS2Mods(meta: true, shift: true))
        try await secondKey("w", MS2Mods(meta: true, alt: true))
    }

    // clear-clause: html-pages#2.11
    @Test("html-pages#2.11: ⌘S writes the whole source of the document, as 2.1 writes it")
    func writesWholeSource() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load(b3Doc)
        try await ms2TypeKeyType(page, node: 1, typed: "!", key: "s", mods: cmd)
        await ms2WaitForSources(page, atLeast: 1)
        let expected = b3Doc.replacingOccurrences(of: "<p>Second</p>", with: "<p>Second!</p>")
        #expect(page.sources.first == expected, "clause 2.11: expected \(b3Show(expected)), got \(b3Show(page.sources.first))")
    }

    // clear-clause: html-pages#2.11
    @Test("html-pages#2.11: another ⌘ key (⌘C) writes the waiting edit once, at the key, and nothing 120 ms later")
    func writesOnceNoSecondWrite() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load(ms2Small)
        try await ms2TypeKeyType(page, node: 0, typed: "abc", key: "c", mods: cmd)
        await ms2WaitForSources(page, atLeast: 1)
        try await Task.sleep(for: .milliseconds(500))
        #expect(page.sources == ["<p>Secondabc</p>"], "clause 2.11: expected exactly one write [\"<p>Secondabc</p>\"], got \(page.sources.debugDescription)")
    }

    // clear-clause: html-pages#2.11
    @Test("html-pages#2.11: ⌘S with nothing typed since the last write writes nothing")
    func nothingTypedWritesNothing() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load(ms2Small)
        try await ms2Key(page, node: 0, key: "s", mods: cmd)
        try await Task.sleep(for: .milliseconds(400))
        #expect(page.sources.isEmpty, "clause 2.11: expected no write for ⌘S with nothing typed, got \(page.sources.debugDescription)")
    }

    // clear-clause: html-pages#2.11
    @Test("html-pages#2.11: ⌘S after the edit was already written writes nothing more")
    func afterWriteWritesNothing() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load(ms2Small)
        try await B3JS.type(page, at: 0, text: "!")
        await ms2WaitForSources(page, atLeast: 1)
        #expect(page.sources == ["<p>Second!</p>"], "clause 2.11: expected 2.1's write [\"<p>Second!</p>\"], got \(page.sources.debugDescription)")
        try await Task.sleep(for: .milliseconds(300))
        try await ms2Key(page, node: 0, key: "s", mods: cmd)
        try await Task.sleep(for: .milliseconds(400))
        #expect(page.sources.count == 1, "clause 2.11: expected no write for ⌘S after the last write, got \(page.sources.debugDescription)")
    }

    // clear-clause: html-pages#2.11
    @Test("html-pages#2.11: an edit changed back by hand (source unchanged, 2.1) is not written at ⌘S")
    func unchangedEditNotWritten() async throws {
        let page = B3Page()
        defer { page.tearDown() }
        try await page.load(ms2Small)
        try await B3JS.setText(page, node: 0, to: "Other")
        try await B3JS.setText(page, node: 0, to: "Second")
        try await ms2Key(page, node: 0, key: "s", mods: cmd)
        try await Task.sleep(for: .milliseconds(500))
        #expect(page.sources.isEmpty, "clause 2.11: expected no write when the source is unchanged, got \(page.sources.debugDescription)")
    }

    // clear-clause: html-pages#2.11
    @Test("html-pages#2.11: a key with Shift, Option or Control but no ⌘ does not write early")
    func noCommandNoEarlyWrite() async throws {
        for mods in [MS2Mods(shift: true), MS2Mods(alt: true), MS2Mods(ctrl: true), MS2Mods()] {
            let page = B3Page()
            defer { page.tearDown() }
            try await page.load(ms2Small)
            try await ms2TypeKeyType(page, node: 0, typed: "!", key: "s", mods: mods, after: "?")
            await ms2WaitForSources(page, atLeast: 1)
            #expect(page.sources.first == "<p>Second!?</p>", "clause 2.11: key s with \(mods) and no ⌘ must leave the write to 2.1, expected first write \"<p>Second!?</p>\", got \(page.sources.debugDescription)")
        }
    }

    // clear-clause: html-pages#2.11
    @Test("html-pages#2.11: for 100 generated edits and ⌘ keys the first write is the edit as typed before the key (property)")
    func generatedEdits() async throws {
        var rng = B3Rng.fromEnvironment(salt: 211)
        let seed = rng.seed
        let letters = Array("abcdefghijklmnopqrstuvwxyz0123456789")
        func word(_ n: Int, _ rng: inout B3Rng) -> String { String((0..<n).map { _ in letters[rng.int(0...(letters.count - 1))] }) }
        // Keys the editor has no command for: they only reach the app's menus.
        let keys = ["s", "w", "q", "c", "n", "o", "p", "t", "h", "m", "j", "l"]
        let page = B3Page()
        defer { page.tearDown() }
        var failures: [String] = []
        for i in 0..<100 {
            let base = word(rng.int(1...8), &rng)
            let typed = word(rng.int(1...5), &rng)
            let key = rng.pick(keys)
            let mods = MS2Mods(meta: true, shift: rng.chance(50), alt: rng.chance(50), ctrl: rng.chance(50))
            try await page.load("<p>\(base)</p>")
            try await ms2TypeKeyType(page, node: 0, typed: typed, key: key, mods: mods, after: "Z")
            await ms2WaitForSources(page, atLeast: 2)
            let expected = ["<p>\(base)\(typed)</p>", "<p>\(base)\(typed)Z</p>"]
            if page.sources != expected {
                failures.append("case \(i) key ⌘\(key) \(mods): expected \(expected.debugDescription), got \(page.sources.debugDescription)")
            }
        }
        #expect(failures.isEmpty, "clause 2.11: seed \(seed) (set CLEAR_SEED to reproduce): \(failures.prefix(3).joined(separator: "; ")) (\(failures.count) of 100 failed)")
    }

    // The lines below can only be seen in the running app (the file saved, the window closing, the app quitting).

    // clear-clause: html-pages#2.11
    @Test("html-pages#2.11: ⌘S after typing ! at the end of Second saves the file with the !",
          .disabled("BACKLOG: needs a UI scenario test"))
    func fileSavedWithEditOnCommandS() async throws {}

    // clear-clause: html-pages#2.11
    @Test("html-pages#2.11: ⌘W or ⌘Q after typing ! on the page closes or quits without asking, with the ! in the saved file",
          .disabled("BACKLOG: needs a UI scenario test"))
    func fileSavedWithEditOnCloseAndQuit() async throws {}
}
