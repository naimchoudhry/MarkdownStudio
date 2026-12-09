// clear-implements: local-files#1.1
// clear-implements: local-files#1.4
// clear-implements: local-files#1.5
// clear-implements: local-files#1.6
// clear-implements: local-files#2.1
// clear-implements: local-files#2.2
// clear-implements: local-files#2.3
// clear-implements: local-files#2.4
// clear-implements: local-files#2.5
// clear-implements: local-files#2.6
// clear-implements: local-files#2.7
// clear-implements: web-content-safety#4.1
import AppKit
import Foundation
import UniformTypeIdentifiers
import WebKit
import LocalFilesContract

/// Folders the user has allowed Markdown Studio to read images from. The app is sandboxed, so it can
/// only read the document it opened; images next to it need the user's permission, given once per
/// folder in an Open panel and remembered with security-scoped bookmarks.
final class FolderAccess: FolderAccessing {
    private let defaults: UserDefaults
    private let bookmarks: any SecurityScopedBookmarking
    private let chooser: any FolderChoosing
    /// Folders readable in this session, by path.
    private var readable: Set<String> = []

    init(defaults: UserDefaults, bookmarks: any SecurityScopedBookmarking, chooser: any FolderChoosing) {
        self.defaults = defaults
        self.bookmarks = bookmarks
        self.chooser = chooser
    }

    /// Whether `file` is inside an allowed folder (starting access to that folder if needed). Both paths are
    /// compared as real paths, so a link inside an allowed folder can't reach outside it.
    func canRead(_ file: URL) -> Bool {
        let path = Self.realPath(file.path)
        if readable.contains(where: { Self.path(path, isInside: $0) }) { return true }
        var stored = storedBookmarks
        for (folder, data) in stored where Self.path(path, isInside: folder) {
            guard let (url, isStale) = try? bookmarks.resolve(data), bookmarks.startAccessing(url) else {
                stored[folder] = nil
                defaults.set(stored, forKey: FolderAccessStorage.bookmarksKey)
                continue
            }
            readable.insert(folder)
            if isStale { remember(url) }
            return true
        }
        return false
    }

    /// Asks the user to allow a folder, starting at `folder`. Returns whether they did.
    func requestAccess(startingAt folder: URL, in window: NSWindow?) async -> Bool {
        guard let url = await chooser.chooseFolder(startingAt: folder, prompt: LocalFilesText.panelPrompt,
                                                   message: LocalFilesText.panelMessage, in: window) else { return false }
        readable.insert(url.standardizedFileURL.path)
        remember(url)
        return true
    }

    private var storedBookmarks: [String: Data] {
        defaults.dictionary(forKey: FolderAccessStorage.bookmarksKey) as? [String: Data] ?? [:]
    }

    private func remember(_ url: URL) {
        guard let data = try? bookmarks.bookmarkData(for: url) else { return }
        var stored = storedBookmarks
        stored[url.standardizedFileURL.path] = data
        defaults.set(stored, forKey: FolderAccessStorage.bookmarksKey)
    }

    /// `path` is a real path; `folder` is a stored (standardized) path, compared by its real path.
    private static func path(_ path: String, isInside folder: String) -> Bool {
        if folder == "/" { return true }
        let folder = realPath(folder)
        return folder == "/" || path.hasPrefix(folder + "/")
    }

    /// The absolute path with each symbolic link replaced by where it leads and each `..` applied after that. Past
    /// the first folder that doesn't exist, the rest of the path is applied as written.
    private static func realPath(_ path: String) -> String {
        var real: [String] = []
        for component in path.split(separator: "/").map(String.init) {
            switch component {
            case ".":
                continue
            case "..":
                _ = real.popLast()
            default:
                let candidate = "/" + (real + [component]).joined(separator: "/")
                if let resolved = realpath(candidate, nil) {
                    real = String(cString: resolved).split(separator: "/").map(String.init)
                    free(resolved)
                } else {
                    real.append(component)
                }
            }
        }
        return "/" + real.joined(separator: "/")
    }
}

/// Real security-scoped bookmarks.
final class SystemBookmarks: SecurityScopedBookmarking {
    func bookmarkData(for folder: URL) throws -> Data {
        try folder.bookmarkData(options: .withSecurityScope, includingResourceValuesForKeys: nil, relativeTo: nil)
    }

    func resolve(_ data: Data) throws -> (url: URL, isStale: Bool) {
        var isStale = false
        let url = try URL(resolvingBookmarkData: data, options: .withSecurityScope, relativeTo: nil,
                          bookmarkDataIsStale: &isStale)
        return (url, isStale)
    }

    func startAccessing(_ url: URL) -> Bool {
        url.startAccessingSecurityScopedResource()
    }
}

/// An Open panel that chooses one folder.
final class OpenPanelFolderChooser: FolderChoosing {
    func chooseFolder(startingAt folder: URL, prompt: String, message: String, in window: NSWindow?) async -> URL? {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.directoryURL = folder
        panel.prompt = prompt
        panel.message = message
        let response: NSApplication.ModalResponse
        if let window {
            response = await panel.beginSheetModal(for: window)
        } else {
            response = panel.runModal()
        }
        guard response == .OK else { return nil }
        return panel.url
    }
}

/// Serves files next to the document to the rendered pane, which can't read them itself. Relative image
/// paths resolve against `localfile://file/<document folder>/` (set as the page's base URL).
final class LocalFileServer: LocalFileServing {
    private let access: any FolderAccessing
    private let readFile: (URL) throws -> Data

    init(access: any FolderAccessing, readFile: @escaping (URL) throws -> Data) {
        self.access = access
        self.readFile = readFile
    }

    func baseURL(forDocument document: URL?) -> String {
        guard let folder = document?.deletingLastPathComponent() else { return "" }
        // File URLs give paths in decomposed form; the URL uses the composed form (é as %C3%A9).
        let path = folder.standardizedFileURL.path.precomposedStringWithCanonicalMapping
        var components = URLComponents()
        components.scheme = LocalFileScheme.scheme
        components.host = LocalFileScheme.host
        components.path = path.hasSuffix("/") ? path : path + "/"
        return components.url?.absoluteString ?? ""
    }

    /// The file a `localfile:` URL refers to.
    func fileURL(for url: URL) -> URL? {
        guard url.scheme == LocalFileScheme.scheme else { return nil }
        return URL(fileURLWithPath: url.path(percentEncoded: false))
    }

    func load(_ url: URL) -> LocalFileLoadResult {
        guard let file = fileURL(for: url) else { return .notLocalFile }
        guard access.canRead(file) else { return .blocked }
        guard let data = try? readFile(file) else { return .unreadable }
        return .file(data: data, mimeType: LocalFilesUnit.mimeType(forPathExtension: file.pathExtension))
    }

    func makeSchemeHandler(onBlocked: @escaping @MainActor () -> Void) -> any WKURLSchemeHandler {
        LocalFileSchemeHandler(server: self, onBlocked: onBlocked)
    }
}

/// Answers the rendered pane's `localfile:` requests as `LocalFileServer.load` does.
final class LocalFileSchemeHandler: NSObject, WKURLSchemeHandler {
    private let server: any LocalFileServing
    /// Called when a file can't be shown because its folder hasn't been allowed yet.
    private let onBlocked: @MainActor () -> Void

    init(server: any LocalFileServing, onBlocked: @escaping @MainActor () -> Void) {
        self.server = server
        self.onBlocked = onBlocked
    }

    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        guard let url = task.request.url else {
            task.didFailWithError(URLError(.badURL))
            return
        }
        switch server.load(url) {
        case .file(let data, let mimeType):
            task.didReceive(URLResponse(url: url, mimeType: mimeType, expectedContentLength: data.count, textEncodingName: nil))
            task.didReceive(data)
            task.didFinish()
        case .notLocalFile:
            task.didFailWithError(URLError(.badURL))
        case .blocked:
            onBlocked()
            task.didFailWithError(URLError(.noPermissionsToReadFile))
        case .unreadable:
            task.didFailWithError(URLError(.fileDoesNotExist))
        }
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}
}
