// clear-contract: json-folding
import AppKit

/// Folding for one JSON text view, attached by the source pane while the file is JSON.
public protocol JSONFoldingControlling: AnyObject {
    var isAttached: Bool { get }
    func attach(to textView: NSTextView, in scrollView: NSScrollView)
    func detach()
    func foldAll()
    func unfoldAll()
    /// Unfolds whatever hides any part of `range` (a find match), in UTF-16 offsets.
    func reveal(_ range: NSRange)
    /// Called by the text view before and after every edit, so folds follow the text.
    func textWillChange(in range: NSRange, replacementLength: Int)
    func textDidChange()
    /// Whether a single click at `characterIndex` hit a folded block's `…` and unfolded it.
    func handleClick(atCharacter characterIndex: Int) -> Bool
}
