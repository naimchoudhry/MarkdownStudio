import AppKit
import Foundation
import WebKit
import LocalFilesContract
import MarkdownEditing
import MarkdownFormat
import SyntaxColouring
import HTMLEditing
import RenderedPaneContract
import RenderedPane

/// A file server written from local-files, Requirement 1, over an in-memory file system, so the rendered pane is
/// tested apart from the real `LocalFiles` unit.
final class B1FakeFileServer: LocalFileServing {
    var allowed: [String] = []
    var files: [String: Data] = [:]
    /// Absolute strings of every URL asked for through the scheme handler.
    var requests: [String] = []
    var blockedCount = 0

    func baseURL(forDocument document: URL?) -> String {
        guard let document else { return "" }
        let folder = document.deletingLastPathComponent().standardizedFileURL.path
        return "localfile://file" + (folder.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? folder) + "/"
    }

    func fileURL(for url: URL) -> URL? {
        guard url.scheme == LocalFileScheme.scheme else { return nil }
        return URL(fileURLWithPath: url.path)
    }

    func load(_ url: URL) -> LocalFileLoadResult {
        guard let file = fileURL(for: url) else { return .notLocalFile }
        let path = file.standardizedFileURL.path
        guard allowed.contains(where: { $0 == "/" || path.hasPrefix($0 + "/") }) else { return .blocked }
        guard let data = files[path] else { return .unreadable }
        let mime = ["png": "image/png", "css": "text/css", "js": "text/javascript", "html": "text/html"][file.pathExtension.lowercased()] ?? "application/octet-stream"
        return .file(data: data, mimeType: mime)
    }

    func makeSchemeHandler(onBlocked: @escaping @MainActor () -> Void) -> any WKURLSchemeHandler {
        B1FakeSchemeHandler(server: self, onBlocked: onBlocked)
    }
}

final class B1FakeSchemeHandler: NSObject, WKURLSchemeHandler {
    let server: B1FakeFileServer
    let onBlocked: @MainActor () -> Void

    init(server: B1FakeFileServer, onBlocked: @escaping @MainActor () -> Void) {
        self.server = server
        self.onBlocked = onBlocked
    }

    func webView(_ webView: WKWebView, start urlSchemeTask: any WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url else { return }
        server.requests.append(url.absoluteString)
        switch server.load(url) {
        case .file(let data, let mimeType):
            urlSchemeTask.didReceive(URLResponse(url: url, mimeType: mimeType, expectedContentLength: data.count, textEncodingName: nil))
            urlSchemeTask.didReceive(data)
            urlSchemeTask.didFinish()
        case .notLocalFile: urlSchemeTask.didFailWithError(URLError(.badURL))
        case .blocked:
            server.blockedCount += 1
            onBlocked()
            urlSchemeTask.didFailWithError(URLError(.noPermissionsToReadFile))
        case .unreadable: urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist))
        }
    }

    func webView(_ webView: WKWebView, stop urlSchemeTask: any WKURLSchemeTask) {}
}

/// A rendered editor host and what it posts, built through the contract.
final class B1Host {
    let host: any RenderedEditorHosting
    let server: B1FakeFileServer
    let controller: any EditorControlling

    static func resources() -> RenderedPageResources {
        RenderedPageResources(
            markdownPageHTML: MarkdownEditingUnit.editorPageHTML(converterScript: MarkdownFormatUnit.converterScriptSource,
                                                                 tokenizerScript: SyntaxColouringUnit.tokenizerScriptSource),
            htmlEditingScript: HTMLEditingUnit.editingScriptSource)
    }

    @MainActor
    init(content: RenderedContent, documentPath: String?, server: B1FakeFileServer = B1FakeFileServer(), isEditable: Bool = true) {
        self.server = server
        let controller = RenderedPaneUnit.makeEditorController()
        self.controller = controller
        let access = B1FixedAccessForPane(server: server)
        let configuration = RenderedEditorConfiguration(
            content: content, isEditable: isEditable, zoom: 1, documentURL: documentPath.map { URL(fileURLWithPath: $0) },
            resources: Self.resources(), localFiles: RenderedPaneLocalFiles(access: access, server: server),
            controller: controller, find: nil, scroll: nil)
        let box = ChangeBox()
        host = RenderedPaneUnit.makeEditorHost(configuration: configuration, onTextChange: { box.changes.append($0) })
        self.box = box
    }

    final class ChangeBox { var changes: [String] = [] }
    let box: ChangeBox
    var changes: [String] { box.changes }

    var webView: WKWebView { host.webView }

    func show(_ text: String) async {
        host.show(text)
        await host.waitUntilShown()
    }

    func call(_ body: String, _ arguments: [String: Any] = [:], world: WKContentWorld = .page) async throws -> Any? {
        try await webView.b1Call(body, arguments, world: world)
    }

    func string(_ body: String, _ arguments: [String: Any] = [:]) async throws -> String {
        (try await call(body, arguments)) as? String ?? ""
    }
}

/// Folder access that follows the fake server's allowed list.
final class B1FixedAccessForPane: FolderAccessing {
    let server: B1FakeFileServer
    init(server: B1FakeFileServer) { self.server = server }
    func canRead(_ file: URL) -> Bool {
        let path = file.standardizedFileURL.path
        return server.allowed.contains { $0 == "/" || path.hasPrefix($0 + "/") }
    }
    func requestAccess(startingAt folder: URL, in window: NSWindow?) async -> Bool { false }
}
