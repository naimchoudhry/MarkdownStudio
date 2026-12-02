import AppKit
import SwiftUI
import JSONFolding
import JSONFoldingContract

/// T1 of the json-folding spec.
let T1 = "{\n  \"a\": [\n    1,\n    2\n  ],\n  \"b\": {\"c\": 1}\n}"

/// A plain TextKit 1 text view in a scroll view, in a window, with a folding controller to attach.
@MainActor
final class FoldingHarness {
    let textView: NSTextView
    let scrollView: NSScrollView
    let window: NSWindow
    let model: any JSONFoldModelling
    let folding: any JSONFoldingControlling

    init(text: String = T1, attach: Bool = true) {
        _ = NSApplication.shared
        let storage = NSTextStorage(string: text, attributes: [.font: NSFont.monospacedSystemFont(ofSize: 13, weight: .regular)])
        let layout = NSLayoutManager()
        storage.addLayoutManager(layout)
        let container = NSTextContainer(size: NSSize(width: 560, height: CGFloat.greatestFiniteMagnitude))
        container.widthTracksTextView = true
        layout.addTextContainer(container)
        textView = NSTextView(frame: NSRect(x: 0, y: 0, width: 560, height: 400), textContainer: container)
        textView.isRichText = false
        textView.allowsUndo = true
        textView.isVerticallyResizable = true
        textView.autoresizingMask = [.width]
        scrollView = NSScrollView(frame: NSRect(x: 0, y: 0, width: 580, height: 400))
        scrollView.hasVerticalScroller = true
        scrollView.documentView = textView
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 580, height: 400), styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.appearance = NSAppearance(named: .aqua)
        window.contentView = scrollView
        model = JSONFoldingUnit.makeFoldModel(text: text)
        folding = JSONFoldingUnit.makeFolding(model: model)
        if attach { folding.attach(to: textView, in: scrollView) }
        layoutNow()
    }

    func layoutNow() {
        window.contentView?.layoutSubtreeIfNeeded()
        textView.layoutManager?.ensureLayout(for: textView.textContainer!)
    }

    /// Replaces `range` with `s` the way the pane's text view does: tell the folding before and after.
    func edit(_ range: NSRange, with s: String) {
        folding.textWillChange(in: range, replacementLength: (s as NSString).length)
        textView.textStorage!.replaceCharacters(in: range, with: s)
        folding.textDidChange()
        layoutNow()
    }

    /// How many line fragments the layout shows.
    var displayedLineCount: Int {
        let lm = textView.layoutManager!
        lm.ensureLayout(for: textView.textContainer!)
        var n = 0
        lm.enumerateLineFragments(forGlyphRange: NSRange(location: 0, length: lm.numberOfGlyphs)) { _, _, _, _, _ in n += 1 }
        return n
    }

    /// The x of the first glyph in the scroll view's coordinates.
    var textLeft: CGFloat {
        let lm = textView.layoutManager!
        let frag = lm.lineFragmentRect(forGlyphAt: 0, effectiveRange: nil)
        let p = NSPoint(x: textView.textContainerOrigin.x + frag.minX + lm.location(forGlyphAt: 0).x, y: 0)
        return textView.convert(p, to: scrollView).x
    }
}

/// The offset where line `n` of `text` starts and its length without the line feed.
func lineRange(_ n: Int, in text: String) -> NSRange {
    let ns = text as NSString
    var start = 0
    for _ in 0..<n { start = ns.range(of: "\n", range: NSRange(location: start, length: ns.length - start)).upperBound }
    let lf = ns.range(of: "\n", range: NSRange(location: start, length: ns.length - start))
    let end = lf.location == NSNotFound ? ns.length : lf.location
    return NSRange(location: start, length: end - start)
}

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
