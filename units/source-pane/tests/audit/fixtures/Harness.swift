import AppKit
import SwiftUI
import FindReplaceContract
import JSONFoldingContract
import LinkedScrollingContract
import SourcePane
import SourcePaneContract
import SyntaxColouringContract

/// One off-screen source editor in a window, with fakes for everything it talks to.
final class PaneHarness {
    let editor: any SourceEditorControlling
    let window: NSWindow
    let clock = ManualClock()
    let find = FakeFindCoordinator()
    let scroll = FakeScrollCoordinator()
    let tokenizer: any SyntaxTokenizing
    let folding: (any JSONFoldingControlling)?
    private(set) var settings: SourcePaneSettings

    var textView: NSTextView { editor.textView }
    var scrollView: NSScrollView { editor.scrollView }
    var clipView: NSClipView { editor.scrollView.contentView }

    init(text: String = "", settings: SourcePaneSettings = SourcePaneSettings(background: .plain),
         size: NSSize = NSSize(width: 480, height: 320), tokenizer: any SyntaxTokenizing = FakeTokenizer(),
         folding: (any JSONFoldingControlling)? = nil, linked: Bool = false, window appearance: NSAppearance? = NSAppearance(named: .aqua)) {
        _ = NSApplication.shared
        self.settings = settings
        self.tokenizer = tokenizer
        self.folding = folding
        scroll.isLinked = linked
        let deps = SourcePaneDependencies(folding: folding, findCoordinator: find, scrollCoordinator: scroll,
                                          textMatcher: FakeMatcher(), tokenizer: tokenizer, clock: clock)
        let box = ReportBox()
        let ed = SourcePaneUnit.makeSourceEditor(text: text, settings: settings, dependencies: deps,
                                                 onTextChange: { box.texts.append($0) })
        let win = NSWindow(contentRect: NSRect(origin: .zero, size: size), styleMask: [.titled, .resizable],
                           backing: .buffered, defer: false)
        win.isReleasedWhenClosed = false
        win.appearance = appearance
        ed.scrollView.frame = NSRect(origin: .zero, size: size)
        ed.scrollView.autoresizingMask = [.width, .height]
        win.contentView = ed.scrollView
        win.setContentSize(size)
        self.box = box
        self.editor = ed
        self.window = win
        layout()
    }

    private let box: ReportBox
    final class ReportBox { var texts: [String] = [] }
    var reportedTexts: [String] { box.texts }
    func clearReports() { box.texts.removeAll() }

    func layout() {
        window.contentView?.layoutSubtreeIfNeeded()
        textView.layoutManager?.ensureLayout(for: textView.textContainer!)
        scrollView.layoutSubtreeIfNeeded()
    }

    /// Gives the text view keyboard focus.
    func focus() { window.makeFirstResponder(textView) }
    func blur() { window.makeFirstResponder(nil) }

    /// Types `s` at the selection, or replaces `range`, the way the keyboard does.
    func type(_ s: String, replacing range: NSRange? = nil) {
        textView.insertText(s, replacementRange: range ?? textView.selectedRange())
    }

    /// Ends the open undo group the way the run loop does between events: by letting the run loop turn (ending it
    /// by hand would make the run loop's own end crash).
    func closeUndoGroup() {
        let timer = Timer.scheduledTimer(withTimeInterval: 0.001, repeats: false) { _ in }
        RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.02))
        timer.invalidate()
    }
    func undo() { closeUndoGroup(); textView.undoManager?.undo(); closeUndoGroup() }
    func redo() { closeUndoGroup(); textView.undoManager?.redo(); closeUndoGroup() }

    /// Applies settings the way a SwiftUI update does, keeping the text the pane already has.
    func apply(_ s: SourcePaneSettings) {
        settings = s
        editor.update(text: editor.text, settings: s)
    }
    /// Applies a text change that comes from elsewhere.
    func applyOutside(_ text: String) { editor.update(text: text, settings: settings); layout() }

    /// Scrolls the clip view directly (what a user's scrolling does) to `y`.
    func scrollUser(toY y: CGFloat) {
        clipView.scroll(to: NSPoint(x: 0, y: y))
        scrollView.reflectScrolledClipView(clipView)
    }
    var scrollY: CGFloat { clipView.bounds.origin.y }
    var maxScrollY: CGFloat { max(0, textView.frame.height - clipView.bounds.height) }

    /// Moves the clock forward until colouring that was scheduled or running has finished.
    func settleColouring(maxSteps: Int = 600) async {
        var done = false
        let editor = self.editor
        let task = Task { await editor.colouringSettled(); done = true }
        var steps = 0
        while !done && steps < maxSteps {
            await Task.yield()
            clock.advance(by: .milliseconds(1))
            steps += 1
            if steps % 50 == 0 { try? await Task.sleep(for: .milliseconds(1)) }
        }
        if done { await task.value } else { task.cancel() }
    }

    /// Lets the colouring pause pass `ms` milliseconds, in one step.
    func advance(_ ms: Int) async {
        clock.advance(by: .milliseconds(ms))
        for _ in 0..<5 { await Task.yield() }
    }

    func syntaxKindColour(_ kind: SyntaxTokenKind) -> SyntaxColour { SyntaxColourTable.colours[kind]! }
}

/// A text of `count` lines "line 0", "line 1", … each one row tall in a wide pane.
func numberedLines(_ count: Int) -> String { (0..<count).map { "line \($0)" }.joined(separator: "\n") }

/// The font the pane must show at `zoom`.
func expectedFont(zoom: Double) -> NSFont { NSFont.monospacedSystemFont(ofSize: 13 * zoom, weight: .regular) }

/// What copying the text view's selection puts on a private pasteboard as plain text, or nil when nothing is
/// written. (A plain-text NSTextView writes the legacy string type, so ask it for the types it offers.)
@MainActor
func copiedText(from textView: NSTextView) -> (text: String?, pasteboard: NSPasteboard) {
    let pb = NSPasteboard(name: NSPasteboard.Name("clear-audit-\(UUID().uuidString)"))
    pb.clearContents()
    _ = textView.writeSelection(to: pb, types: textView.writablePasteboardTypes)
    for t in pb.types ?? [] { if let s = pb.string(forType: t) { return (s, pb) } }
    return (nil, pb)
}
