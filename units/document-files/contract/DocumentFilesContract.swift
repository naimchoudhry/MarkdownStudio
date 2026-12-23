// clear-contract: document-files
import Foundation
import SwiftUI
import UniformTypeIdentifiers

// MARK: - Reading and writing

/// How a file's bytes become a document's text, and back. Stored state: release 1.7 reads and writes UTF-8
/// with no other encoding, so these must not change.
nonisolated public enum DocumentTextEncoding {
    /// The only encoding files are read and written in.
    public static let encoding: String.Encoding = .utf8
    /// A NUL byte in this many leading bytes marks a file as binary.
    public static let binaryProbeLength = 8192
    /// The UTF-8 byte order mark. It is never part of a document's text; a file that starts with it is saved
    /// back with it (document-files#1.5, #2.4).
    public static let byteOrderMark: [UInt8] = [0xEF, 0xBB, 0xBF]
}

/// A file's text, and whether its bytes started with the UTF-8 byte order mark (left out of `text`).
nonisolated public struct DecodedDocumentText: Equatable, Sendable {
    /// The file's text, exactly, without the leading byte order mark.
    public let text: String
    /// True when the file started with `DocumentTextEncoding.byteOrderMark`.
    public let hasByteOrderMark: Bool

    public init(text: String, hasByteOrderMark: Bool) {
        self.text = text
        self.hasByteOrderMark = hasByteOrderMark
    }
}

/// Why a file can't be opened as a text document.
nonisolated public enum DocumentReadFailure: Error, Equatable, Sendable {
    /// The item has no regular-file contents (for example a folder or a package).
    case noFileContents
    /// A NUL byte within the first `DocumentTextEncoding.binaryProbeLength` bytes: a binary file.
    case binary
    /// The bytes aren't valid UTF-8.
    case notUTF8

    /// The Cocoa error the document system reports to the user for this failure.
    public var cocoaErrorCode: CocoaError.Code {
        switch self {
        case .noFileContents: .fileReadCorruptFile
        case .binary, .notUTF8: .fileReadInapplicableStringEncoding
        }
    }
}

/// Uniform type identifiers the app opens and saves. Stored state: they must match `Support/Info.plist`
/// (`DocumentTypeDeclaration.infoPlist`).
nonisolated public enum DocumentContentTypes {
    /// Markdown, imported (the app doesn't own it), conforming to plain text, with extensions md, markdown,
    /// mdown and mkd and MIME type text/markdown.
    public static let markdownIdentifier = "net.daringfireball.markdown"
    public static let markdownExtensions = ["md", "markdown", "mdown", "mkd"]
    public static let markdownMIMEType = "text/markdown"

    /// Types the open panel and Finder offer, in this order. `public.data` lets files with no recognised type
    /// (such as `.zshrc`) open, as long as their contents are text.
    public static let readableIdentifiers = [
        "net.daringfireball.markdown", "public.plain-text", "public.text", "public.source-code", "public.script",
        "public.shell-script", "public.json", "public.xml", "public.yaml", "com.apple.property-list", "public.data",
    ]
    /// Types a new (untitled) document can be saved as, in this order: Markdown first.
    public static let writableIdentifiers = ["net.daringfireball.markdown", "public.plain-text"]
}

/// One entry of `CFBundleDocumentTypes` in the app's Info.plist.
nonisolated public struct DocumentTypeDeclaration: Equatable, Sendable {
    public enum Rank: String, Sendable { case `default` = "Default", alternate = "Alternate" }

    public let name: String
    /// Always "Editor".
    public let role: String
    public let rank: Rank
    public let contentTypes: [String]

    public init(name: String, role: String = "Editor", rank: Rank, contentTypes: [String]) {
        self.name = name
        self.role = role
        self.rank = rank
        self.contentTypes = contentTypes
    }

    /// The document types the app declares, in Info.plist order.
    public static let infoPlist: [DocumentTypeDeclaration] = [
        DocumentTypeDeclaration(name: "Markdown Document", rank: .default, contentTypes: ["net.daringfireball.markdown"]),
        DocumentTypeDeclaration(name: "Plain Text Document", rank: .alternate, contentTypes: ["public.plain-text"]),
        DocumentTypeDeclaration(name: "Source Code and Text File", rank: .alternate, contentTypes: [
            "public.text", "public.source-code", "public.script", "public.shell-script", "public.json", "public.xml",
            "public.yaml", "com.apple.property-list",
        ]),
        DocumentTypeDeclaration(name: "Other File", rank: .alternate, contentTypes: ["public.data", "public.unix-executable"]),
    ]
}

/// The document the app's `DocumentGroup` edits: the file's whole text.
public protocol TextFileDocument: FileDocument {
    var text: String { get set }
    /// Whether the file this document was read from started with the UTF-8 byte order mark; saving writes the
    /// mark back when true (document-files#2.4). False for a document made with `init(text:)`.
    var hasByteOrderMark: Bool { get }
    init(text: String)
}

// MARK: - File formats

/// Which editor a format gets.
nonisolated public enum DocumentKind: String, CaseIterable, Sendable {
    /// Source and rendered panes; the rendered pane is editable Markdown.
    case markdown
    /// Source and rendered panes; the rendered pane is the page.
    case html
    /// A single source pane: plain text, source code, config files.
    case text
}

/// What kind of file a document is, worked out from its name, or for a name that doesn't say from the interpreter
/// that its text's first line names (document-files#4.7). The file's contents and type are never changed by it.
nonisolated public struct DocumentFormat: Equatable, Hashable, Sendable {
    /// The name shown in the source pane's header, such as "Swift" or "Plain Text".
    public let name: String
    /// The language name passed to syntax colouring (`SyntaxTokenizing.tokens(in:language:)`), or nil for none.
    public let syntaxLanguage: String?
    public let kind: DocumentKind

    public init(name: String, syntaxLanguage: String?, kind: DocumentKind) {
        self.name = name
        self.syntaxLanguage = syntaxLanguage
        self.kind = kind
    }

    /// Markdown and HTML show their source next to the rendered document.
    public var hasRenderedPane: Bool { kind != .text }

    public static let markdown = DocumentFormat(name: "Markdown", syntaxLanguage: nil, kind: .markdown)
    public static let html = DocumentFormat(name: "HTML", syntaxLanguage: "html", kind: .html)
    public static let plainText = DocumentFormat(name: "Plain Text", syntaxLanguage: nil, kind: .text)
}

// MARK: - Revert

/// What the Revert to Last Opened confirmation and the Revert menus say.
nonisolated public enum DocumentRevertText {
    public static let confirmMessage = "Revert to the version you opened?"
    public static let confirmInformative = "All changes made since this document was opened in this tab are removed. You can undo this with Edit ▸ Undo."
    public static let confirmButton = "Revert"
    public static let cancelButton = "Cancel"

    /// File menu item, after Save. Shortcut ⌥⌘Z.
    public static let fileMenuItem = "Revert to Last Opened…"
    public static let fileMenuKey: Character = "z"

    /// The status bar's Revert menu: its label and items, in order (a divider before Browse All Versions).
    public static let menuTitle = "Revert"
    public static let menuSymbol = "clock.arrow.circlepath"
    public static let revertToLastOpened = "Revert to Last Opened"
    public static let revertToLastSaved = "Revert to Last Saved"
    public static let browseAllVersions = "Browse All Versions…"
    public static let menuHelp = "Revert this document to how it was when opened or last saved, or browse earlier versions"
}

/// The document window a tab's revert acts on. The app implements it with the window's `NSDocument`.
public protocol DocumentRevertHost: AnyObject {
    /// The document's text now.
    func currentText() -> String
    /// Replaces the document's text through the editor, as one change Edit ▸ Undo can undo.
    func replaceText(with text: String)
    /// Asks the user to confirm Revert to Last Opened (a sheet on the tab's window, or an application-modal
    /// alert when the tab has no window, document-files#5.5; with `DocumentRevertText`'s message and buttons).
    /// True when they chose Revert.
    func confirmRevertToLastOpened() async -> Bool
    /// Whether the document has been saved to a file.
    var hasFile: Bool { get }
    /// Whether the document has changes since it was last saved.
    var hasUnsavedChanges: Bool { get }
    /// The standard File ▸ Revert To Saved, which asks for confirmation itself.
    func revertToSaved()
    /// The standard version browser.
    func browseVersions()
}

/// The result of Revert to Last Opened.
nonisolated public enum RevertOutcome: Equatable, Sendable {
    /// There was nothing to revert (or no text was recorded): the File menu item beeps.
    case unavailable
    case cancelled
    case reverted
}

/// Revert for one tab. Each tab keeps its own "last opened" text.
public protocol DocumentRevertModel: AnyObject {
    /// Records the text the tab opened with. Only the first call counts.
    func documentDidOpen(with text: String)
    /// The text recorded by `documentDidOpen`, or nil before it.
    var openedText: String? { get }
    /// Whether `text` differs from the text this tab opened with: the status bar shows the Revert menu.
    func hasChanges(in text: String) -> Bool
    var canRevertToLastOpened: Bool { get }
    var canRevertToLastSaved: Bool { get }
    var canBrowseVersions: Bool { get }
    /// Asks for confirmation, then puts back the text this tab opened with.
    func revertToLastOpened() async -> RevertOutcome
    func revertToLastSaved()
    func browseVersions()
}

// MARK: - Entry point

/// Implemented by `public enum DocumentFilesUnit` in `src/`.
public protocol DocumentFilesEntryPoint {
    associatedtype Document: TextFileDocument

    /// The text of a file's bytes, exactly: UTF-8, with every character kept. The same as `decodeFile(data).text`.
    static func decodeText(_ data: Data?) throws(DocumentReadFailure) -> String
    /// The bytes a document's text is saved as, with no byte order mark. The same as
    /// `encodeText(text, byteOrderMark: false)`.
    static func encodeText(_ text: String) -> Data
    /// The text of a file's bytes, exactly, and whether they started with the byte order mark, which is left out
    /// of the text (document-files#1.5). Fails as `decodeText` does.
    static func decodeFile(_ data: Data?) throws(DocumentReadFailure) -> DecodedDocumentText
    /// The bytes a document's text is saved as: `DocumentTextEncoding.byteOrderMark` first when `byteOrderMark`
    /// is true, then the text as UTF-8 (document-files#2.1, #2.4).
    static func encodeText(_ text: String, byteOrderMark: Bool) -> Data
    /// `DocumentContentTypes.readableIdentifiers` as types, for the open panel.
    static var readableContentTypes: [UTType] { get }

    /// The format of a file at `url` holding `text`; nil (an untitled document) is Markdown. Only the text's first line
    /// counts, and only for a name with no extension that isn't known by its whole name (document-files#4.7).
    static func format(for url: URL?, text: String) -> DocumentFormat

    /// The revert model for one tab.
    static func makeRevertModel(host: any DocumentRevertHost) -> any DocumentRevertModel
    /// The status bar's Revert menu. `text` is the document's text, so the items' enabled states are worked
    /// out again whenever it changes.
    static func makeRevertMenu(model: any DocumentRevertModel, text: String) -> AnyView
}
