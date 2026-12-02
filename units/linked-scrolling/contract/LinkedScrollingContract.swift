// clear-contract: linked-scrolling
import Foundation
import Observation
import SwiftUI

/// The two panes whose scrolling can be linked.
nonisolated public enum ScrollPane: String, CaseIterable, Identifiable, Sendable {
    case source
    case rendered

    public var id: Self { self }
}

/// A pane whose scroll position can be expressed as a fractional source line number: 12.5 is halfway through
/// line 12 (lines count from 0).
public protocol LineScrollable: AnyObject {
    func currentLine() async -> Double
    func scroll(toLine line: Double)
}

/// What a pane tells the linked-scrolling coordinator of its window.
public protocol ScrollCoordinating: AnyObject {
    var isLinked: Bool { get }
    /// Registers a pane (held weakly). A source pane registered while a rendered pane already exists is a
    /// re-shown pane: it follows the rendered pane until it has been brought to its position.
    func register(_ pane: LineScrollable, as role: ScrollPane)
    /// The user scrolled `pane` to `line`.
    func pane(_ pane: ScrollPane, didScrollTo line: Double)
    /// Makes `pane` the leader for `duration`, so scrolling reported by the other pane meanwhile is ignored.
    func hold(leader pane: ScrollPane, for duration: Duration)
    /// The rendered pane re-rendered after the source changed.
    func renderedPaneDidReload()
}

/// The JavaScript functions every rendered page provides for linked scrolling, and the message it posts.
nonisolated public enum RenderedScrollScriptAPI {
    /// `currentLine() -> Number`: the fractional source line at the top of the page's viewport.
    public static let currentLine = "currentLine"
    /// `scrollToLine(line)`: scrolls so that fractional source line `line` is at the top.
    public static let scrollToLine = "scrollToLine"
    /// Posted with a Number (the current line) when the user scrolls the page.
    public static let scrollMessage = "scroll"
}

// MARK: - Stored settings, controller, menu and entry point (added by the adopt delta)

/// User-defaults keys, compatible with release 1.7.
nonisolated public enum LinkedScrollingDefaults {
    /// Bool: whether scrolling is linked. Missing means off.
    public static let linkedKey = "ScrollSyncLinked"
    /// String: a `StoredScrollAnchor` raw value. Missing or unrecognised means `.markdown` (the source pane).
    public static let anchorKey = "ScrollSyncAnchor"
}

/// The stored value of the "When Linking, Align To" choice. Release 1.7 called the source pane "markdown",
/// also for HTML pages, so `ScrollPane.source` is stored as "markdown".
nonisolated public enum StoredScrollAnchor: String, CaseIterable, Sendable {
    case markdown
    case rendered

    public init(_ pane: ScrollPane) {
        self = pane == .source ? .markdown : .rendered
    }

    public var pane: ScrollPane {
        self == .markdown ? .source : .rendered
    }
}

/// The linked-scrolling commands of the View menu and the toolbar's options menu.
nonisolated public enum LinkedScrollingCommand: String, CaseIterable, Identifiable, Sendable {
    case toggleLinking
    /// Scrolls the rendered pane to the source pane's position once.
    case alignRenderedToSource
    /// Scrolls the source pane to the rendered pane's position once.
    case alignSourceToRendered

    public var id: Self { self }
}

/// A View menu item: `shortcutKey` is the lowercase key pressed with ⌥⌘, or nil for none.
nonisolated public struct LinkedScrollingMenuItem: Hashable, Sendable {
    public var command: LinkedScrollingCommand
    public var title: String
    public var shortcutKey: Character?

    public init(command: LinkedScrollingCommand, title: String, shortcutKey: Character?) {
        self.command = command
        self.title = title
        self.shortcutKey = shortcutKey
    }
}

/// Linked scrolling for one document window. The panes register with it and report scrolling through
/// `ScrollCoordinating`; the toolbar control and the View menu drive it. Alignments read the leading pane's
/// position asynchronously; `settle()` waits for them.
public protocol LinkedScrollingControlling: ScrollCoordinating, Observable {
    /// Turning linking on aligns the other pane to `anchor` once. Stored under `LinkedScrollingDefaults.linkedKey`,
    /// and applied to every controller made from the same defaults.
    func setLinked(_ linked: Bool)
    func toggleLinked()
    /// The pane the other one aligns to when linking is turned on. Stored under `LinkedScrollingDefaults.anchorKey`.
    var anchor: ScrollPane { get set }
    /// Scrolls the other pane to `pane`'s position once (nil: to `anchor`), linked or not. Needs both panes.
    func align(to pane: ScrollPane?)
    func perform(_ command: LinkedScrollingCommand)
    /// Returns once every alignment started so far has been applied.
    func settle() async
}

/// The entry point the evidence and `app/` call. The builder's `public enum LinkedScrollingUnit: LinkedScrollingEntryPoint`.
public protocol LinkedScrollingEntryPoint {
    /// A controller for one document window. It reads its settings from `defaults` when made and writes them on
    /// every change. Controllers made from the same `defaults` share the linked setting: `setLinked` or
    /// `toggleLinked` on one changes `isLinked` on every other one before it returns, and each that becomes linked
    /// aligns once to its own anchor (linked-scrolling#2.4, #3.1). Each keeps its own `anchor` (#2.5). A
    /// controller isn't kept alive by the others. `now` is the clock for the leader windows (300 ms, 500 ms, 1 s); `isPinching` is true while
    /// a trackpad pinch is zooming the window (from view-options, wired by `app/`).
    static func makeController(defaults: UserDefaults, now: @escaping () -> ContinuousClock.Instant,
                               isPinching: @escaping () -> Bool) -> any LinkedScrollingControlling
    /// The toolbar's Link Scrolling control group. `sourceName` names the source pane ("Markdown" or "HTML").
    static func makeScrollLinkControl(controller: any LinkedScrollingControlling, sourceName: String) -> AnyView
    /// The View menu's linked-scrolling items, in order, named for the front document's source pane.
    static func viewMenuItems(sourceName: String) -> [LinkedScrollingMenuItem]
}
