// clear-contract: find-replace
import Foundation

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
    /// After Replace All: how many matches were replaced.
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
}

/// The matching rules of find & replace over plain text, used by the source pane. Ranges are UTF-16 offsets,
/// as `NSString` uses. Empty matches are never reported.
nonisolated public protocol TextMatching: Sendable {
    func matches(of search: FindSearch, in text: String) throws(FindError) -> [NSRange]
    /// The text that replaces the match at `range`, with `$0`, `$1`… (and `$&`) expanded when the search is a
    /// regular expression, or `replacement` literally when it isn't.
    func replacementText(forMatchAt range: NSRange, in text: String, search: FindSearch,
                         replacement: String) throws(FindError) -> String
    /// `text` with every match replaced, and how many were.
    func replacingAll(of search: FindSearch, in text: String,
                      with replacement: String) throws(FindError) -> (text: String, count: Int)
}
