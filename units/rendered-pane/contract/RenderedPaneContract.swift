// clear-contract: rendered-editing, outline-folding, html-pages, local-files, web-content-safety
import AppKit
import Foundation
import Observation
import SwiftUI
import WebKit
import FindReplaceContract
import LinkedScrollingContract
import LocalFilesContract
import MarkdownEditingContract
import HTMLEditingContract

// The rendered pane: the editable, formatted document in a `WKWebView`, with the formatting toolbar above it and the
// bar offering access to local files. For Markdown it loads the Markdown editor page (MarkdownEditing); for an HTML
// document it loads the document itself and runs the HTML editing script (HTMLEditing) beside it. It registers
// itself with the window's find bar (`FindEngine`, target `.rendered`) and linked scrolling (`LineScrollable`, role
// `.rendered`), calling the page functions of `RenderedFindScriptAPI` and `RenderedScrollScriptAPI`.

// MARK: - Content

/// What a document's rendered pane shows.
nonisolated public enum RenderedDocumentKind: Equatable, Sendable {
    /// The Markdown editor page, showing the document converted from Markdown.
    case markdown
    /// The HTML document itself.
    case html
}

/// What the rendered pane's page is loaded as. For HTML, whether the page's own scripts run
/// (web-content-safety#1.1, html-pages, Requirement 3).
nonisolated public enum RenderedContent: Equatable, Sendable {
    case markdown
    case html(runsScripts: Bool)
}

/// The page sources the rendered pane is built from, injected by `app/` (units can't read each other's resources).
nonisolated public struct RenderedPageResources: Sendable {
    /// `MarkdownEditingUnit.editorPageHTML(converterScript: MarkdownFormatUnit.converterScriptSource,
    /// tokenizerScript: SyntaxColouringEntryPoint.tokenizerScriptSource)`.
    public let markdownPageHTML: String
    /// `HTMLEditingUnit.editingScriptSource`.
    public let htmlEditingScript: String

    public init(markdownPageHTML: String, htmlEditingScript: String) {
        self.markdownPageHTML = markdownPageHTML
        self.htmlEditingScript = htmlEditingScript
    }
}

/// Local-file access for a document's rendered pane: the app-wide folder access and file server (LocalFiles).
public struct RenderedPaneLocalFiles {
    public let access: any FolderAccessing
    public let server: any LocalFileServing

    public init(access: any FolderAccessing, server: any LocalFileServing) {
        self.access = access
        self.server = server
    }
}

// MARK: - Formatting

/// A block's text style, as the toolbar's pop-up and Format ▸ Text Style name it. Raw values are the page's
/// `block` values.
nonisolated public enum TextStyle: String, CaseIterable, Identifiable, Sendable {
    case body = "p"
    case title1 = "h1"
    case title2 = "h2"
    case title3 = "h3"
    case title4 = "h4"
    case title5 = "h5"
    case title6 = "h6"
    case codeBlock = "pre"

    public var id: Self { self }

    /// "Body", "Title 1"…"Title 6", "Code Block".
    public var title: String {
        switch self {
        case .body: "Body"
        case .title1: "Title 1"
        case .title2: "Title 2"
        case .title3: "Title 3"
        case .title4: "Title 4"
        case .title5: "Title 5"
        case .title6: "Title 6"
        case .codeBlock: "Code Block"
        }
    }
}

/// Bullet styles. Raw values are the Markdown bullet characters the style is saved as (rendered-editing#5.4).
nonisolated public enum BulletStyle: String, CaseIterable, Identifiable, Sendable {
    case disc = "-"
    case circle = "*"
    case square = "+"

    public var id: Self { self }

    /// "• Disc", "◦ Circle", "▪ Square".
    public var title: String {
        switch self {
        case .disc: "• Disc"
        case .circle: "◦ Circle"
        case .square: "▪ Square"
        }
    }
}

nonisolated public enum ListKind: Equatable, Sendable {
    case none, bullet, ordered
}

/// What the rendered pane's folding shows (outline-folding#2.6). Raw values are the page's `outline` state values.
nonisolated public enum OutlineState: Int, Equatable, Sendable {
    case everything = 0
    case titles1 = 1, titles2, titles3, titles4, titles5, titles6
    /// Sections folded by hand, Collapse All Sections, or a section opened by find.
    case foldedByHand = -1
}

/// An outline level to show (outline-folding#2.3, #2.4).
nonisolated public enum OutlineChoice: Int, CaseIterable, Sendable {
    case showEverything = 0
    case titles1 = 1, titles2, titles3, titles4, titles5, titles6
}

/// The formatting at the selection in the rendered pane, from the page's state message (rendered-editing#3.1).
nonisolated public struct FormattingState: Equatable, Sendable {
    /// The rendered pane is editable and has keyboard focus in a focused window.
    public var focused: Bool
    public var bold: Bool
    public var italic: Bool
    public var strikethrough: Bool
    public var inlineCode: Bool
    public var textStyle: TextStyle
    public var quote: Bool
    public var list: ListKind
    /// The bulleted list's style; nil outside a bulleted list. A bulleted list without a known marker is `.disc`.
    public var bulletStyle: BulletStyle?
    public var task: Bool
    /// The link's address at the selection, or nil.
    public var link: String?
    public var outline: OutlineState

    public init(focused: Bool = false, bold: Bool = false, italic: Bool = false, strikethrough: Bool = false,
                inlineCode: Bool = false, textStyle: TextStyle = .body, quote: Bool = false, list: ListKind = .none,
                bulletStyle: BulletStyle? = nil, task: Bool = false, link: String? = nil,
                outline: OutlineState = .everything) {
        self.focused = focused
        self.bold = bold
        self.italic = italic
        self.strikethrough = strikethrough
        self.inlineCode = inlineCode
        self.textStyle = textStyle
        self.quote = quote
        self.list = list
        self.bulletStyle = bulletStyle
        self.task = task
        self.link = link
        self.outline = outline
    }
}

/// A formatting or view command for the rendered pane (rendered-editing, Requirement 5; outline-folding,
/// Requirement 2).
nonisolated public enum EditorCommand: Equatable, Sendable {
    case bold
    case italic
    case strikethrough
    case inlineCode
    case textStyle(TextStyle)
    case bullets(BulletStyle)
    case numberedList
    case checklist
    case removeList
    case quote
    /// The URL; "" removes the link.
    case link(String)
    case horizontalRule
    case clearFormatting
    /// View-only: never takes focus or changes the document (outline-folding#2.8).
    case outline(OutlineChoice)
    /// View-only.
    case collapseAllSections
}

/// Connects the formatting toolbar, the Format menu and the View ▸ Outline menu to one document window's rendered
/// pane. `app/` resolves the front window's controller for menu commands. Observable: views and menus that read
/// these properties update when they change.
public protocol EditorControlling: AnyObject, Observable {
    var formattingState: FormattingState { get }
    /// Shows the link popover in the toolbar (rendered-editing#3.7).
    var isEditingLink: Bool { get set }
    /// HTML documents only: the page's own scripts run (html-pages, Requirement 3). Starts false in every window.
    var runsScripts: Bool { get set }
    /// The bar offering access to local files is showing (local-files, Requirement 3).
    var isImageAccessNeeded: Bool { get }
    /// Runs `command` in the rendered pane. Except for view-only commands, first gives the pane keyboard focus.
    func perform(_ command: EditorCommand)
    /// Bulleted List: removes the list when the selection is in a bulleted list, else `.bullets(.disc)`
    /// (rendered-editing#5.5).
    func toggleBulletList()
    /// Numbered List: removes the list when the selection is in a numbered list, else `.numberedList`
    /// (rendered-editing#5.6).
    func toggleNumberedList()
}

// MARK: - Menus

nonisolated public struct MenuModifiers: OptionSet, Equatable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }
    public static let command = MenuModifiers(rawValue: 1 << 0)
    public static let shift = MenuModifiers(rawValue: 1 << 1)
    public static let option = MenuModifiers(rawValue: 1 << 2)
    public static let control = MenuModifiers(rawValue: 1 << 3)
}

nonisolated public struct MenuShortcut: Equatable, Sendable {
    /// The key, as a `KeyEquivalent` character: "b", "7", "'".
    public let key: Character
    public let modifiers: MenuModifiers

    public init(_ key: Character, _ modifiers: MenuModifiers) {
        self.key = key
        self.modifiers = modifiers
    }
}

nonisolated public enum MenuAction: Equatable, Sendable {
    case command(EditorCommand)
    case toggleBulletList
    case toggleNumberedList
    /// Shows the link popover (`isEditingLink = true`).
    case editLink
}

nonisolated public indirect enum MenuEntry: Equatable, Sendable {
    case item(String, MenuShortcut?, MenuAction)
    case divider
    case submenu(String, [MenuEntry])
}

/// The menus `app/` builds from these entries, acting on the front window's `EditorControlling`.
nonisolated public enum RenderedPaneMenus {
    /// The Format menu (rendered-editing#4.1). Every item is enabled only while the front window's rendered pane
    /// has focus (rendered-editing#4.2).
    public static let format: [MenuEntry] = [
        .item("Bold", MenuShortcut("b", .command), .command(.bold)),
        .item("Italic", MenuShortcut("i", .command), .command(.italic)),
        .item("Strikethrough", MenuShortcut("x", [.command, .shift]), .command(.strikethrough)),
        .item("Inline Code", MenuShortcut("c", [.command, .option]), .command(.inlineCode)),
        .item("Link…", MenuShortcut("k", .command), .editLink),
        .divider,
        .submenu("Text Style", [
            .item("Body", MenuShortcut("0", [.command, .option]), .command(.textStyle(.body))),
            .item("Title 1", MenuShortcut("1", [.command, .option]), .command(.textStyle(.title1))),
            .item("Title 2", MenuShortcut("2", [.command, .option]), .command(.textStyle(.title2))),
            .item("Title 3", MenuShortcut("3", [.command, .option]), .command(.textStyle(.title3))),
            .item("Title 4", MenuShortcut("4", [.command, .option]), .command(.textStyle(.title4))),
            .item("Title 5", MenuShortcut("5", [.command, .option]), .command(.textStyle(.title5))),
            .item("Title 6", MenuShortcut("6", [.command, .option]), .command(.textStyle(.title6))),
            .item("Code Block", nil, .command(.textStyle(.codeBlock))),
        ]),
        .submenu("Lists", [
            .item("Bulleted List", MenuShortcut("7", [.command, .shift]), .toggleBulletList),
            .item("Bullet Style: • Disc", nil, .command(.bullets(.disc))),
            .item("Bullet Style: ◦ Circle", nil, .command(.bullets(.circle))),
            .item("Bullet Style: ▪ Square", nil, .command(.bullets(.square))),
            .divider,
            .item("Numbered List", MenuShortcut("9", [.command, .shift]), .toggleNumberedList),
            .item("Checklist", MenuShortcut("l", [.command, .shift]), .command(.checklist)),
            .divider,
            .item("Remove List", nil, .command(.removeList)),
        ]),
        .item("Block Quote", MenuShortcut("'", .command), .command(.quote)),
        .item("Horizontal Rule", nil, .command(.horizontalRule)),
        .divider,
        .item("Clear Formatting", nil, .command(.clearFormatting)),
    ]

    /// View ▸ Outline (outline-folding#2.2). Always enabled; acts on the front window's rendered pane.
    public static let outline: [MenuEntry] = [
        .item("Show Everything", MenuShortcut("0", [.command, .control]), .command(.outline(.showEverything))),
        .divider,
        .item("Title 1 Only", MenuShortcut("1", [.command, .control]), .command(.outline(.titles1))),
        .item("Titles 1–2", MenuShortcut("2", [.command, .control]), .command(.outline(.titles2))),
        .item("Titles 1–3", MenuShortcut("3", [.command, .control]), .command(.outline(.titles3))),
        .item("Titles 1–4", MenuShortcut("4", [.command, .control]), .command(.outline(.titles4))),
        .item("Titles 1–5", MenuShortcut("5", [.command, .control]), .command(.outline(.titles5))),
        .item("Titles 1–6", MenuShortcut("6", [.command, .control]), .command(.outline(.titles6))),
        .divider,
        .item("Collapse All Sections", nil, .command(.collapseAllSections)),
        .item("Expand All Sections", nil, .command(.outline(.showEverything))),
    ]
}

// MARK: - Navigation and links (web-content-safety)

/// Which frame a navigation is for.
nonisolated public enum RenderedNavigationFrame: Equatable, Sendable {
    case main
    /// A frame inside the page, such as an `<iframe>`.
    case sub
    /// No target frame: a new window was asked for (`target="_blank"`, `window.open`).
    case newWindow
}

/// A navigation the page asks to make.
nonisolated public struct RenderedNavigation: Equatable, Sendable {
    public var url: URL?
    public var frame: RenderedNavigationFrame
    /// The user activated a link (WebKit's `.linkActivated`).
    public var isLinkActivation: Bool

    public init(url: URL?, frame: RenderedNavigationFrame, isLinkActivation: Bool) {
        self.url = url
        self.frame = frame
        self.isLinkActivation = isLinkActivation
    }
}

nonisolated public enum RenderedNavigationDecision: Equatable, Sendable {
    case allow
    case cancel
    /// Cancel the navigation and open this URL with the system (`NSWorkspace.open`): a web or mail address in the
    /// default app, or a local file in its default app (web-content-safety#2.4, local-files#4.1).
    case cancelAndOpen(URL)
}

// MARK: - Hosting

/// Everything one rendered editor needs.
public struct RenderedEditorConfiguration {
    public var content: RenderedContent
    /// False for read-only views (Help, Version History): rendered-editing, Requirement 9.
    public var isEditable: Bool
    public var zoom: Double
    /// The document's file, for its folder (local-files#1.1); nil when untitled.
    public var documentURL: URL?
    public var resources: RenderedPageResources
    /// nil serves no local files (read-only views).
    public var localFiles: RenderedPaneLocalFiles?
    public var controller: (any EditorControlling)?
    public var find: (any FindCoordinating)?
    public var scroll: (any ScrollCoordinating)?

    public init(content: RenderedContent, isEditable: Bool, zoom: Double, documentURL: URL?,
                resources: RenderedPageResources, localFiles: RenderedPaneLocalFiles?,
                controller: (any EditorControlling)?, find: (any FindCoordinating)?,
                scroll: (any ScrollCoordinating)?) {
        self.content = content
        self.isEditable = isEditable
        self.zoom = zoom
        self.documentURL = documentURL
        self.resources = resources
        self.localFiles = localFiles
        self.controller = controller
        self.find = find
        self.scroll = scroll
    }
}

/// One rendered editor: its web view and the calls that keep it in step with the document. The SwiftUI pane wraps
/// one; the evidence drives one directly.
public protocol RenderedEditorHosting: AnyObject {
    var webView: WKWebView { get }
    /// Where the editing script runs: `.page` for Markdown, the world named `HTMLEditingScript.contentWorldName`
    /// for HTML.
    var contentWorld: WKContentWorld { get }
    /// The document's text changed outside the pane (source pane, undo, revert): show it (rendered-editing#1.3).
    /// Text the pane itself last wrote is not shown again (rendered-editing#1.4).
    func show(_ text: String)
    func setDocumentURL(_ url: URL?)
    func setZoom(_ zoom: Double)
    /// Scripts turned on or off for an HTML page: loads the page again from its current text (html-pages#3.2).
    func setContent(_ content: RenderedContent)
    /// Returns once the page has loaded and shows the text last given.
    func waitUntilShown() async
}

/// Everything the document window gives its rendered pane.
public struct RenderedPaneConfiguration {
    public var kind: RenderedDocumentKind
    public var documentURL: URL?
    public var zoom: Double
    public var controller: any EditorControlling
    public var find: (any FindCoordinating)?
    public var scroll: (any ScrollCoordinating)?
    public var localFiles: RenderedPaneLocalFiles
    public var resources: RenderedPageResources
    /// Shown at the start of the formatting toolbar, followed by a separator (rendered-editing#3.3). The document
    /// window passes its Show Source Pane button while the source pane is hidden, else nil.
    public var leadingAccessory: AnyView?

    public init(kind: RenderedDocumentKind, documentURL: URL?, zoom: Double, controller: any EditorControlling,
                find: (any FindCoordinating)?, scroll: (any ScrollCoordinating)?, localFiles: RenderedPaneLocalFiles,
                resources: RenderedPageResources, leadingAccessory: AnyView?) {
        self.kind = kind
        self.documentURL = documentURL
        self.zoom = zoom
        self.controller = controller
        self.find = find
        self.scroll = scroll
        self.localFiles = localFiles
        self.resources = resources
        self.leadingAccessory = leadingAccessory
    }
}

/// The entry point the evidence and `app/` call: `public enum RenderedPaneUnit: RenderedPaneEntryPoint` in `src/`.
public protocol RenderedPaneEntryPoint {
    /// One per document window.
    static func makeEditorController() -> any EditorControlling
    /// The whole rendered pane: formatting toolbar, local-file access bar (when needed) and the editor, stacked.
    /// Edits are written to `text`.
    static func makeRenderedPane(text: Binding<String>, configuration: RenderedPaneConfiguration) -> AnyView
    /// A read-only rendered Markdown document, for Help and Version History (rendered-editing, Requirement 9).
    static func makeReadOnlyView(markdown: String, zoom: Double, resources: RenderedPageResources) -> AnyView
    /// One rendered editor without its toolbar, for the evidence. Edits are passed to `onTextChange`.
    static func makeEditorHost(configuration: RenderedEditorConfiguration,
                               onTextChange: @escaping (String) -> Void) -> any RenderedEditorHosting
    /// Whether a page's JavaScript is enabled (web-content-safety#1.1, #1.2).
    static func allowsContentJavaScript(in content: RenderedContent) -> Bool
    /// The decision for a navigation (web-content-safety, Requirement 2; local-files, Requirement 4).
    /// `isLoadingPage`: an HTML page is being loaded from the document's text and this is its first main-frame
    /// navigation. `baseURL` is the page's base URL (`LocalFileServing.baseURL(forDocument:)`).
    static func navigationDecision(for navigation: RenderedNavigation, in content: RenderedContent,
                                   baseURL: String, isLoadingPage: Bool,
                                   localFiles: any LocalFileServing) -> RenderedNavigationDecision
    /// The URL to open for an `openLink` message body (a ⌘-clicked link), or nil when it isn't opened
    /// (web-content-safety#2.5).
    static func linkToOpen(fromMessage body: String) -> URL?
}
