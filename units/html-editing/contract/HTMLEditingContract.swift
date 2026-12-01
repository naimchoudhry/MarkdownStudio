// clear-contract: html-pages, web-content-safety
import Foundation
import FindReplaceContract
import LinkedScrollingContract

// The HTML page editor is a JavaScript unit: `htmleditor.js`, the editing script for HTML documents in the rendered
// pane. The page shown is the document itself; this script runs beside it, in a content world of its own, and
// writes edits back into just the parts of the source that changed. This file documents its JavaScript API, the
// messages it posts and how it must be installed.
//
// Installing: add `editingScriptSource` as a `WKUserScript` injected at document end, main frame only, in the
// content world named `HTMLEditingScript.contentWorldName`, and register the message handlers in that world.
// After each page load, call `adoptSource`.
//
// The script also provides the find & replace functions of `RenderedFindScriptAPI` (find-replace) and the scrolling
// functions of `RenderedScrollScriptAPI` (linked-scrolling), with the same meanings as there, in its content world.

/// Functions on `window` (in the script's content world) that the Swift side calls.
nonisolated public enum HTMLEditorScriptAPI {
    /// `adoptSource(source: String, editable: Bool)`: the page has just loaded from `source`. Editable: the page is
    /// re-shown from `source` with scripts as placeholders and made editable (html-pages#1.3, #2.1). Not editable
    /// (scripts running): the page is left as its scripts made it, for viewing only (html-pages#3.2).
    public static let adoptSource = "adoptSource"
    /// `setSource(source: String)`: the source changed in the HTML pane; shows it in place, keeping the scroll
    /// position (html-pages#1.4). Does nothing when `source` is what the page already shows.
    public static let setSource = "setSource"
    /// `reloadImages()`: loads every image and stylesheet link again (local-files#3.3). Not an edit.
    public static let reloadImages = "reloadImages"
    /// `editorCommand(name: String, value: String)`: runs an `HTMLEditorCommand` (html-pages, Requirement 5).
    /// Ignored while not editable.
    public static let editorCommand = "editorCommand"
}

/// Messages the script posts, from its content world.
nonisolated public enum HTMLEditorMessage: String, CaseIterable, Sendable {
    /// Body: String, the document's whole new HTML source after an edit on the page (html-pages, Requirement 2).
    /// The name is shared with the Markdown editor's message so the rendered pane handles both the same way.
    case source = "markdown"
    /// Body: String, an `HTMLEditorState` as JSON, posted only when it differs from the last one.
    case state
    /// Body: String, the absolute URL of a link the user ⌘-clicked (html-pages#4.2).
    case openLink
    /// `RenderedFindScriptAPI.updateMessage`: a `FindResult` as JSON.
    case find
    /// `RenderedScrollScriptAPI.scrollMessage`: a Number, the current line.
    case scroll
}

/// The `name` argument of `editorCommand(name, value)`. Values are those of the Markdown editor's commands
/// (`block`: "p", "h1"…"h6", "pre"; `list`: "-", "*", "+", "ordered", "task", "none"; `link`: the URL or "").
/// There is no `outline` command: it is ignored (html-pages#5.6).
nonisolated public enum HTMLEditorCommand: String, CaseIterable, Sendable {
    case bold, italic, strikethrough, code, block, quote, list, link, rule, clear
}

/// The formatting at the selection, posted as JSON with the `state` message. Same keys as the Markdown editor's
/// state (html-pages#5.7): `task` is always false, `outline` always 0, and `marker` is "-" in a bulleted list,
/// "." in a numbered one, "" outside lists.
nonisolated public struct HTMLEditorState: Decodable, Equatable, Sendable {
    public var focused: Bool
    public var bold: Bool
    public var italic: Bool
    public var strikethrough: Bool
    public var code: Bool
    public var block: String
    public var quote: Bool
    public var list: String
    public var marker: String
    public var task: Bool
    public var link: String?
    public var outline: Int

    public init(focused: Bool = false, bold: Bool = false, italic: Bool = false, strikethrough: Bool = false,
                code: Bool = false, block: String = "p", quote: Bool = false, list: String = "", marker: String = "",
                task: Bool = false, link: String? = nil, outline: Int = 0) {
        self.focused = focused
        self.bold = bold
        self.italic = italic
        self.strikethrough = strikethrough
        self.code = code
        self.block = block
        self.quote = quote
        self.list = list
        self.marker = marker
        self.task = task
        self.link = link
        self.outline = outline
    }
}

/// How the script must be installed, and what it puts in the page.
nonisolated public enum HTMLEditingScript {
    /// The name of the `WKContentWorld` the script runs in, apart from the page's own scripts
    /// (web-content-safety#1.3).
    public static let contentWorldName = "MarkdownStudio"
    /// Each `<script>` element of the source is shown as `<template data-markdown-studio-script></template>`
    /// while editing (html-pages#1.3).
    public static let scriptPlaceholderAttribute = "data-markdown-studio-script"
    public static let scriptPlaceholderElement = "template"
}

/// The entry point the evidence and `app/` call: `public enum HTMLEditingUnit: HTMLEditingEntryPoint` in `src/`.
public protocol HTMLEditingEntryPoint {
    /// The source of `htmleditor.js`.
    static var editingScriptSource: String { get }
}
