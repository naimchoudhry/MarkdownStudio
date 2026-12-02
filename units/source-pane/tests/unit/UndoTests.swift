import AppKit
import Testing
import LinkedScrollingContract
import SourcePane
import SourcePaneContract

/// Records holds, for the source pane's outside-edit rule.
final class HoldRecorder: ScrollCoordinating {
    var isLinked = false
    var holds: [ScrollPane] = []
    func register(_ pane: LineScrollable, as role: ScrollPane) {}
    func pane(_ pane: ScrollPane, didScrollTo line: Double) {}
    func hold(leader pane: ScrollPane, for duration: Duration) { holds.append(pane) }
    func renderedPaneDidReload() {}
}

/// Undo with explicit groups (no event-based grouping), so these checks don't depend on the run loop.
@MainActor
struct UndoTests {
    let scroll = HoldRecorder()
    var reports: [String] { box.reports }
    final class Box { var reports: [String] = [] }
    let box = Box()
    let editor: any SourceEditorControlling
    let window: NSWindow
    let undo: UndoManager

    init() {
        let box = box
        editor = SourcePaneUnit.makeSourceEditor(
            text: "ab", settings: SourcePaneSettings(background: .plain),
            dependencies: SourcePaneDependencies(scrollCoordinator: scroll, textMatcher: LiteralMatcher(), tokenizer: LetTokenizer()),
            onTextChange: { box.reports.append($0) })
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = editor.scrollView
        undo = editor.textView.undoManager!
        undo.groupsByEvent = false
    }

    func grouped(_ body: () -> Void) {
        undo.beginUndoGrouping()
        body()
        undo.endUndoGrouping()
    }

    @Test func typingAndUndoAreReported() {
        window.makeFirstResponder(editor.textView)
        grouped { editor.textView.insertText("c", replacementRange: NSRange(location: 2, length: 0)) }
        #expect(reports == ["abc"])
        undo.undo()
        #expect(reports.last == "ab" && editor.text == "ab")
        #expect(scroll.holds.isEmpty)
    }

    @Test func outsideChangeIsUndoableAndKeepsHistoryThroughSettings() {
        window.makeFirstResponder(editor.textView)
        grouped { editor.update(text: "ab **x**", settings: SourcePaneSettings(background: .plain)) }
        grouped { editor.textView.insertText("!", replacementRange: NSRange(location: 0, length: 0)) }
        editor.update(text: editor.text, settings: SourcePaneSettings(zoom: 1.25, syntaxLanguage: "swift", background: .paper))
        #expect(undo.canUndo)
        undo.undo()
        #expect(editor.text == "ab **x**")
        undo.undo()
        #expect(editor.text == "ab")
        undo.redo()
        #expect(editor.text == "ab **x**")
    }
}

/// Undo with the run loop's own event grouping, as in the app: typing runs merge, a caret move splits them.
@MainActor
struct TypingRunUndoTests {
    let editor: any SourceEditorControlling
    let window: NSWindow

    init() {
        editor = SourcePaneUnit.makeSourceEditor(
            text: "a", settings: SourcePaneSettings(background: .plain),
            dependencies: SourcePaneDependencies(scrollCoordinator: HoldRecorder(), textMatcher: LiteralMatcher(), tokenizer: LetTokenizer()),
            onTextChange: { _ in })
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = editor.scrollView
        window.makeFirstResponder(editor.textView)
    }

    /// Lets the run loop turn, which closes the open undo group.
    func turnRunLoop() {
        let timer = Timer.scheduledTimer(withTimeInterval: 0.001, repeats: false) { _ in }
        RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.02))
        timer.invalidate()
    }
    func type(_ s: String) {
        editor.textView.insertText(s, replacementRange: editor.textView.selectedRange())
        turnRunLoop()
    }
    func undo() { editor.textView.undoManager?.undo(); turnRunLoop() }
    func redo() { editor.textView.undoManager?.redo(); turnRunLoop() }

    @Test func typingRunIsOneStep() {
        editor.textView.setSelectedRange(NSRange(location: 1, length: 0))
        for s in ["b", "c", "d"] { type(s) }
        #expect(editor.text == "abcd")
        undo()
        #expect(editor.text == "a")
        redo()
        #expect(editor.text == "abcd")
    }

    @Test func caretMoveSplitsRuns() {
        editor.textView.setSelectedRange(NSRange(location: 1, length: 0))
        type("b")
        type("c")
        editor.textView.setSelectedRange(NSRange(location: 0, length: 0))
        turnRunLoop()
        type("x")
        #expect(editor.text == "xabc")
        undo()
        #expect(editor.text == "abc")
        undo()
        #expect(editor.text == "a")
    }
}
