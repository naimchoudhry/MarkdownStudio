// clear-contract: json-folding
import AppKit
import SwiftUI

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

// MARK: - Model and entry point (added by the drafter, group C)

/// The syntax language name (as the source pane receives it) of the files that fold: `.json`, `.jsonc`,
/// `.json5` and `.geojson` files all have this language.
nonisolated public enum JSONFoldingLanguage {
    public static let name = "json"
}

/// An object or array whose brackets are on different lines (json-folding#1.2). Offsets are UTF-16, as
/// `NSString` uses.
nonisolated public struct JSONBlock: Hashable, Sendable {
    /// The offset of the opening `{` or `[`.
    public let open: Int
    /// The offset of the closing `}` or `]`.
    public let close: Int
    /// How many brackets enclose it: 0 for a top-level block.
    public let depth: Int

    public init(open: Int, close: Int, depth: Int) {
        self.open = open
        self.close = close
        self.depth = depth
    }
}

/// A folded block, by its bracket offsets. Its `…` is drawn in place of the character at `open + 1`; the
/// characters from `open + 2` to `close - 1` are hidden (json-folding#2.2).
nonisolated public struct JSONFold: Hashable, Sendable {
    public let open: Int
    public let close: Int

    public init(open: Int, close: Int) {
        self.open = open
        self.close = close
    }
}

/// A chevron in the folding margin: the block it toggles and whether that block is folded.
nonisolated public struct JSONFoldMarker: Equatable, Sendable {
    public let block: JSONBlock
    public let isFolded: Bool

    public init(block: JSONBlock, isFolded: Bool) {
        self.block = block
        self.isFolded = isFolded
    }
}

/// How folding looks (json-folding#1.3, #2.2).
nonisolated public enum JSONFoldingAppearance {
    /// The width of the margin beside the text, in points.
    public static let marginWidth: Double = 16
    /// Drawn in place of a folded block's contents.
    public static let ellipsis: Character = "\u{2026}"
    /// SF Symbols for the margin's chevrons.
    public static let unfoldedSymbolName = "chevron.down"
    public static let foldedSymbolName = "chevron.right"
    /// The chevrons' point size; they are bold, in the secondary label colour.
    public static let chevronPointSize: Double = 10
}

/// The Fold All and Unfold All buttons in a JSON file's pane header (json-folding#2.5).
nonisolated public enum JSONFoldingHeaderButtons {
    public static let foldAllTitle = "Fold All"
    public static let foldAllSymbolName = "arrow.down.right.and.arrow.up.left"
    public static let foldAllHelp = "Collapse every object and array inside the top level"
    public static let unfoldAllTitle = "Unfold All"
    public static let unfoldAllSymbolName = "arrow.up.left.and.arrow.down.right"
    public static let unfoldAllHelp = "Expand every collapsed object and array"
}

/// The folding state of one JSON text, without any view: which blocks exist, which are folded, what is hidden,
/// and how folds follow edits. `JSONFoldingControlling` draws and drives one of these.
public protocol JSONFoldModelling: AnyObject {
    /// The text the blocks were found in: the one the model was made with, or the last `textDidChange(to:)`.
    var text: String { get }
    /// Every block in `text`, in order of their opening brackets (json-folding#1.2).
    var blocks: [JSONBlock] { get }
    /// Every folded block, in order of their opening brackets, including folds inside other folds.
    var folds: [JSONFold] { get }
    /// The outermost folds, in order: the ones that decide what is hidden.
    var visibleFolds: [JSONFold] { get }
    /// The chevrons for blocks whose opening bracket lies in `characterRange` (json-folding#1.3).
    func markers(in characterRange: NSRange) -> [JSONFoldMarker]
    /// Folds `block`, or unfolds it if it is folded. Returns the selection to show afterwards: `selection`, or
    /// moved out of the newly folded block (json-folding#2.6).
    func toggle(_ block: JSONBlock, selection: NSRange) -> NSRange
    /// Folds every block inside the top level (json-folding#2.5). Returns the selection to show afterwards.
    func foldAll(selection: NSRange) -> NSRange
    func unfoldAll()
    /// Unfolds every fold that hides any of `range` (json-folding#4.1). Returns whether anything unfolded.
    func reveal(_ range: NSRange) -> Bool
    /// Before an edit that replaces `range` (in the old text) with `replacementLength` UTF-16 units
    /// (json-folding#3.1).
    func textWillChange(in range: NSRange, replacementLength: Int)
    /// After an edit: finds the blocks again and drops folds that no longer match one (json-folding#3.2).
    func textDidChange(to text: String)
    /// Whether the character at `index` is hidden by a fold. A fold's `…` (at `open + 1`) is not hidden.
    func isHidden(_ index: Int) -> Bool
    /// The visible fold whose `…` is drawn at `index`, if any.
    func fold(atEllipsis index: Int) -> JSONFold?
}

/// What the builder's `public enum JSONFoldingUnit: JSONFoldingEntryPoint` provides.
public protocol JSONFoldingEntryPoint {
    /// Folding with a fresh model, for the source pane of a JSON file.
    static func makeFolding() -> any JSONFoldingControlling
    /// Folding that drives `model`, so the evidence can watch its state.
    static func makeFolding(model: any JSONFoldModelling) -> any JSONFoldingControlling
    /// A model for `text`, with nothing folded.
    static func makeFoldModel(text: String) -> any JSONFoldModelling
    /// The Fold All and Unfold All buttons for the pane header of a JSON file (json-folding#2.5).
    static func makeHeaderButtons(folding: any JSONFoldingControlling) -> AnyView
}
