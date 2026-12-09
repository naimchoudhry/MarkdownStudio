// clear-contract: find-replace
import Foundation
import Observation
import SwiftUI

/// How a search term must sit within the words around it.
nonisolated public enum FindMode: String, CaseIterable, Identifiable, Codable, Sendable {
    case contains
    case startsWith
    case wholeWord
    case endsWith

    public var id: Self { self }
}

/// A search request. The same matching rules apply in the source pane (Swift) and the rendered pane
/// (JavaScript): see `RenderedFindScriptAPI`.
nonisolated public struct FindSearch: Equatable, Codable, Sendable {
    public var query: String
    public var isRegex: Bool
    public var matchCase: Bool
    public var mode: FindMode

    public init(query: String, isRegex: Bool, matchCase: Bool, mode: FindMode) {
        self.query = query
        self.isRegex = isRegex
        self.matchCase = matchCase
        self.mode = mode
    }
}

/// The state of a search in one pane, as reported by that pane. Decoded from the JSON the rendered pane's
/// scripts return: `{"count": 3, "current": 0, "error": null, "replaced": null}`.
nonisolated public struct FindResult: Equatable, Codable, Sendable {
    public var count: Int
    /// Index of the current match, or -1 when there is none.
    public var current: Int
    /// A message when the search can't run, such as an invalid regular expression.
    public var error: String?
    /// After Replace All: how many matches were replaced. Nil, with `error` saying why, when the pane stopped
    /// before replacing anything (find-replace#6.7).
    public var replaced: Int?

    public init(count: Int = 0, current: Int = -1, error: String? = nil, replaced: Int? = nil) {
        self.count = count
        self.current = current
        self.error = error
        self.replaced = replaced
    }
}

/// The two panes of a two-pane document that a search can run in.
nonisolated public enum FindTarget: String, CaseIterable, Identifiable, Sendable {
    /// The source pane: Markdown, HTML, or the only pane of a text file.
    case source
    case rendered

    public var id: Self { self }
}

/// A pane that can be searched: the source text view or the rendered web view.
public protocol FindEngine: AnyObject {
    /// Runs `search` (nil ends the search and removes its highlights) and selects the first match at or
    /// after the insertion point.
    func find(_ search: FindSearch?) async -> FindResult
    func selectMatch(at index: Int) async
    /// `replacement` is the text from the Replace field, unprocessed: each engine expands `$1`-style references
    /// itself when the search is a regular expression.
    func replaceMatch(at index: Int, with replacement: String) async -> FindResult
    func replaceAll(with replacement: String) async -> FindResult
    func selectedText() async -> String
    /// Puts keyboard focus back in the pane, e.g. when the find bar closes.
    func focusPane()
}

/// What a pane tells the find bar that drives it.
public protocol FindCoordinating: AnyObject {
    /// The pane's content changed and it re-ran the active search.
    func engine(_ engine: FindEngine, didUpdate result: FindResult)
    /// The pane gained keyboard focus, so searches should apply to it.
    func paneDidBecomeActive(_ pane: FindTarget)
    /// Registers the engine for a pane (held weakly).
    func register(_ engine: FindEngine, for pane: FindTarget)
}

/// The JavaScript functions every rendered page (Markdown or HTML) provides for find & replace, and the message
/// it posts. Each function returns a `FindResult` as a JSON string.
nonisolated public enum RenderedFindScriptAPI {
    /// `findSearch({query, isRegex, matchCase, mode}) -> String`; `findSearch(null)` ends the search.
    public static let search = "findSearch"
    /// `findSelect(index) -> String`
    public static let select = "findSelect"
    /// `findReplace(index, replacement) -> String`: replacement is the raw text of the Replace field.
    public static let replace = "findReplace"
    /// `findReplaceAll(replacement) -> String`: the result's `replaced` holds the count.
    public static let replaceAll = "findReplaceAll"
    /// `selectedText() -> String`
    public static let selectedText = "selectedText"
    /// Posted with a `FindResult` JSON string when the page re-ran the search after its content changed.
    public static let updateMessage = "find"
}

nonisolated public enum FindError: Error, Equatable, Sendable {
    /// The query isn't a valid regular expression.
    case invalidPattern
    /// A regular-expression search ran for 5 seconds without finishing and was stopped (find-replace#9.15).
    case tooSlow
}

/// The matching rules of find & replace over plain text, used by the source pane. Ranges are UTF-16 offsets,
/// as `NSString` uses. Empty matches are never reported.
nonisolated public protocol TextMatching: Sendable {
    func matches(of search: FindSearch, in text: String) throws(FindError) -> [NSRange]
    /// The text that replaces the match at `range`, with `$0`, `$1`… (and `$&`) expanded when the search is a
    /// regular expression, or `replacement` literally when it isn't. A regular expression that finds no match
    /// inside `range` also gives `replacement` literally (find-replace#9.14).
    func replacementText(forMatchAt range: NSRange, in text: String, search: FindSearch,
                         replacement: String) throws(FindError) -> String
    /// `text` with every match replaced, and how many were.
    func replacingAll(of search: FindSearch, in text: String,
                      with replacement: String) throws(FindError) -> (text: String, count: Int)
}

// MARK: - Find bar, menu and entry point (added by the adopt delta)

/// The options-menu title of each mode.
extension FindMode {
    public var title: String {
        switch self {
        case .contains: "Contains"
        case .startsWith: "Starts With"
        case .wholeWord: "Whole Word"
        case .endsWith: "Ends With"
        }
    }
}

/// The commands of the Edit ▸ Find menu. Each one acts on the find controller of the document window in front.
nonisolated public enum FindCommand: String, CaseIterable, Identifiable, Sendable {
    /// "Find…": `FindControlling.toggle()`.
    case find
    /// "Find and Replace…": `FindControlling.toggleReplace()`.
    case findAndReplace
    case findNext
    case findPrevious
    case useSelectionForFind
    case replace
    case replaceAll
    /// "Hide Find Bar": `FindControlling.close()`.
    case hideFindBar

    public var id: Self { self }
}

/// Modifier keys of a menu shortcut.
nonisolated public struct FindShortcutModifiers: OptionSet, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let command = FindShortcutModifiers(rawValue: 1 << 0)
    public static let shift = FindShortcutModifiers(rawValue: 1 << 1)
    public static let option = FindShortcutModifiers(rawValue: 1 << 2)
    public static let control = FindShortcutModifiers(rawValue: 1 << 3)
}

/// A menu item's keyboard shortcut: `key` is the lowercase character, e.g. "f" with [.command, .option] for ⌥⌘F.
nonisolated public struct FindShortcut: Hashable, Sendable {
    public var key: Character
    public var modifiers: FindShortcutModifiers

    public init(key: Character, modifiers: FindShortcutModifiers) {
        self.key = key
        self.modifiers = modifiers
    }
}

/// One entry of the Edit ▸ Find submenu, in order.
nonisolated public enum FindMenuEntry: Hashable, Sendable {
    case item(command: FindCommand, title: String, shortcut: FindShortcut?)
    case divider
}

/// The find bar's state and actions for one document window. The find bar view, the Edit ▸ Find menu and the
/// toolbar's Find button drive it; the panes report to it through `FindCoordinating` (it holds their engines
/// weakly). State changes are synchronous; the searches, selections and replacements they start run
/// asynchronously in the target pane's engine, and `settle()` waits for them.
public protocol FindControlling: FindCoordinating, Observable {
    var isVisible: Bool { get }
    /// Whether the replace row shows. Kept when the bar closes.
    var showsReplace: Bool { get set }
    /// Setting a different value re-runs the search.
    var query: String { get set }
    var replacement: String { get set }
    /// Setting a different value re-runs the search.
    var matchCase: Bool { get set }
    /// Setting a different value re-runs the search.
    var usesRegularExpression: Bool { get set }
    /// Does not re-run the search.
    var wrapsAround: Bool { get set }
    /// Setting a different value re-runs the search.
    var mode: FindMode { get set }
    /// The pane searched. Setting a different value ends the search in the old pane and runs it in the new one.
    var target: FindTarget { get set }

    var matchCount: Int { get }
    /// Index of the current match, or nil.
    var currentIndex: Int? { get }
    /// The target pane's error for the search, e.g. "Invalid regular expression".
    var errorMessage: String? { get }
    /// After Replace All: "Replaced 1 match" or "Replaced N matches".
    var statusMessage: String? { get }
    /// The text at the end of the search field: the error, "", "No matches", "1 match", "N matches" or "i of N".
    var matchDescription: String { get }
    /// Incremented whenever the bar asks for its search field to be focused.
    var focusRequest: Int { get }

    /// Shows the bar (with the replace row when `replace`), focuses its search field, and searches if it was hidden.
    func show(replace: Bool)
    /// ⌘F.
    func toggle()
    /// ⌥⌘F.
    func toggleReplace()
    /// Hides the bar, returns focus to the target pane and removes the highlights in both panes.
    func close()
    func findNext()
    func findPrevious()
    func replaceCurrent()
    func replaceAll()
    /// ⌘E.
    func useSelectionForFind()
    /// The source pane of a two-pane document was hidden: searches move to the rendered pane, which gets focus.
    func sourcePaneDidHide()
    /// Runs a menu command.
    func perform(_ command: FindCommand)
    /// Returns once every search, selection and replacement started so far has finished and its result is shown.
    func settle() async
}

/// The entry point the evidence and `app/` call. The builder's `public enum FindReplaceUnit: FindReplaceEntryPoint`.
public protocol FindReplaceEntryPoint {
    /// The matching rules over plain text, injected into the source pane by `app/`.
    static func makeTextMatcher() -> any TextMatching
    /// A find controller for one document window. `beep` is called wherever the find bar beeps (`NSSound.beep`
    /// in the app).
    static func makeFindController(beep: @escaping () -> Void) -> any FindControlling
    /// The find bar shown across the top of the window. `sourceName` names the source pane ("Markdown", "HTML",
    /// or a text file's format); `showsTargetPicker` is true only while both panes of a two-pane document show.
    static func makeFindBar(controller: any FindControlling, sourceName: String, showsTargetPicker: Bool) -> AnyView
    /// The toolbar's Find button.
    static func makeFindToolbarButton(controller: any FindControlling) -> AnyView
    /// The Edit ▸ Find submenu, in order.
    static var findMenu: [FindMenuEntry] { get }
}
