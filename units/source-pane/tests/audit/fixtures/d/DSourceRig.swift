// An off-screen source editor with fake find and scroll coordinators.
import AppKit
import Foundation
import FindReplace
import FindReplaceContract
import JSONFoldingContract
import LinkedScrollingContract
import SourcePane
import SourcePaneContract
import SyntaxColouring

final class DFakeFindCoordinator: FindCoordinating {
    var engines: [FindTarget: any FindEngine] = [:]
    var updates: [FindResult] = []
    var activations: [FindTarget] = []

    func engine(_ engine: any FindEngine, didUpdate result: FindResult) { updates.append(result) }
    func paneDidBecomeActive(_ pane: FindTarget) { activations.append(pane) }
    func register(_ engine: any FindEngine, for pane: FindTarget) { engines[pane] = engine }
}

final class DFakeScrollCoordinator: ScrollCoordinating {
    var isLinked = true
    private(set) var registered: [ScrollPane: any LineScrollable] = [:]
    private(set) var reports: [(pane: ScrollPane, line: Double)] = []
    private(set) var holds: [(pane: ScrollPane, duration: Duration)] = []
    private(set) var reloads = 0

    func register(_ pane: any LineScrollable, as role: ScrollPane) { registered[role] = pane }
    func pane(_ pane: ScrollPane, didScrollTo line: Double) { reports.append((pane, line)) }
    func hold(leader pane: ScrollPane, for duration: Duration) { holds.append((pane, duration)) }
    func renderedPaneDidReload() { reloads += 1 }
    func clear() { reports = []; holds = [] }
}

final class DTextLog {
    var texts: [String] = []
}

final class DSourceRig {
    let editor: any SourceEditorControlling
    let window: NSWindow
    let find = DFakeFindCoordinator()
    let scroll = DFakeScrollCoordinator()
    let log = DTextLog()
    let matcher = FindReplaceUnit.makeTextMatcher()
    let settings: SourcePaneSettings

    init(text: String, language: String? = nil, folding: (any JSONFoldingControlling)? = nil,
         size: CGSize = CGSize(width: 600, height: 300), focused: Bool = false) {
        _ = NSApplication.shared
        settings = SourcePaneSettings(zoom: 1, syntaxLanguage: language, background: .plain)
        let dependencies = SourcePaneDependencies(folding: folding, findCoordinator: find, scrollCoordinator: scroll,
                                                  textMatcher: matcher, tokenizer: SyntaxColouringUnit.makeTokenizer())
        let log = self.log
        editor = SourcePaneUnit.makeSourceEditor(text: text, settings: settings, dependencies: dependencies, onTextChange: { log.texts.append($0) })
        window = NSWindow(contentRect: CGRect(origin: .zero, size: size), styleMask: [.titled, .resizable], backing: .buffered, defer: false)
        window.contentView = editor.scrollView
        window.orderBack(nil)
        layout()
        // AppKit gives a text view in a window focus on its own; start without it unless asked.
        window.makeFirstResponder(nil)
        find.activations.removeAll()
        scroll.clear()
        if focused { window.makeFirstResponder(editor.textView) }
    }

    func layout() {
        window.layoutIfNeeded()
        if let lm = editor.textView.layoutManager, let tc = editor.textView.textContainer { lm.ensureLayout(for: tc) }
    }

    func close() {
        editor.tearDown()
        window.orderOut(nil)
    }

    var clip: NSClipView { editor.scrollView.contentView }
    var scrollY: CGFloat { clip.bounds.origin.y }
    var maxScrollY: CGFloat { max(0, editor.textView.frame.height - clip.bounds.height) }

    /// What a user scroll does to the view: moves the clip view.
    func userScroll(toY y: CGFloat, x: CGFloat = 0) {
        clip.scroll(to: NSPoint(x: x, y: y))
        editor.scrollView.reflectScrolledClipView(clip)
    }

    /// Top and height of source line `n` (all its wrapped rows), in the text view's coordinates.
    func lineGeometry(_ n: Int) -> (top: CGFloat, height: CGFloat) {
        let text = editor.text as NSString
        let starts = SourcePaneUnit.lineStarts(in: editor.text)
        let start = starts[n]
        let end = n + 1 < starts.count ? starts[n + 1] - 1 : text.length
        let lm = editor.textView.layoutManager!, tc = editor.textView.textContainer!
        let glyphs = lm.glyphRange(forCharacterRange: NSRange(location: start, length: max(end - start, 1)), actualCharacterRange: nil)
        let rect = lm.boundingRect(forGlyphRange: glyphs, in: tc)
        return (rect.minY + editor.textView.textContainerOrigin.y, rect.height)
    }

    /// Whether the character range is inside the visible part of the text view.
    func isVisible(_ range: NSRange) -> Bool {
        let lm = editor.textView.layoutManager!, tc = editor.textView.textContainer!
        let glyphs = lm.glyphRange(forCharacterRange: range, actualCharacterRange: nil)
        var rect = lm.boundingRect(forGlyphRange: glyphs, in: tc)
        rect.origin.y += editor.textView.textContainerOrigin.y
        return editor.textView.visibleRect.intersects(rect)
    }

    /// The background colour drawn behind the character at `index`: a layout-manager temporary attribute, or a
    /// background attribute of the text storage (the contract gives no highlight accessor).
    func highlightColour(at index: Int) -> NSColor? {
        let tv = editor.textView
        if let c = tv.layoutManager?.temporaryAttribute(.backgroundColor, atCharacterIndex: index, effectiveRange: nil) as? NSColor { return c }
        if let storage = tv.textStorage, index < storage.length,
           let c = storage.attribute(.backgroundColor, at: index, effectiveRange: nil) as? NSColor { return c }
        return nil
    }
}

func dRGBA(_ colour: NSColor) -> [Double] {
    let c = colour.usingColorSpace(.deviceRGB) ?? colour
    return [Double(c.redComponent), Double(c.greenComponent), Double(c.blueComponent), Double(c.alphaComponent)]
}

func dSameColour(_ a: NSColor?, _ b: NSColor) -> Bool {
    guard let a else { return false }
    return zip(dRGBA(a), dRGBA(b)).allSatisfy { abs($0 - $1) < 0.02 }
}

/// Lets the main run loop turn, so an undo group closes as it does between user actions.
func dSpinRunLoop(_ seconds: TimeInterval = 0.02) {
    RunLoop.current.run(until: Date(timeIntervalSinceNow: seconds))
}

func dLines(_ count: Int, wrapEvery: Int? = nil) -> String {
    (0..<count).map { i in
        if let w = wrapEvery, i % w == 0 { return "Line \(i): " + String(repeating: "wrapped words fill the row ", count: 12) }
        return "Line \(i) text"
    }.joined(separator: "\n")
}
