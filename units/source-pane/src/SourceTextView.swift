// clear-implements: json-folding#2.4
// clear-implements: source-pane#1.2
// clear-implements: source-pane#1.7
// clear-implements: source-pane#3.5
// clear-implements: source-pane#3.6
import AppKit
import JSONFoldingContract

/// The source pane's text view: the paper background, focus reporting, and clicks on a folded block's `…`.
final class SourceTextView: NSTextView {
    /// Very light gray with a fine paper-like grain in light mode; a touch lighter than the default
    /// text background, with the same grain, in dark mode.
    static let paneBackground: NSColor = {
        let light = NSColor(patternImage: grainImage(base: 0.965, amount: 0.035))
        let dark = NSColor(patternImage: grainImage(base: 0.14, amount: 0.03))
        return NSColor(name: "MarkdownPaneBackground") { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        }
    }()

    /// A seamless tile of random gray speckles around `base`, at 2× resolution so the grain stays fine.
    /// Tagged gamma 2.2 gray, so `base` is the displayed (sRGB) brightness on any display (source-pane#1.7).
    private static func grainImage(base: CGFloat, amount: CGFloat) -> NSImage {
        let pixels = 256
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels,
                                   bitsPerSample: 8, samplesPerPixel: 1, hasAlpha: false, isPlanar: false,
                                   colorSpaceName: .deviceWhite, bytesPerRow: pixels, bitsPerPixel: 8)!
        var seed: UInt32 = 0x9E3779B9
        let data = rep.bitmapData!
        for index in 0..<(pixels * pixels) {
            // xorshift: deterministic, so the texture is identical every launch.
            seed ^= seed << 13; seed ^= seed >> 17; seed ^= seed << 5
            let noise = CGFloat(seed % 1000) / 999 * 2 - 1
            data[index] = UInt8((min(max(base + noise * amount, 0), 1) * 255).rounded())
        }
        let tagged = rep.retagging(with: .genericGamma22Gray) ?? rep
        tagged.size = NSSize(width: pixels / 2, height: pixels / 2)
        let image = NSImage(size: tagged.size)
        image.addRepresentation(tagged)
        return image
    }

    var onBecomeFirstResponder: (() -> Void)?
    weak var folding: (any JSONFoldingControlling)?

    /// Clicking a folded block's `…` unfolds it.
    override func mouseDown(with event: NSEvent) {
        if let folding, event.clickCount == 1, let layoutManager, let textContainer {
            var point = convert(event.locationInWindow, from: nil)
            point.x -= textContainerOrigin.x
            point.y -= textContainerOrigin.y
            var fraction: CGFloat = 0
            let glyph = layoutManager.glyphIndex(for: point, in: textContainer, fractionOfDistanceThroughGlyph: &fraction)
            let glyphRect = layoutManager.boundingRect(forGlyphRange: NSRange(location: glyph, length: 1), in: textContainer)
            if glyphRect.contains(point),
               folding.handleClick(atCharacter: layoutManager.characterIndexForGlyph(at: glyph)) {
                return
            }
        }
        super.mouseDown(with: event)
    }

    /// Inserted text arrives as its characters alone, in the pane's own font, and never as an attachment.
    override func insertText(_ string: Any, replacementRange: NSRange) {
        let characters = (string as? NSAttributedString)?.string ?? (string as? String) ?? ""
        let plain = characters.replacingOccurrences(of: "\u{FFFC}", with: "")
        guard !plain.isEmpty || characters.isEmpty else { return }
        super.insertText(plain, replacementRange: replacementRange)
    }

    override func becomeFirstResponder() -> Bool {
        let accepted = super.becomeFirstResponder()
        if accepted { onBecomeFirstResponder?() }
        return accepted
    }
}

/// The source pane's clip view, which says while it is being resized, so the scrolling that comes with a
/// resize isn't taken for the user's.
final class SourceClipView: NSClipView {
    private(set) var isResizing = false

    override func setFrameSize(_ newSize: NSSize) {
        isResizing = true
        defer { isResizing = false }
        super.setFrameSize(newSize)
    }
}
