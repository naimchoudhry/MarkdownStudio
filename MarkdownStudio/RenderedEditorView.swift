import AppKit
import SwiftUI
import WebKit

/// Editable, rendered (WYSIWYG) view of the document, hosted in a `WKWebView`.
/// For Markdown, the page converts Markdown → HTML for display and HTML → Markdown after edits. An HTML document
/// is shown as itself, and `htmleditor.js` writes edits back into just the parts of its source that changed.
struct RenderedEditorView: NSViewRepresentable {
    enum Content: Equatable {
        case markdown
        /// An HTML page. Its own scripts are off unless `runsScripts`, when it can't be edited here.
        case html(runsScripts: Bool)

        var isHTML: Bool { self != .markdown }
        var runsScripts: Bool { self == .html(runsScripts: true) }
    }

    @Binding var markdown: String
    var controller: EditorController?
    var findController: FindController?
    var scrollSync: ScrollSync?
    var isEditable = true
    var zoom = 1.0
    /// The document's file, so images with relative paths can be found next to it.
    var documentURL: URL?
    var content = Content.markdown

    func makeCoordinator() -> Coordinator {
        Coordinator(markdown: $markdown, isEditable: isEditable, content: content)
    }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        let world = context.coordinator.world
        for name in Coordinator.messageNames {
            configuration.userContentController.add(context.coordinator, contentWorld: world, name: name)
        }
        if content.isHTML, let url = Bundle.main.url(forResource: "htmleditor", withExtension: "js"),
           let script = try? String(contentsOf: url, encoding: .utf8) {
            configuration.userContentController.addUserScript(
                WKUserScript(source: script, injectionTime: .atDocumentEnd, forMainFrameOnly: true, in: world)
            )
        }
        let fileHandler = LocalFileSchemeHandler()
        fileHandler.onBlocked = { [weak controller] in controller?.imagesWereBlocked() }
        configuration.setURLSchemeHandler(fileHandler, forURLScheme: LocalFileSchemeHandler.scheme)
        context.coordinator.baseURL = LocalFileSchemeHandler.baseURL(for: documentURL)

        let webView = WKWebView(frame: .zero, configuration: configuration)
        webView.navigationDelegate = context.coordinator
        // An HTML page has its own colours, on the white a browser gives it.
        if !content.isHTML { webView.setValue(false, forKey: "drawsBackground") }
        webView.pageZoom = zoom
        context.coordinator.webView = webView
        context.coordinator.controller = controller
        context.coordinator.findController = findController
        context.coordinator.scrollSync = scrollSync
        controller?.webView = webView
        controller?.contentWorld = world
        findController?.renderedEngine = context.coordinator
        scrollSync?.renderedPane = context.coordinator

        if content.isHTML {
            context.coordinator.loadPage(markdown)
        } else if let url = Bundle.main.url(forResource: "editor", withExtension: "html") {
            webView.loadFileURL(url, allowingReadAccessTo: url.deletingLastPathComponent())
        }
        context.coordinator.render(markdown)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        if webView.pageZoom != zoom { webView.pageZoom = zoom }
        context.coordinator.markdown = $markdown
        context.coordinator.setBaseURL(LocalFileSchemeHandler.baseURL(for: documentURL))
        if context.coordinator.content != content {
            // Scripts were turned on or off: load the page again, as it is now.
            context.coordinator.content = content
            context.coordinator.loadPage(markdown)
        }
        context.coordinator.render(markdown)
    }

    static func dismantleNSView(_ webView: WKWebView, coordinator: Coordinator) {
        for name in Coordinator.messageNames {
            webView.configuration.userContentController.removeScriptMessageHandler(forName: name, contentWorld: coordinator.world)
        }
    }

    final class Coordinator: NSObject, WKScriptMessageHandler, WKNavigationDelegate {
        static let messageNames = ["markdown", "state", "openLink", "find", "scroll"]

        var markdown: Binding<String>
        weak var webView: WKWebView?
        weak var controller: EditorController?
        weak var findController: FindController?
        weak var scrollSync: ScrollSync?
        private let isEditable: Bool
        fileprivate(set) var content: Content
        /// Markdown runs its editor in the page itself; an HTML page's editing script gets a world of its own,
        /// apart from the page's scripts.
        let world: WKContentWorld
        /// The Markdown (or HTML) the page is currently showing, used to avoid echoing edits back.
        private var displayedMarkdown: String?
        /// While the page's own scripts run, source changes load the page again, after a pause in typing.
        private var reloadTask: Task<Void, Never>?
        /// The next main-frame navigation is the page being (re)loaded from the document's text.
        private var isLoadingPage = false
        /// The text an HTML page was last loaded from.
        private var loadedText: String?
        fileprivate var pendingScrollLine: Double?
        fileprivate var isApplyingScroll = false
        private var isLoaded = false
        /// Where relative image paths resolve: the document's folder, served by `LocalFileSchemeHandler`.
        fileprivate(set) var baseURL = ""

        func setBaseURL(_ url: String) {
            guard url != baseURL else { return }
            baseURL = url
            guard isLoaded else { return }
            if content.isHTML {
                if let text = displayedMarkdown { loadPage(text) }
            } else {
                Task { _ = await call("setBaseURL(url)", ["url": url]) }
            }
        }

        init(markdown: Binding<String>, isEditable: Bool, content: Content) {
            self.markdown = markdown
            self.isEditable = isEditable
            self.content = content
            world = content.isHTML ? .world(name: "MarkdownStudio") : .page
        }

        /// Loads an HTML document as the page itself, so that its relative links, images and stylesheets
        /// resolve against its folder.
        func loadPage(_ text: String) {
            guard let webView else { return }
            reloadTask?.cancel()
            isLoaded = false
            isLoadingPage = true
            displayedMarkdown = text
            loadedText = text
            webView.loadHTMLString(text, baseURL: URL(string: baseURL))
        }

        func render(_ text: String) {
            guard text != displayedMarkdown else { return }
            if content.runsScripts {
                // Scripts may depend on the whole page loading in order, so load it again once typing pauses.
                displayedMarkdown = text
                reloadTask?.cancel()
                reloadTask = Task { [weak self] in
                    try? await Task.sleep(for: .milliseconds(600))
                    guard !Task.isCancelled, let self, let text = displayedMarkdown else { return }
                    loadPage(text)
                }
                return
            }
            displayedMarkdown = text
            guard isLoaded else { return }
            push(text)
        }

        private func push(_ text: String) {
            // When the change was made while working in this pane (such as Undo here), it keeps its own
            // scroll position; only changes made in the source pane bring it back in line with that pane.
            let followsMarkdownPane = !hasFocus
            let function = content.isHTML ? "setSource(markdown)" : "setMarkdown(markdown)"
            Task {
                _ = await call(function, ["markdown": text])
                if followsMarkdownPane { scrollSync?.renderedPaneDidReload() }
            }
        }

        private var hasFocus: Bool {
            guard let webView, let responder = webView.window?.firstResponder as? NSView else { return false }
            return responder.isDescendant(of: webView)
        }

        fileprivate func call(_ body: String, _ arguments: [String: Any] = [:]) async -> Any? {
            guard let webView else { return nil }
            return try? await webView.callAsyncJavaScript(body, arguments: arguments, contentWorld: world)
        }

        fileprivate func callForResult(_ body: String, _ arguments: [String: Any] = [:]) async -> FindResult {
            guard let json = await call(body, arguments) as? String,
                  let result = try? JSONDecoder().decode(FindResult.self, from: Data(json.utf8)) else { return FindResult() }
            return result
        }

        // MARK: WKScriptMessageHandler

        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            if message.name == "scroll", let line = message.body as? Double {
                scrollSync?.pane(.rendered, didScrollTo: line)
                return
            }
            guard let body = message.body as? String else { return }
            switch message.name {
            case "markdown":
                guard isEditable, body != displayedMarkdown else { return }
                displayedMarkdown = body
                markdown.wrappedValue = body
            case "state":
                guard let state = try? JSONDecoder().decode(EditorState.self, from: Data(body.utf8)),
                      state != controller?.state else { return }
                if state.focused && controller?.state.focused != true {
                    findController?.paneDidBecomeActive(.rendered)
                }
                controller?.state = state
            case "find":
                guard let result = try? JSONDecoder().decode(FindResult.self, from: Data(body.utf8)) else { return }
                findController?.engine(self, didUpdate: result)
            case "openLink":
                guard let url = URL(string: body), ["http", "https", "mailto"].contains(url.scheme?.lowercased()) else { return }
                NSWorkspace.shared.open(url)
            default:
                break
            }
        }

        // MARK: WKNavigationDelegate

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            isLoaded = true
            let isEditable = isEditable
            if content.isHTML {
                let loaded = loadedText ?? ""
                let editable = isEditable && !content.runsScripts
                Task {
                    _ = await call("adoptSource(source, editable)", ["source": loaded, "editable": editable])
                    // The source may have changed while the page loaded.
                    if let shown = displayedMarkdown, shown != loaded {
                        if content.runsScripts { loadPage(shown) } else { push(shown) }
                    }
                    scrollSync?.renderedPaneDidReload()
                }
                return
            }
            let text = displayedMarkdown ?? markdown.wrappedValue
            Task {
                _ = await call("setBaseURL(base); setEditable(editable); setMarkdown(markdown)",
                               ["base": baseURL, "editable": isEditable, "markdown": text])
                if isEditable { scrollSync?.renderedPaneDidReload() }
            }
        }

        func webView(
            _ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, preferences: WKWebpagePreferences
        ) async -> (WKNavigationActionPolicy, WKWebpagePreferences) {
            // Markdown's editor is the app's own page; an HTML page's scripts run only when asked to.
            preferences.allowsContentJavaScript = !content.isHTML || content.runsScripts
            return (policy(for: navigationAction), preferences)
        }

        private func policy(for navigationAction: WKNavigationAction) -> WKNavigationActionPolicy {
            guard let url = navigationAction.request.url else { return .cancel }
            // Frames inside an HTML page, such as embedded videos, load as they would in a browser.
            if content.isHTML, navigationAction.targetFrame?.isMainFrame == false { return .allow }
            if navigationAction.navigationType == .linkActivated {
                if let file = LocalFileSchemeHandler.fileURL(for: url) {
                    // A relative link: open the file it points to, unless it's just a #heading in this document.
                    let isThisFolder = file.standardizedFileURL.path == URL(string: baseURL).map { LocalFileSchemeHandler.fileURL(for: $0)?.standardizedFileURL.path } ?? nil
                    if !(isThisFolder && url.fragment != nil) { NSWorkspace.shared.open(file) }
                } else {
                    NSWorkspace.shared.open(url)
                }
                return .cancel
            }
            if content.isHTML {
                // Only the page itself, loaded from the document's text; never somewhere a script sends it.
                defer { isLoadingPage = false }
                return isLoadingPage ? .allow : .cancel
            }
            return url.isFileURL ? .allow : .cancel
        }
    }
}

extension RenderedEditorView.Coordinator: FindEngine {
    func find(_ search: FindSearch?) async -> FindResult {
        guard let search else { return await callForResult("return findSearch(null)") }
        let arguments: [String: Any] = [
            "query": search.query, "isRegex": search.isRegex, "matchCase": search.matchCase, "mode": search.mode.rawValue,
        ]
        return await callForResult("return findSearch(search)", ["search": arguments])
    }

    func selectMatch(at index: Int) async {
        _ = await call("return findSelect(index)", ["index": index])
    }

    func replaceMatch(at index: Int, with replacement: String) async -> FindResult {
        await callForResult("return findReplace(index, replacement)", ["index": index, "replacement": replacement])
    }

    func replaceAll(with replacement: String) async -> FindResult {
        await callForResult("return findReplaceAll(replacement)", ["replacement": replacement])
    }

    func selectedText() async -> String {
        await call("return selectedText()") as? String ?? ""
    }

    func focusPane() {
        guard let webView else { return }
        webView.window?.makeFirstResponder(webView)
    }
}

extension RenderedEditorView.Coordinator: LineScrollable {
    func currentLine() async -> Double {
        await call("return currentLine()") as? Double ?? 0
    }

    /// Coalesces requests: while one scroll is being applied, only the latest target is kept, so a
    /// fast trackpad scroll in the source pane never builds up a backlog of stale positions.
    func scroll(toLine line: Double) {
        pendingScrollLine = line
        guard !isApplyingScroll else { return }
        isApplyingScroll = true
        Task {
            while let next = pendingScrollLine {
                pendingScrollLine = nil
                _ = await call("scrollToLine(line)", ["line": next])
            }
            isApplyingScroll = false
        }
    }
}
