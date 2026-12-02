// clear-contract: document-window
import AppKit
import Combine
import SwiftUI

// MARK: - What the window shows

/// What a document window holds, as far as its layout goes. The app works it out from the document's
/// format (document-files' `DocumentFormat`): Markdown and HTML by kind, `.json` by syntax language "json".
nonisolated public enum WindowContentKind: String, CaseIterable, Sendable {
    /// Source and rendered panes; the header counts words.
    case markdown
    /// Source and rendered panes; the header counts lines.
    case html
    /// A single source pane with Fold All / Unfold All in its header; the header counts lines.
    case json
    /// A single source pane (plain text, code, config); the header counts lines.
    case text

    /// Markdown and HTML show a rendered pane beside the source.
    public var hasRenderedPane: Bool { self == .markdown || self == .html }
}

/// Sizes and proportions of the document window.
nonisolated public enum DocumentWindowLayout {
    /// A new document window's size, in points.
    public static let defaultWidth = 1100.0
    public static let defaultHeight = 720.0
    /// The source pane's share of the split when a two-pane document opens (the rendered pane gets the rest).
    public static let initialSourceFraction = 1.0 / 3
    /// Minimum widths, in points.
    public static let sourcePaneMinWidth = 280.0
    public static let renderedPaneMinWidth = 360.0
    /// Height of the source pane's header (matching the formatting toolbar), in points.
    public static let headerHeight = 36.0
}

/// User-visible text and symbols of the window's own controls. `name` is the source pane's name: the
/// document's format name, such as "Markdown" or "HTML".
nonisolated public enum DocumentWindowText {
    public static func hideSourcePaneTitle(_ name: String) -> String { "Hide \(name) Pane" }
    public static func showSourcePaneTitle(_ name: String) -> String { "Show \(name) Pane" }
    public static func hideSourcePaneHelp(_ name: String) -> String { "Hide the \(name) pane (⌃⌘M)" }
    public static func showSourcePaneHelp(_ name: String) -> String { "Show the \(name) pane (⌃⌘M)" }
    /// A panel with an arrow pointing the way the pane will go.
    public static let hideSourcePaneSymbol = "rectangle.lefthalf.inset.filled.arrow.left"
    public static let showSourcePaneSymbol = "rectangle.righthalf.inset.filled.arrow.right"

    /// View menu item, ⌃⌘M. Named for the front document's source pane, "Markdown" when there's none.
    public static func sourcePaneMenuItem(_ name: String) -> String { "Show or Hide \(name) Pane" }
    public static let sourcePaneMenuDefaultName = "Markdown"
    public static let sourcePaneMenuKey: Character = "m"

    /// The source header's format label symbol.
    public static let headerSymbol = "number"
    public static let foldAllTitle = "Fold All"
    public static let foldAllSymbol = "arrow.down.right.and.arrow.up.left"
    public static let foldAllHelp = "Collapse every object and array inside the top level"
    public static let unfoldAllTitle = "Unfold All"
    public static let unfoldAllSymbol = "arrow.up.left.and.arrow.down.right"
    public static let unfoldAllHelp = "Expand every collapsed object and array"
}

// MARK: - Pane layout

/// Reads and sets the divider of a window's side-by-side split.
public protocol PaneSplitAccess: AnyObject {
    /// The source pane's width as a fraction of the split's width, or nil when the split isn't laid out.
    func sourcePaneFraction() -> Double?
    /// Puts the divider so the source pane takes `fraction` of the split's width less the divider. False when
    /// the split isn't laid out with both panes yet.
    func setSourcePaneFraction(_ fraction: Double) -> Bool
}

/// Which panes one document tab (window) shows. Each tab has its own.
public protocol PaneLayoutModel: AnyObject, Observable {
    var isSourcePaneVisible: Bool { get }
    /// The source pane's name for buttons and menus: the format name ("Markdown" until configured).
    var sourceName: String { get }
    /// Only two-pane documents can hide their source pane.
    var canHideSourcePane: Bool { get }
    /// The source pane's share of the split to restore: `initialSourceFraction`, then whatever it was when the
    /// pane was last hidden.
    var sourceFraction: Double { get }

    func configure(formatName: String, kind: WindowContentKind)
    /// Hides or shows the source pane, remembering its width when hiding. Does nothing for one-pane documents.
    func toggleSourcePane()
    /// Puts the divider back at `sourceFraction`. False when the split isn't laid out yet.
    @discardableResult
    func restoreSourcePaneWidth() -> Bool
    /// Splits a newly opened two-pane document at `sourceFraction` once its window is laid out.
    func applyInitialSplit()
}

// MARK: - Front document registry

/// The app's windows, as the registry sees them.
public protocol DocumentWindowEnvironment: AnyObject {
    var keyWindow: NSWindow? { get }
    var mainWindow: NSWindow? { get }
    /// Front to back.
    var orderedWindows: [NSWindow] { get }
    func isVisible(_ window: NSWindow) -> Bool
}

/// Which document window is in front, so menu commands act on it. `Entry` is the app's per-window bundle of
/// controllers. An `ObservableObject` because menu commands refresh reliably for these. Its `objectWillChange` is
/// always the standard `ObservableObjectPublisher`, so a menu can observe `any DocumentWindowRegistering<Entry>`
/// without a cast.
public protocol DocumentWindowRegistering<Entry>: ObservableObject
where ObjectWillChangePublisher == ObservableObjectPublisher {
    associatedtype Entry: AnyObject

    /// The front document's entry, updated when a document window becomes key or closes.
    var front: Entry? { get }
    /// Whether the front document's rendered pane has keyboard focus (the Format menu is enabled by it).
    var isFrontRenderedPaneFocused: Bool { get }

    func register(_ entry: Entry, for window: NSWindow)
    /// The entry of the key window, else of the main window, looked up now rather than from the last
    /// notification.
    func current() -> Entry?
    /// The frontmost other visible document window, which a new document can join as a tab.
    func frontDocumentWindow(excluding window: NSWindow) -> NSWindow?
    func windowDidBecomeKey(_ window: NSWindow?)
    func windowWillClose(_ window: NSWindow)
    /// A document's rendered pane gained or lost keyboard focus.
    func renderedPaneFocusChanged(_ focused: Bool, in entry: Entry)
    /// Calls `windowDidBecomeKey` and `windowWillClose` from AppKit's notifications.
    func startObservingWindows()
}

// MARK: - Entry point

/// Implemented by `public enum DocumentWindowUnit` in `src/`.
public protocol DocumentWindowEntryPoint {
    /// `isRenderedPaneFocused` reports whether an entry's rendered pane has focus now.
    static func makeRegistry<Entry: AnyObject>(
        environment: any DocumentWindowEnvironment,
        isRenderedPaneFocused: @escaping (Entry) -> Bool
    ) -> any DocumentWindowRegistering<Entry>
    /// The environment backed by `NSApp`.
    static func makeAppEnvironment() -> any DocumentWindowEnvironment

    /// `split` nil: the layout uses the vertical split view in the window passed to `attach`.
    static func makePaneLayout(split: (any PaneSplitAccess)?) -> any PaneLayoutModel
    static func attach(_ layout: any PaneLayoutModel, to window: NSWindow)

    /// Whitespace-separated words, as the Markdown header counts them.
    static func wordCount(_ text: String) -> Int
    /// Lines, as the header counts them: none for empty text, and a final newline doesn't start a line.
    static func lineCount(_ text: String) -> Int
    /// The header's count: words for Markdown, lines for everything else, singular for exactly one ("1 word",
    /// "1 line") and plural otherwise ("0 words", "2 lines").
    static func headerCountText(_ text: String, kind: WindowContentKind) -> String

    /// The Hide/Show source pane button.
    static func makeSourcePaneButton(layout: any PaneLayoutModel) -> AnyView
    /// The source pane's header. `foldAll` and `unfoldAll` are used for `.json` only.
    static func makeSourceHeader(
        text: String, formatName: String, kind: WindowContentKind, layout: any PaneLayoutModel,
        foldAll: (() -> Void)?, unfoldAll: (() -> Void)?
    ) -> AnyView
    /// View menu: Show or Hide <Source> Pane (⌃⌘M) for the front document's layout.
    static func makeSourcePaneMenuItem(frontLayout: (any PaneLayoutModel)?) -> AnyView
    /// Keeps the window's content below the title bar, toolbar and tab bar.
    static func prepareWindow(_ window: NSWindow)
}
