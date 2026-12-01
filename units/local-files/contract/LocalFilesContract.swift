// clear-contract: local-files, web-content-safety
import AppKit
import Foundation
import WebKit

// Local files: images, stylesheets and other files next to a document, shown in the rendered pane. The app is
// sandboxed, so it can read only the document it opened; files next to it need the user's permission, given once
// per folder in an Open panel and remembered with security-scoped bookmarks. The rendered pane can't read files
// itself: it asks for them with `localfile:` URLs, served by `LocalFileServing`.

/// The URL scheme the rendered pane uses for local files: `localfile://file/<absolute path>`.
nonisolated public enum LocalFileScheme {
    public static let scheme = "localfile"
    public static let host = "file"
}

/// Stored state (compatible with release 1.7): the folders the user has allowed.
nonisolated public enum FolderAccessStorage {
    /// User-defaults key. Value: a dictionary `[String: Data]` from a folder's standardized path (as
    /// `URL.standardizedFileURL.path`, no trailing slash) to a security-scoped bookmark of that folder
    /// (`URL.bookmarkData(options: .withSecurityScope)`). App-wide: every window and launch shares it.
    public static let bookmarksKey = "ImageFolderBookmarks"
}

/// What serving a `localfile:` URL gives (local-files#1.4).
nonisolated public enum LocalFileLoadResult: Equatable, Sendable {
    /// The file's contents, with the MIME type for its extension (local-files#1.5).
    case file(data: Data, mimeType: String)
    /// The URL isn't a `localfile:` URL. The request fails with `URLError.badURL`.
    case notLocalFile
    /// The file isn't inside an allowed folder. The request fails with `URLError.noPermissionsToReadFile`, and the
    /// handler's `onBlocked` is called.
    case blocked
    /// The file couldn't be read. The request fails with `URLError.fileDoesNotExist`.
    case unreadable
}

/// Security-scoped bookmarks, injected so the evidence can control them.
public protocol SecurityScopedBookmarking: AnyObject {
    /// A security-scoped bookmark of `folder`.
    func bookmarkData(for folder: URL) throws -> Data
    /// Resolves a security-scoped bookmark.
    func resolve(_ data: Data) throws -> (url: URL, isStale: Bool)
    /// Starts access to a resolved bookmark's URL; false when it can't.
    func startAccessing(_ url: URL) -> Bool
}

/// Asks the user to choose a folder (an `NSOpenPanel`), injected so the evidence can control it.
public protocol FolderChoosing: AnyObject {
    /// The chosen folder, or nil when the user cancelled. `prompt` and `message` are
    /// `LocalFilesText.panelPrompt` and `.panelMessage`. Shown as a sheet on `window`, or as a modal panel when
    /// `window` is nil.
    func chooseFolder(startingAt folder: URL, prompt: String, message: String, in window: NSWindow?) async -> URL?
}

/// The folders the user has allowed (local-files, Requirement 2). One instance is shared by the whole app.
public protocol FolderAccessing: AnyObject {
    /// Whether `file` is inside an allowed folder, starting access to that folder if needed (local-files#2.1–#2.5).
    func canRead(_ file: URL) -> Bool
    /// Asks the user to allow a folder, starting at `folder`. Returns whether they did (local-files#2.6).
    func requestAccess(startingAt folder: URL, in window: NSWindow?) async -> Bool
}

/// Serves local files to the rendered pane (local-files, Requirement 1).
public protocol LocalFileServing: AnyObject {
    /// The page base URL for a document: `localfile://file/<document's folder>/`, or "" for an untitled document
    /// (local-files#1.1).
    func baseURL(forDocument document: URL?) -> String
    /// The file a `localfile:` URL refers to, or nil for any other URL (local-files#1.6).
    func fileURL(for url: URL) -> URL?
    /// What a request for `url` gives (local-files#1.4).
    func load(_ url: URL) -> LocalFileLoadResult
    /// A scheme handler for `LocalFileScheme.scheme` that answers each request as `load` does, calling `onBlocked`
    /// whenever a request is `.blocked`.
    func makeSchemeHandler(onBlocked: @escaping @MainActor () -> Void) -> any WKURLSchemeHandler
}

/// Text the user sees (local-files#2.6, Requirement 3).
nonisolated public enum LocalFilesText {
    public static let panelPrompt = "Allow"
    public static let panelMessage = "Allow Markdown Studio to show images from this folder and the folders inside it. "
        + "If the document's images are elsewhere, choose a folder that contains them."
    public static let markdownAccessBarMessage = "Allow access to show this document's images."
    public static let htmlAccessBarMessage = "Allow access to show this page's images and styles."
    public static let notNowButton = "Not Now"
    public static let allowAccessButton = "Allow Access…"
}

/// The entry point the evidence and `app/` call: `public enum LocalFilesUnit: LocalFilesEntryPoint` in `src/`.
public protocol LocalFilesEntryPoint {
    /// The app-wide folder access, storing bookmarks in `defaults` under `FolderAccessStorage.bookmarksKey`.
    static func makeFolderAccess(defaults: UserDefaults, bookmarks: any SecurityScopedBookmarking,
                                 chooser: any FolderChoosing) -> any FolderAccessing
    /// Real security-scoped bookmarks.
    static func makeSystemBookmarks() -> any SecurityScopedBookmarking
    /// A real Open panel that chooses one folder.
    static func makeOpenPanelChooser() -> any FolderChoosing
    /// A file server reading through `readFile` (the app passes `Data(contentsOf:)`).
    static func makeFileServer(access: any FolderAccessing,
                               readFile: @escaping (URL) throws -> Data) -> any LocalFileServing
    /// The MIME type served for a file extension (local-files#1.5).
    static func mimeType(forPathExtension pathExtension: String) -> String
}
