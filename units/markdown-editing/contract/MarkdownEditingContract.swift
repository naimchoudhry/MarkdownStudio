// clear-contract: rendered-editing, outline-folding
import Foundation
import FindReplaceContract
import LinkedScrollingContract

// The Markdown editor is a JavaScript unit: the rendered pane's page for Markdown documents (`editor.html` with
// `editor.js`). It shows the document converted by `markdown.js` (MarkdownFormat), lets the user edit it, and writes
// the edits back as Markdown. This file documents the page's JavaScript API, the messages it posts and the names
// other units rely on.
//
// The page also provides the find & replace functions of `RenderedFindScriptAPI` (find-replace) and the scrolling
// functions of `RenderedScrollScriptAPI` (linked-scrolling), with the same meanings as there. Its find opens folded
// sections that hide the current match (outline-folding#4.1).

/// Functions on `window` that the Swift side calls, in the page's own content world (`WKContentWorld.page`).
nonisolated public enum MarkdownEditorScriptAPI {
    /// `setMarkdown(markdown: String)`: shows `markdown`, keeping the scroll position while editable
    /// (rendered-editing#1.2, #1.3, #9.1).
    public static let setMarkdown = "setMarkdown"
    /// `setEditable(editable: Bool)`: editable (the default) or read-only (rendered-editing, Requirement 9).
    /// Called before `setMarkdown`.
    public static let setEditable = "setEditable"
    /// `setBaseURL(url: String)`: where relative image paths resolve (local-files#1.2). "" removes it.
    public static let setBaseURL = "setBaseURL"
    /// `reloadImages()`: loads every image with a `src` again (local-files#3.3). Not an edit.
    public static let reloadImages = "reloadImages"
    /// `editorCommand(name: String, value: String)`: runs a `MarkdownEditorCommand` (rendered-editing,
    /// Requirement 5; outline-folding, Requirement 2). Ignored while read-only, except `outline`.
    public static let editorCommand = "editorCommand"
}

/// Messages the page posts through `window.webkit.messageHandlers.<name>.postMessage(body)`.
nonisolated public enum MarkdownEditorMessage: String, CaseIterable, Sendable {
    /// Body: String, the whole document's Markdown after an edit in the page (rendered-editing, Requirement 2).
    case markdown
    /// Body: String, a `MarkdownEditorState` as JSON, posted only when it differs from the last one posted
    /// (rendered-editing#3.1).
    case state
    /// Body: String, the absolute URL of a link the user ⌘-clicked (rendered-editing#6.4).
    case openLink
    /// `RenderedFindScriptAPI.updateMessage`: a `FindResult` as JSON.
    case find
    /// `RenderedScrollScriptAPI.scrollMessage`: a Number, the current line.
    case scroll
}

/// The `name` argument of `editorCommand(name, value)`.
nonisolated public enum MarkdownEditorCommand: String, CaseIterable, Sendable {
    /// value "". Toggles bold at the selection (rendered-editing#5.1).
    case bold
    /// value "". Toggles italic (rendered-editing#5.1).
    case italic
    /// value "". Toggles strikethrough (rendered-editing#5.1).
    case strikethrough
    /// value "". Toggles inline code, or inserts the placeholder `code` (rendered-editing#5.2).
    case code
    /// value: a `MarkdownBlockValue` raw value. Sets the block's text style, or turns it back to body
    /// (rendered-editing#5.3).
    case block
    /// value "". Toggles a block quote (rendered-editing#5.9).
    case quote
    /// value: a `MarkdownListValue` raw value (rendered-editing#5.4–#5.8).
    case list
    /// value: the URL, or "" to remove the link (rendered-editing#5.10).
    case link
    /// value "". Inserts a horizontal rule after the block (rendered-editing#5.11).
    case rule
    /// value "". Clears character formatting and makes the block body text (rendered-editing#5.12).
    case clear
    /// value: a `MarkdownOutlineValue` raw value. View-only (outline-folding, Requirement 2).
    case outline
}

/// Values of the `block` command, and of `MarkdownEditorState.block`.
nonisolated public enum MarkdownBlockValue: String, CaseIterable, Sendable {
    case paragraph = "p"
    case heading1 = "h1"
    case heading2 = "h2"
    case heading3 = "h3"
    case heading4 = "h4"
    case heading5 = "h5"
    case heading6 = "h6"
    case codeBlock = "pre"
}

/// Values of the `list` command.
nonisolated public enum MarkdownListValue: String, CaseIterable, Sendable {
    /// Bullet styles: the Markdown bullet character, kept in `data-marker`.
    case bulletDash = "-"
    case bulletStar = "*"
    case bulletPlus = "+"
    case ordered
    /// Toggles a checklist.
    case task
    /// Removes the list.
    case none
}

/// Values of the `outline` command.
nonisolated public enum MarkdownOutlineValue: String, CaseIterable, Sendable {
    case showEverything = "0"
    case titles1 = "1"
    case titles2 = "2"
    case titles3 = "3"
    case titles4 = "4"
    case titles5 = "5"
    case titles6 = "6"
    case collapseAll = "collapse"
}

/// The formatting at the selection, posted as JSON with the `state` message, for example
/// `{"focused":true,"bold":true,"italic":false,"strikethrough":false,"code":false,"block":"p","quote":false,
/// "list":"","marker":"","task":false,"link":null,"outline":0}` (rendered-editing#3.1).
nonisolated public struct MarkdownEditorState: Decodable, Equatable, Sendable {
    /// The page is editable, the editor has keyboard focus, and the page's window is focused.
    public var focused: Bool
    public var bold: Bool
    public var italic: Bool
    public var strikethrough: Bool
    /// Inside inline code (not a code block).
    public var code: Bool
    /// A `MarkdownBlockValue` raw value: the nearest heading or code block around the selection, else "p".
    public var block: String
    public var quote: Bool
    /// "", "bullet" or "ordered".
    public var list: String
    /// The list's `data-marker` ("-", "*", "+", ".", ")"), or "-" / "." when it has none; "" outside a list.
    public var marker: String
    /// The nearest list item is a task item.
    public var task: Bool
    /// The `href` of the link around the selection, or nil.
    public var link: String?
    /// 0 = everything shown, 1–6 = titles up to that level, -1 = sections folded by hand or Collapse All
    /// (outline-folding#2.6).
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

/// Names in the page that other units and the evidence rely on.
nonisolated public enum MarkdownEditorPage {
    /// The `id` of the editable element (an `<article contenteditable>`) that holds the document.
    public static let editorElementID = "editor"
    /// On the editor element: the number of lines in the Markdown it shows (`markdown.split('\n').length`), used by
    /// linked scrolling.
    public static let lineCountAttribute = "data-lines"
}

/// Classes the page puts on the editor element's top-level children for folding (outline-folding).
nonisolated public enum MarkdownFoldingClass: String, CaseIterable, Sendable {
    /// Every top-level heading: it has a fold arrow in the margin.
    case foldable = "md-foldable"
    /// A folded heading: its section is hidden.
    case collapsed = "md-collapsed"
    /// A heading showing only its sub-titles up to an outline level.
    case headingsOnly = "md-headings-only"
    /// A top-level block hidden by folding (`display: none`).
    case hidden = "md-hidden"
}

/// The entry point the evidence and `app/` call: `public enum MarkdownEditingUnit: MarkdownEditingEntryPoint` in
/// `src/`.
public protocol MarkdownEditingEntryPoint {
    /// The source of `editor.js`.
    static var editorScriptSource: String { get }
    /// The complete editor page, self-contained: its styles, `converterScript` (MarkdownFormat's
    /// `converterScriptSource`), `tokenizerScript` (SyntaxColouring's `tokenizerScriptSource`) and `editor.js`, in
    /// that order, so it needs no other files. The rendered pane loads this page for Markdown documents.
    static func editorPageHTML(converterScript: String, tokenizerScript: String) -> String
}
