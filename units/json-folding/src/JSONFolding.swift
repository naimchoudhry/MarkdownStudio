// clear-implements: json-folding#1.3
// clear-implements: json-folding#2.1
// clear-implements: json-folding#2.2
// clear-implements: json-folding#2.3
// clear-implements: json-folding#2.4
// clear-implements: json-folding#2.5
// clear-implements: json-folding#2.6
// clear-implements: json-folding#2.7
// clear-implements: json-folding#3.1
// clear-implements: json-folding#3.2
// clear-implements: json-folding#4.1
import AppKit
import JSONFoldingContract

/// Folding for JSON files: an object or array that spans several lines can be collapsed to `{…}` or
/// `[…]`, with the arrows in a narrow margin beside the text, or all at once. Only how the text is
/// shown changes; the text itself, and so the file, is untouched.
///
/// Folded text is hidden by the layout manager: its glyphs are generated as null glyphs, and its line
/// breaks take no space, so the closing bracket follows the `…` on the opening line.
final class JSONFolding: NSObject, JSONFoldingControlling, NSLayoutManagerDelegate {
    let model: any JSONFoldModelling
    private(set) weak var textView: NSTextView?
    private weak var scrollView: NSScrollView?
    private var ruler: JSONFoldingRuler?

    init(model: any JSONFoldModelling) {
        self.model = model
    }

    var isAttached: Bool { textView != nil }

    func attach(to textView: NSTextView, in scrollView: NSScrollView) {
        self.textView = textView
        self.scrollView = scrollView
        if !(model.text as NSString).isEqual(to: textView.string) { model.textDidChange(to: textView.string) }
        textView.layoutManager?.delegate = self
        let ruler = JSONFoldingRuler(scrollView: scrollView, folding: self)
        scrollView.verticalRulerView = ruler
        scrollView.hasVerticalRuler = true
        scrollView.rulersVisible = true
        self.ruler = ruler
        foldsDidChange(nil)
    }

    func detach() {
        unfoldAll()
        textView?.layoutManager?.delegate = nil
        scrollView?.rulersVisible = false
        scrollView?.hasVerticalRuler = false
        scrollView?.verticalRulerView = nil
        ruler = nil
        textView = nil
        scrollView = nil
    }

    // MARK: Folding

    func toggle(_ block: JSONBlock) {
        let selection = textView?.selectedRange() ?? NSRange(location: 0, length: 0)
        let newSelection = model.toggle(block, selection: selection)
        foldsDidChange(NSRange(location: block.open, length: block.close - block.open + 1))
        if newSelection != selection { textView?.setSelectedRange(newSelection) }
    }

    /// Folds every block inside the outermost one, so the top level stays open.
    func foldAll() {
        let selection = textView?.selectedRange() ?? NSRange(location: 0, length: 0)
        let newSelection = model.foldAll(selection: selection)
        foldsDidChange(nil)
        if newSelection != selection { textView?.setSelectedRange(newSelection) }
    }

    func unfoldAll() {
        guard !model.folds.isEmpty else { return }
        model.unfoldAll()
        foldsDidChange(nil)
    }

    /// Unfolds whatever hides any of `range`, such as a find match.
    func reveal(_ range: NSRange) {
        if model.reveal(range) { foldsDidChange(nil) }
    }

    /// Clicking a folded block's `…` unfolds it.
    func handleClick(atCharacter characterIndex: Int) -> Bool {
        guard let fold = model.fold(atEllipsis: characterIndex) else { return false }
        toggle(JSONBlock(open: fold.open, close: fold.close, depth: 0))
        return true
    }

    private func foldsDidChange(_ range: NSRange?) {
        guard let textView, let layoutManager = textView.layoutManager else { return }
        let length = (textView.string as NSString).length
        let invalid = range.map { NSIntersectionRange($0, NSRange(location: 0, length: length)) }
            ?? NSRange(location: 0, length: length)
        layoutManager.invalidateGlyphs(forCharacterRange: invalid, changeInLength: 0, actualCharacterRange: nil)
        layoutManager.invalidateLayout(forCharacterRange: invalid, actualCharacterRange: nil)
        textView.needsDisplay = true
        ruler?.needsDisplay = true
    }

    // MARK: Editing

    private var needsFullRefresh = false

    /// Keeps the folds in place as text is inserted or removed around them, and unfolds any block
    /// that the edit touches.
    func textWillChange(in range: NSRange, replacementLength: Int) {
        let count = model.folds.count
        guard count > 0 else { return }
        model.textWillChange(in: range, replacementLength: replacementLength)
        if model.folds.count != count { needsFullRefresh = true }
    }

    func textDidChange() {
        guard let textView else { return }
        let count = model.folds.count
        // Drops folds whose brackets no longer pair up after the edit.
        model.textDidChange(to: textView.string)
        if model.folds.count != count || needsFullRefresh {
            needsFullRefresh = false
            foldsDidChange(nil)
        } else {
            ruler?.needsDisplay = true
        }
    }

    // MARK: Hiding

    /// The outermost fold whose hidden part (between its brackets) contains `index`.
    private static func fold(containing index: Int, in visibleFolds: [JSONFold]) -> JSONFold? {
        var low = 0, high = visibleFolds.count - 1
        while low <= high {
            let mid = (low + high) / 2
            let fold = visibleFolds[mid]
            if index <= fold.open { high = mid - 1 }
            else if index >= fold.close { low = mid + 1 }
            else { return fold }
        }
        return nil
    }

    func layoutManager(_ layoutManager: NSLayoutManager, shouldGenerateGlyphs glyphs: UnsafePointer<CGGlyph>,
                       properties props: UnsafePointer<NSLayoutManager.GlyphProperty>,
                       characterIndexes charIndexes: UnsafePointer<Int>, font aFont: NSFont,
                       forGlyphRange glyphRange: NSRange) -> Int {
        let visibleFolds = model.visibleFolds
        guard !visibleFolds.isEmpty else { return 0 }
        var newGlyphs: [CGGlyph]?
        var newProperties: [NSLayoutManager.GlyphProperty]?
        for index in 0..<glyphRange.length {
            let character = charIndexes[index]
            guard let fold = Self.fold(containing: character, in: visibleFolds) else { continue }
            if newGlyphs == nil {
                newGlyphs = Array(UnsafeBufferPointer(start: glyphs, count: glyphRange.length))
                newProperties = Array(UnsafeBufferPointer(start: props, count: glyphRange.length))
            }
            if character == fold.open + 1 {
                newGlyphs![index] = Self.ellipsisGlyph(in: aFont)
                newProperties![index] = []
            } else {
                newProperties![index] = .null
            }
        }
        guard let newGlyphs, let newProperties else { return 0 }
        layoutManager.setGlyphs(newGlyphs, properties: newProperties, characterIndexes: charIndexes,
                                font: aFont, forGlyphRange: glyphRange)
        return glyphRange.length
    }

    func layoutManager(_ layoutManager: NSLayoutManager, shouldUse action: NSLayoutManager.ControlCharacterAction,
                       forControlCharacterAt charIndex: Int) -> NSLayoutManager.ControlCharacterAction {
        Self.fold(containing: charIndex, in: model.visibleFolds) != nil ? .zeroAdvancement : action
    }

    private static func ellipsisGlyph(in font: NSFont) -> CGGlyph {
        var character = UniChar(String(JSONFoldingAppearance.ellipsis).utf16.first!)
        var glyph: CGGlyph = 0
        CTFontGetGlyphsForCharacters(font as CTFont, &character, &glyph, 1)
        return glyph
    }
}

/// The margin beside a JSON file's text, with an arrow by each block that can be folded.
final class JSONFoldingRuler: NSRulerView {
    private weak var folding: JSONFolding?
    static let width = CGFloat(JSONFoldingAppearance.marginWidth)

    init(scrollView: NSScrollView, folding: JSONFolding) {
        self.folding = folding
        super.init(scrollView: scrollView, orientation: .verticalRuler)
        clientView = scrollView.documentView
        ruleThickness = Self.width
        reservedThicknessForMarkers = 0
        reservedThicknessForAccessoryView = 0
        // Redraw the arrows as the text scrolls or is laid out again (zooming, resizing).
        scrollView.contentView.postsBoundsChangedNotifications = true
        scrollView.documentView?.postsFrameChangedNotifications = true
        let center = NotificationCenter.default
        for (name, object) in [(NSView.boundsDidChangeNotification, scrollView.contentView as NSView?),
                               (NSView.frameDidChangeNotification, scrollView.documentView)] {
            observers.append(center.addObserver(forName: name, object: object, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated { self?.needsDisplay = true }
            })
        }
    }

    private var observers: [NSObjectProtocol] = []

    isolated deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    required init(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var requiredThickness: CGFloat { Self.width }

    private var textView: NSTextView? { clientView as? NSTextView }

    /// Each arrow's block and the rect of its line, in this view's coordinates.
    private func markerRects() -> [(block: JSONBlock, isFolded: Bool, rect: NSRect)] {
        guard let folding, let textView, let layoutManager = textView.layoutManager,
              let container = textView.textContainer else { return [] }
        let visible = textView.visibleRect
        let glyphs = layoutManager.glyphRange(forBoundingRect: visible, in: container)
        let characters = layoutManager.characterRange(forGlyphRange: glyphs, actualGlyphRange: nil)
        return folding.model.markers(in: characters).map { marker in
            let glyph = layoutManager.glyphIndexForCharacter(at: marker.block.open)
            var line = layoutManager.lineFragmentRect(forGlyphAt: glyph, effectiveRange: nil)
            line.origin.y += textView.textContainerOrigin.y
            let top = convert(NSPoint(x: 0, y: line.minY), from: textView).y
            return (marker.block, marker.isFolded, NSRect(x: 0, y: top, width: bounds.width, height: line.height))
        }
    }

    override func draw(_ dirtyRect: NSRect) {
        (textView?.backgroundColor ?? .textBackgroundColor).setFill()
        dirtyRect.intersection(bounds).fill()
        let configuration = NSImage.SymbolConfiguration(pointSize: JSONFoldingAppearance.chevronPointSize, weight: .bold)
            .applying(.init(hierarchicalColor: .secondaryLabelColor))
        for marker in markerRects() where marker.rect.intersects(dirtyRect) {
            let name = marker.isFolded ? JSONFoldingAppearance.foldedSymbolName : JSONFoldingAppearance.unfoldedSymbolName
            guard let image = NSImage(systemSymbolName: name, accessibilityDescription: nil)?
                .withSymbolConfiguration(configuration) else { continue }
            let size = image.size
            image.draw(in: NSRect(x: (bounds.width - size.width) / 2, y: marker.rect.midY - size.height / 2,
                                  width: size.width, height: size.height))
        }
    }

    override func mouseDown(with event: NSEvent) {
        let point = convert(event.locationInWindow, from: nil)
        guard let marker = markerRects().first(where: { $0.rect.minY <= point.y && point.y < $0.rect.maxY }) else { return }
        folding?.toggle(marker.block)
    }

    override func resetCursorRects() {
        addCursorRect(bounds, cursor: .arrow)
    }
}
