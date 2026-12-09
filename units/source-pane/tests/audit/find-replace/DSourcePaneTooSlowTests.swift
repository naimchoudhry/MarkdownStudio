// find-replace#4.7, 6.7: the source pane when its TextMatching stops a search for running too long (9.15).
import AppKit
import Foundation
import Testing
import FindReplaceContract
import FindReplace
import SourcePane
import SourcePaneContract
import SyntaxColouring

/// A matcher that works as the real one does until told to throw `.tooSlow` for regular-expression searches.
nonisolated final class DSlowMatcher: TextMatching, @unchecked Sendable {
    private let real: any TextMatching
    private let lock = NSLock()
    private var flags = (matches: false, replacementText: false, replacingAll: false)
    private var stopSearchAfterReplacingAll = false

    init(real: any TextMatching) { self.real = real }

    func set(matches: Bool = false, replacementText: Bool = false, replacingAll: Bool = false, stopSearchAfterReplacingAll: Bool = false) {
        lock.lock(); defer { lock.unlock() }
        flags = (matches, replacementText, replacingAll)
        self.stopSearchAfterReplacingAll = stopSearchAfterReplacingAll
    }

    private var current: (matches: Bool, replacementText: Bool, replacingAll: Bool) {
        lock.lock(); defer { lock.unlock() }
        return flags
    }

    func matches(of search: FindSearch, in text: String) throws(FindError) -> [NSRange] {
        if search.isRegex && current.matches { throw .tooSlow }
        return try real.matches(of: search, in: text)
    }

    func replacementText(forMatchAt range: NSRange, in text: String, search: FindSearch, replacement: String) throws(FindError) -> String {
        if search.isRegex && current.replacementText { throw .tooSlow }
        return try real.replacementText(forMatchAt: range, in: text, search: search, replacement: replacement)
    }

    func replacingAll(of search: FindSearch, in text: String, with replacement: String) throws(FindError) -> (text: String, count: Int) {
        if search.isRegex && current.replacingAll { throw .tooSlow }
        let done = try real.replacingAll(of: search, in: text, with: replacement)
        lock.lock(); defer { lock.unlock() }
        if search.isRegex && stopSearchAfterReplacingAll { flags.matches = true }
        return done
    }
}

/// An off-screen source editor whose matcher is a `DSlowMatcher`.
final class DSlowRig {
    let editor: any SourceEditorControlling
    let window: NSWindow
    let find = DFakeFindCoordinator()
    let log = DTextLog()
    let matcher = DSlowMatcher(real: FindReplaceUnit.makeTextMatcher())

    init(text: String) {
        _ = NSApplication.shared
        let settings = SourcePaneSettings(zoom: 1, syntaxLanguage: nil, background: .plain)
        let dependencies = SourcePaneDependencies(findCoordinator: find, textMatcher: matcher, tokenizer: SyntaxColouringUnit.makeTokenizer())
        let log = self.log
        editor = SourcePaneUnit.makeSourceEditor(text: text, settings: settings, dependencies: dependencies, onTextChange: { log.texts.append($0) })
        window = NSWindow(contentRect: CGRect(x: 0, y: 0, width: 600, height: 300), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.contentView = editor.scrollView
        window.orderBack(nil)
        window.layoutIfNeeded()
    }

    func close() {
        editor.tearDown()
        window.orderOut(nil)
    }

    /// Whether any character of the text has a highlight behind it.
    var hasHighlights: Bool {
        let tv = editor.textView
        return (0..<(editor.text as NSString).length).contains { index in
            if tv.layoutManager?.temporaryAttribute(.backgroundColor, atCharacterIndex: index, effectiveRange: nil) != nil { return true }
            if let storage = tv.textStorage, index < storage.length, storage.attribute(.backgroundColor, at: index, effectiveRange: nil) != nil { return true }
            return false
        }
    }
}

@Suite("find-replace source pane, search took too long")
struct DSourcePaneTooSlowTests {
    private let message = "Search took too long"

    private func expectStopped(_ result: FindResult, _ clause: String, _ context: String) {
        #expect(result.error == message && result.count == 0 && result.current == -1,
                "clause \(clause): \(context) expected error \(message.debugDescription), count 0, current -1, got \(result)")
    }

    // clear-clause: find-replace#4.7
    @Test("find-replace#4.7: a search the matcher stops reports \"Search took too long\" with no matches and no highlights")
    func searchStopped() async {
        let r = DSlowRig(text: "cat dog cat"); defer { r.close() }
        let first = await r.editor.find(dSearch("cat"))
        #expect(first.count == 2 && r.hasHighlights, "clause 4.7 premise: 2 matches highlighted, got \(first)")
        r.matcher.set(matches: true)
        let slow = await r.editor.find(dSearch("c(a)t", regex: true))
        expectStopped(slow, "4.7", "a stopped search")
        #expect(!r.hasHighlights, "clause 4.7: the previous query's highlights must be gone")
        #expect(r.editor.text == "cat dog cat", "clause 4.7: the text must not change, got \(r.editor.text.debugDescription)")
    }

    // clear-clause: find-replace#4.7, find-replace#9.12
    @Test("find-replace#4.7: a literal search is never reported as too slow, and the next search that finishes clears the error")
    func searchRecovers() async {
        let r = DSlowRig(text: "cat dog cat"); defer { r.close() }
        r.matcher.set(matches: true, replacementText: true, replacingAll: true)
        let slow = await r.editor.find(dSearch("c(a)t", regex: true))
        expectStopped(slow, "4.7", "a stopped search")
        let literal = await r.editor.find(dSearch("cat"))
        #expect(literal.error == nil && literal.count == 2, "clause 9.12/4.7: a literal search expected 2 matches and no error, got \(literal)")
        r.matcher.set()
        let again = await r.editor.find(dSearch("c(a)t", regex: true))
        #expect(again.error == nil && again.count == 2, "clause 4.7: once the search finishes, expected 2 matches and no error, got \(again)")
    }

    // clear-clause: find-replace#4.7
    @Test("find-replace#4.7: after an edit, a re-run search the matcher stops is reported to the find bar as \"Search took too long\"")
    func rerunStopped() async {
        let r = DSlowRig(text: "cat dog cat"); defer { r.close() }
        _ = await r.editor.find(dSearch("c(a)t", regex: true))
        r.matcher.set(matches: true)
        r.find.updates.removeAll()
        r.editor.update(text: "cat dog cat cat", settings: SourcePaneSettings(zoom: 1, syntaxLanguage: nil, background: .plain))
        let ok = await dWait { !r.find.updates.isEmpty }
        #expect(ok, "clause 4.7/12.1: expected the re-run result reported to the find bar")
        if let last = r.find.updates.last { expectStopped(last, "4.7", "the re-run search") }
    }

    // clear-clause: find-replace#6.7
    @Test("find-replace#6.7: Replace All stopped in replacingAll leaves the text as it was and reports the error, with no count of replacements")
    func replaceAllStopped() async {
        let text = "cat dog cat"
        let r = DSlowRig(text: text); defer { r.close() }
        let found = await r.editor.find(dSearch("c(a)t", regex: true))
        #expect(found.count == 2, "clause 6.7 premise: 2 matches, got \(found)")
        r.matcher.set(replacingAll: true)
        let result = await r.editor.replaceAll(with: "x")
        expectStopped(result, "6.7", "Replace All")
        #expect(result.replaced == nil, "clause 6.7: expected no replaced count (no status message), got \(String(describing: result.replaced))")
        #expect(r.editor.text == text && r.editor.textView.string == text, "clause 6.7: the text expected unchanged, got \(r.editor.text.debugDescription)")
        #expect(r.log.texts.isEmpty, "clause 6.7: no change expected to be reported, got \(r.log.texts)")
    }

    // clear-clause: find-replace#6.7
    @Test("find-replace#6.7: Replace All with every matcher function stopped replaces nothing, however the pane searches")
    func replaceAllEverythingStopped() async {
        let text = "cat dog cat"
        let r = DSlowRig(text: text); defer { r.close() }
        _ = await r.editor.find(dSearch("c(a)t", regex: true))
        r.matcher.set(matches: true, replacementText: true, replacingAll: true)
        let result = await r.editor.replaceAll(with: "x")
        expectStopped(result, "6.7", "Replace All")
        #expect(result.replaced == nil, "clause 6.7: expected no replaced count, got \(String(describing: result.replaced))")
        #expect(r.editor.text == text && r.log.texts.isEmpty, "clause 6.7: expected nothing replaced, got \(r.editor.text.debugDescription) \(r.log.texts)")
    }

    // clear-clause: find-replace#6.7, find-replace#4.7, find-replace#6.3
    @Test("find-replace#6.7: a search stopped after Replace All replaced keeps the new text, reports the error and still the count")
    func searchStoppedAfterReplaceAll() async {
        let r = DSlowRig(text: "cat dog cat"); defer { r.close() }
        _ = await r.editor.find(dSearch("c(a)t", regex: true))
        r.matcher.set(stopSearchAfterReplacingAll: true)
        let result = await r.editor.replaceAll(with: "x")
        #expect(r.editor.text == "x dog x", "clause 6.7: the replacement was made, expected \"x dog x\", got \(r.editor.text.debugDescription)")
        expectStopped(result, "6.7/4.7", "the search after Replace All")
        #expect(result.replaced == 2, "clause 6.3: expected the count of 2 replaced to stay, got \(String(describing: result.replaced))")
    }

    // clear-clause: find-replace#6.7
    @Test("find-replace#6.7: Replace stopped in replacementText leaves the text as it was and reports the error")
    func replaceStopped() async {
        let text = "cat dog cat"
        let r = DSlowRig(text: text); defer { r.close() }
        let found = await r.editor.find(dSearch("c(a)t", regex: true))
        #expect(found.count == 2, "clause 6.7 premise: 2 matches, got \(found)")
        r.matcher.set(replacementText: true)
        let result = await r.editor.replaceMatch(at: 0, with: "x$1")
        expectStopped(result, "6.7", "Replace")
        #expect(r.editor.text == text && r.editor.textView.string == text, "clause 6.7: the text expected unchanged, got \(r.editor.text.debugDescription)")
        #expect(r.log.texts.isEmpty, "clause 6.7: no change expected to be reported, got \(r.log.texts)")
    }

    // clear-clause: find-replace#6.7
    @Test("find-replace#6.7: Replace with every matcher function stopped replaces nothing, however the pane searches")
    func replaceEverythingStopped() async {
        let text = "cat dog cat"
        let r = DSlowRig(text: text); defer { r.close() }
        _ = await r.editor.find(dSearch("c(a)t", regex: true))
        r.matcher.set(matches: true, replacementText: true, replacingAll: true)
        let result = await r.editor.replaceMatch(at: 1, with: "x")
        expectStopped(result, "6.7", "Replace")
        #expect(r.editor.text == text && r.log.texts.isEmpty, "clause 6.7: expected nothing replaced, got \(r.editor.text.debugDescription) \(r.log.texts)")
    }

    // clear-clause: find-replace#4.7, find-replace#9.15
    @Test("find-replace#4.7: with the real matcher, `^+?é` over \"x\" ends after about 5 seconds with \"Search took too long\"")
    func exampleRealMatcher() async {
        let r = DSourceRig(text: "x"); defer { r.close() }
        let start = ContinuousClock.now
        let result = await r.editor.find(dSearch("^+?é", regex: true))
        let d = ContinuousClock.now - start
        let seconds = Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18
        expectStopped(result, "4.7", "`^+?é` over \"x\"")
        #expect(seconds >= 4.0 && seconds < 15.0, "clause 4.7/9.15: expected the search to stop after about 5 s (between 4 and 15), took \(seconds) s")
        #expect(r.editor.text == "x", "clause 4.7: the text must not change, got \(r.editor.text.debugDescription)")
    }
}
