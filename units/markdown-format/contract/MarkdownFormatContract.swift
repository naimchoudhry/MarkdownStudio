// clear-contract: markdown-conversion, web-content-safety
import Foundation

// The Markdown converter is a JavaScript unit: `markdown.js` converts Markdown to HTML for the rendered pane, and
// the edited DOM back to Markdown. This file documents its JavaScript API and the HTML vocabulary it writes and
// reads, which other units (the editor page, find, linked scrolling, folding) rely on.

/// The functions `markdown.js` defines, on one global object: `const Markdown = { toHTML, fromDOM, isInlineCode }`.
/// The script has no other globals and needs a DOM (`document`) only for `fromDOM`, `isInlineCode` and for
/// sanitising raw HTML blocks in `toHTML`.
nonisolated public enum MarkdownScriptAPI {
    /// The global object the script defines.
    public static let globalObject = "Markdown"
    /// `Markdown.toHTML(markdown: String) -> String`: the HTML for a Markdown document, its front matter first
    /// (markdown-conversion, Requirements 1–10 and 15). Returns "" for an empty document.
    public static let toHTML = "Markdown.toHTML"
    /// `Markdown.fromDOM(root: Element) -> String`: the Markdown for the children of `root`, front matter first
    /// (markdown-conversion, Requirements 11–12 and 15.3). Returns "" or text ending in exactly one "\n".
    public static let fromDOM = "Markdown.fromDOM"
    /// `Markdown.isInlineCode(node: Node) -> Bool`: whether `fromDOM` writes `node` as a code span
    /// (markdown-conversion#12.11).
    public static let isInlineCode = "Markdown.isInlineCode"
}

/// Attributes in the HTML that `toHTML` writes and `fromDOM` reads.
nonisolated public enum MarkdownHTMLAttribute: String, CaseIterable, Sendable {
    /// On each block element, `<li>` and `<tr>`: the 0-based source line the block starts on (markdown-conversion,
    /// Requirement 10). Always the first attribute after the tag name.
    case line = "data-line"
    /// On `<pre>`: the fenced code block's language, the first word of its info string (markdown-conversion#3.1).
    case language = "data-lang"
    /// On `<ul>`: the bullet character `-`, `*` or `+`. On `<ol>`: the delimiter `.` or `)`
    /// (markdown-conversion#5.1, #11.7).
    case marker = "data-marker"
    /// On a raw block's `<div class="md-raw">`, raw HTML or front matter: the block's exact source
    /// (markdown-conversion#7.1, #11.10, #15.1, #15.3).
    case rawSource = "data-raw"
}

/// Classes in the HTML that `toHTML` writes and `fromDOM` reads.
nonisolated public enum MarkdownHTMLClass: String, CaseIterable, Sendable {
    /// A raw block, not editable (`contenteditable="false"`) and written back as its `data-raw` source: a raw HTML
    /// block, shown sanitised (markdown-conversion#7.1), or the front matter.
    case rawHTMLBlock = "md-raw"
    /// The document's front matter, `<div data-line="0" class="md-raw md-front-matter" contenteditable="false"
    /// data-raw="…">`, showing its fields as one `<dl>` of `<dt>` name and `<dd>` value pairs
    /// (markdown-conversion#15.1, #15.2). `fromDOM` writes it first (#15.3).
    case frontMatter = "md-front-matter"
    /// A task-list item `<li class="task">`, whose first child is `<input type="checkbox" contenteditable="false">`.
    case taskItem = "task"
}

/// The functions of the harness page (`MarkdownFormatEntryPoint.harnessPageHTML`), a minimal page that loads
/// `markdown.js` so the evidence and tools can run the converter in a `WKWebView`. Each takes and returns a String.
nonisolated public enum MarkdownHarnessScriptAPI {
    /// `harnessToHTML(markdown) -> String`: `Markdown.toHTML(markdown)`.
    public static let toHTML = "harnessToHTML"
    /// `harnessFromHTML(html) -> String`: sets the harness container's `innerHTML` to `html` and returns
    /// `Markdown.fromDOM(container)`. The container is connected to the document and styled like the editor
    /// (`pre` keeps white space), so rendered text is measured as in the app.
    public static let fromHTML = "harnessFromHTML"
    /// `harnessRoundTrip(markdown) -> String`: `harnessFromHTML(Markdown.toHTML(markdown))`.
    public static let roundTrip = "harnessRoundTrip"
    /// The `id` of the harness container element.
    public static let containerID = "harness"
}

nonisolated public enum MarkdownConversionError: Error, Equatable, Sendable {
    /// The harness page didn't load.
    case pageFailedToLoad
    /// The script threw; the message is the JavaScript exception's.
    case scriptFailed(String)
}

/// Runs the converter in an offscreen web view that has loaded the harness page. Each call gives the same result as
/// the corresponding `MarkdownHarnessScriptAPI` function (markdown-conversion#14.1).
public protocol MarkdownConverting: AnyObject {
    func html(for markdown: String) async throws(MarkdownConversionError) -> String
    func markdown(fromHTML html: String) async throws(MarkdownConversionError) -> String
    func roundTrip(_ markdown: String) async throws(MarkdownConversionError) -> String
}

/// The entry point the evidence and `app/` call: `public enum MarkdownFormatUnit: MarkdownFormatEntryPoint` in `src/`.
public protocol MarkdownFormatEntryPoint {
    /// The source of `markdown.js`, for the rendered pane's page (see `MarkdownEditingEntryPoint.editorPageHTML`).
    static var converterScriptSource: String { get }
    /// A complete HTML page that includes `markdown.js` and defines the `MarkdownHarnessScriptAPI` functions.
    static var harnessPageHTML: String { get }
    /// A converter running in its own offscreen web view, ready to use.
    static func makeConverter() async throws(MarkdownConversionError) -> any MarkdownConverting
}
