// clear-contract: source-pane, syntax-colouring, json-folding
import AppKit
import SwiftUI
import FindReplaceContract
import JSONFoldingContract
import LinkedScrollingContract
import SyntaxColouringContract

/// The source pane's background (source-pane#1.7).
nonisolated public enum SourcePaneBackground: String, CaseIterable, Sendable {
    /// Markdown and HTML documents: a very light gray with a fine paper-like grain (in dark mode, a little
    /// lighter than the default text background, with the same grain).
    case paper
    /// Other text and code files: the system text background (white in light mode).
    case plain
}

/// What the pane shows, set by the window and changed while it's open.
nonisolated public struct SourcePaneSettings: Equatable, Sendable {
    /// The zoom factor; the font size is `SourcePaneLayout.baseFontSize * zoom`.
    public var zoom: Double
    /// The tokenizer language to colour the text as (a name or alias, such as "swift" or "html"), or nil for
    /// none. "json" also turns on folding when `SourcePaneDependencies.folding` is set.
    public var syntaxLanguage: String?
    public var background: SourcePaneBackground

    public init(zoom: Double = 1.0, syntaxLanguage: String? = nil, background: SourcePaneBackground) {
        self.zoom = zoom
        self.syntaxLanguage = syntaxLanguage
        self.background = background
    }
}

/// What the pane works with. The coordinators and folding are owned by the window; the pane holds them weakly.
public struct SourcePaneDependencies {
    /// Folding for JSON files, attached while `syntaxLanguage` is "json" (json-folding#1.1). Nil for panes that
    /// never fold (the Markdown and HTML panes).
    public var folding: (any JSONFoldingControlling)?
    /// The window's find bar: the pane registers as its `.source` engine and reports focus.
    public var findCoordinator: (any FindCoordinating)?
    /// The window's linked-scrolling coordinator: the pane registers as its `.source` pane.
    public var scrollCoordinator: (any ScrollCoordinating)?
    /// The matching rules of find & replace, used by the pane's `FindEngine`.
    public var textMatcher: any TextMatching
    public var tokenizer: any SyntaxTokenizing
    /// Times the pause before recolouring (syntax-colouring#3.3).
    public var clock: any Clock<Duration>

    public init(folding: (any JSONFoldingControlling)? = nil, findCoordinator: (any FindCoordinating)? = nil,
                scrollCoordinator: (any ScrollCoordinating)? = nil, textMatcher: any TextMatching,
                tokenizer: any SyntaxTokenizing, clock: any Clock<Duration> = ContinuousClock()) {
        self.folding = folding
        self.findCoordinator = findCoordinator
        self.scrollCoordinator = scrollCoordinator
        self.textMatcher = textMatcher
        self.tokenizer = tokenizer
        self.clock = clock
    }
}

/// Fixed sizes and timings of the pane.
nonisolated public enum SourcePaneLayout {
    /// The font size at zoom 1.0, in points (source-pane#1.5).
    public static let baseFontSize: Double = 13
    /// Space between the pane's edges and the text, in points (source-pane#1.6).
    public static let horizontalInset: Double = 12
    public static let verticalInset: Double = 16
    /// The text container's padding at the start and end of each line, added to `horizontalInset` (source-pane#1.6).
    public static let linePadding: Double = 5
    /// How long typing must pause before the text is coloured again (syntax-colouring#3.3).
    public static let colouringPause: Duration = .milliseconds(80)
    /// The same, for texts longer than `SyntaxColouringLimits.backgroundTokenizingLength`.
    public static let largeTextColouringPause: Duration = .milliseconds(400)
    /// How long the rendered pane leads after an edit arrives while the user works elsewhere (source-pane#3.7).
    public static let renderedLeadAfterOutsideEdit: Duration = .milliseconds(500)
}

/// The single edit that turns one text into another (source-pane#2.1). Offsets are UTF-16 units.
nonisolated public struct SourceTextReplacement: Equatable, Sendable {
    /// The range in the old text that is replaced.
    public let range: NSRange
    /// The range in the new text that replaces it.
    public let replacementRange: NSRange

    public init(range: NSRange, replacementRange: NSRange) {
        self.range = range
        self.replacementRange = replacementRange
    }
}

/// One source editor: an `NSTextView` (TextKit 1) in an `NSScrollView`. The view from `makeSourceEditorView`
/// drives one of these; the evidence can make one off-screen (put `scrollView` in a window to give it a size and
/// focus).
public protocol SourceEditorControlling: FindEngine, LineScrollable {
    var scrollView: NSScrollView { get }
    /// The scroll view's document view.
    var textView: NSTextView { get }
    /// The pane's current text.
    var text: String { get }
    /// What the view does on every SwiftUI update: shows `text` if it differs (source-pane#2.1) and applies
    /// `settings`. Text applied here is not reported back through `onTextChange`.
    func update(text: String, settings: SourcePaneSettings)
    /// The syntax colour drawn at the character at `index`, or nil when it has the default text colour.
    func syntaxColour(atCharacter index: Int) -> SyntaxColour?
    /// Returns once colouring that was scheduled or running when it was called has been applied or discarded.
    func colouringSettled() async
    /// Stops observing scrolling and lets go of the coordinators, as when the pane is removed.
    func tearDown()
}

/// What the builder's `public enum SourcePaneUnit: SourcePaneEntryPoint` provides.
public protocol SourcePaneEntryPoint {
    /// The source pane for a window: the Markdown pane, the HTML pane, or the only pane of a text or code file.
    static func makeSourceEditorView(text: Binding<String>, settings: SourcePaneSettings,
                                     dependencies: SourcePaneDependencies) -> AnyView
    /// A source editor showing `text`. `onTextChange` receives the whole text after each change made in the
    /// pane (source-pane#1.1).
    static func makeSourceEditor(text: String, settings: SourcePaneSettings, dependencies: SourcePaneDependencies,
                                 onTextChange: @escaping @MainActor (String) -> Void) -> any SourceEditorControlling
    /// The minimal single replacement from `old` to `new`, or nil when they are equal (source-pane#2.1).
    static func minimalReplacement(from old: String, to new: String) -> SourceTextReplacement?
    /// The UTF-16 offset at which each line of `text` starts (source-pane#3.1).
    static func lineStarts(in text: String) -> [Int]
    /// The line (from 0) containing the character at UTF-16 offset `index`, given `lineStarts` (source-pane#3.2).
    static func line(atCharacter index: Int, lineStarts: [Int]) -> Int
}
