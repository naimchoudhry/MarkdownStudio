// clear-contract: linked-scrolling
import Foundation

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
