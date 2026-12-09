// clear-implements: find-replace#8.1
// clear-implements: find-replace#11.8
// clear-implements: html-pages#1.1
// clear-implements: html-pages#1.2
// clear-implements: html-pages#1.4
// clear-implements: html-pages#1.5
// clear-implements: html-pages#3.2
// clear-implements: html-pages#3.3
// clear-implements: html-pages#3.4
// clear-implements: html-pages#4.2
// clear-implements: linked-scrolling#6.2
// clear-implements: linked-scrolling#6.3
// clear-implements: linked-scrolling#9.1
// clear-implements: local-files#1.2
// clear-implements: local-files#1.3
// clear-implements: local-files#3.2
// clear-implements: local-files#3.3
// clear-implements: local-files#4.2
// clear-implements: local-files#4.3
// clear-implements: outline-folding#3.3
// clear-implements: rendered-editing#1.1
// clear-implements: rendered-editing#1.3
// clear-implements: rendered-editing#1.4
// clear-implements: rendered-editing#1.5
// clear-implements: rendered-editing#2.2
// clear-implements: rendered-editing#3.8
// clear-implements: rendered-editing#5.13
// clear-implements: rendered-editing#6.4
// clear-implements: rendered-editing#6.5
// clear-implements: rendered-editing#9.1
// clear-implements: rendered-editing#9.2
// clear-implements: rendered-editing#10.1
// clear-implements: rendered-editing#10.2
// clear-implements: rendered-editing#10.3
// clear-implements: web-content-safety#1.1
// clear-implements: web-content-safety#1.2
// clear-implements: web-content-safety#1.3
// clear-implements: web-content-safety#2.1
// clear-implements: web-content-safety#2.2
// clear-implements: web-content-safety#2.3
// clear-implements: web-content-safety#2.5
// clear-implements: web-content-safety#2.6
// clear-implements: web-content-safety#2.7
// clear-implements: web-content-safety#2.8
// clear-implements: web-content-safety#3.4
// clear-implements: web-content-safety#4.1
import AppKit
import SwiftUI
import WebKit
import FindReplaceContract
import LinkedScrollingContract
import LocalFilesContract
import MarkdownEditingContract
import HTMLEditingContract
import RenderedPaneContract

/// Editable, rendered (WYSIWYG) view of the document, hosted in a `WKWebView`.
/// For Markdown, the page converts Markdown → HTML for display and HTML → Markdown after edits. An HTML document
/// is shown as itself, and `htmleditor.js` writes edits back into just the parts of its source that changed.
struct RenderedEditorView: NSViewRepresentable {
    @Binding var markdown: String
    var configuration: RenderedEditorConfiguration

    func makeCoordinator() -> RenderedEditorHost {
        let markdown = $markdown
        return RenderedEditorHost(configuration: configuration) { markdown.wrappedValue = $0 }
    }

    func makeNSView(context: Context) -> WKWebView {
        context.coordinator.show(markdown)
        return context.coordinator.webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        let host = context.coordinator
        let markdown = $markdown
        host.onTextChange = { markdown.wrappedValue = $0 }
        host.setZoom(configuration.zoom)
        host.setDocumentURL(configuration.documentURL)
        host.setContent(configuration.content)
        host.show(markdown.wrappedValue)
    }
}

/// One rendered editor: the web view, its page, and the glue to find, linked scrolling and local files.
final class RenderedEditorHost: NSObject, RenderedEditorHosting, RenderedEditorCommanding, WKNavigationDelegate {
    let webView: WKWebView
    /// Markdown runs its editor in the page itself; an HTML page's editing script gets a world of its own,
    /// apart from the page's scripts.
    let contentWorld: WKContentWorld
    var onTextChange: (String) -> Void

    private(set) var content: RenderedContent
    private let isEditable: Bool
    private let resources: RenderedPageResources
    private let fileServer: any LocalFileServing
    private weak var controller: (any EditorControlling)?
    /// Opens every address the pane hands on: followed links and ⌘-clicked links.
    private let opener: any RenderedLinkOpening
    private weak var findCoordinator: (any FindCoordinating)?
    private weak var scrollCoordinator: (any ScrollCoordinating)?

    /// The Markdown (or HTML) the page is currently showing, used to avoid echoing edits back.
    private var displayedMarkdown: String?
    /// The text the page has finished showing.
    private var shownText: String?
    private var shownWaiters: [CheckedContinuation<Void, Never>] = []
    /// While the page's own scripts run, source changes load the page again, after a pause in typing.
    private var reloadTask: Task<Void, Never>?
    /// An HTML page is loaded from the document's text when it's first shown.
    private var hasStartedLoading = false
    /// The next main-frame navigation is the page being (re)loaded from the document's text.
    private var isLoadingPage = false
    /// The text an HTML page was last loaded from.
    private var loadedText: String?
    private var pendingScrollLine: Double?
    private var isApplyingScroll = false
    private var isLoaded = false
    /// Where relative image paths resolve: the document's folder, served as `localfile:` URLs.
    private var baseURL = ""

    private var isHTML: Bool { content != .markdown }
    private var runsScripts: Bool { content == .html(runsScripts: true) }
    /// False while the pane is read-only or an HTML page's scripts run: formatting commands are ignored then,
    /// without moving the focus.
    private var isPaneEditable: Bool { isEditable && !runsScripts }

    init(configuration: RenderedEditorConfiguration, onTextChange: @escaping (String) -> Void) {
        content = configuration.content
        isEditable = configuration.isEditable
        resources = configuration.resources
        fileServer = configuration.localFiles?.server ?? NoLocalFileServer()
        let controller = configuration.controller
        self.controller = controller
        opener = configuration.opener ?? SystemLinkOpener()
        findCoordinator = configuration.find
        scrollCoordinator = configuration.scroll
        self.onTextChange = onTextChange
        let isHTML = configuration.content != .markdown
        contentWorld = isHTML ? .world(name: HTMLEditingScript.contentWorldName) : .page

        let webConfiguration = WKWebViewConfiguration()
        let messageHandler = WeakScriptMessageHandler()
        let messageNames = isHTML ? HTMLEditorMessage.allCases.map(\.rawValue) : MarkdownEditorMessage.allCases.map(\.rawValue)
        for name in messageNames {
            webConfiguration.userContentController.add(messageHandler, contentWorld: contentWorld, name: name)
        }
        if isHTML {
            webConfiguration.userContentController.addUserScript(
                WKUserScript(source: resources.htmlEditingScript, injectionTime: .atDocumentEnd, forMainFrameOnly: true,
                             in: contentWorld)
            )
        }
        if let localFiles = configuration.localFiles {
            let fileHandler = localFiles.server.makeSchemeHandler { [weak controller] in
                // Files whose folder couldn't be read: offer access.
                guard let controller, !controller.isImageAccessNeeded else { return }
                controller.isImageAccessNeeded = true
            }
            webConfiguration.setURLSchemeHandler(fileHandler, forURLScheme: LocalFileScheme.scheme)
        }
        baseURL = fileServer.baseURL(forDocument: configuration.documentURL)

        // Laid out at a window's size until it's placed in one, so the page's text is measured as in the app.
        webView = RenderedWebView(frame: NSRect(x: 0, y: 0, width: 800, height: 600), configuration: webConfiguration,
                                  keepsTextSubstitutionsOff: configuration.isEditable)
        super.init()
        messageHandler.target = self
        webView.navigationDelegate = self
        // An HTML page has its own colours, on the white a browser gives it.
        if !isHTML { webView.setValue(false, forKey: "drawsBackground") }
        webView.pageZoom = configuration.zoom
        controller?.editor = self
        findCoordinator?.register(self, for: .rendered)
        scrollCoordinator?.register(self, as: .rendered)

        if !isHTML {
            // The app's own page, loaded under a file: URL as in release 1.7.
            hasStartedLoading = true
            webView.loadHTMLString(resources.markdownPageHTML, baseURL: Self.markdownPageURL)
        }
    }

    /// The Markdown editor page's URL: where `editor.html` sat in the app's resources.
    private static var markdownPageURL: URL {
        (Bundle.main.resourceURL ?? URL(fileURLWithPath: "/")).appendingPathComponent("editor.html")
    }

    // MARK: Keeping in step with the document

    func setDocumentURL(_ url: URL?) {
        let url = fileServer.baseURL(forDocument: url)
        guard url != baseURL else { return }
        baseURL = url
        if isHTML {
            if hasStartedLoading { loadPage(displayedMarkdown ?? "") }
        } else if isLoaded {
            Task { _ = await call("\(MarkdownEditorScriptAPI.setBaseURL)(url)", ["url": url]) }
        }
    }

    func setZoom(_ zoom: Double) {
        if webView.pageZoom != zoom { webView.pageZoom = zoom }
    }

    func setContent(_ content: RenderedContent) {
        // Only scripts can be turned on or off: a Markdown pane stays Markdown and an HTML pane HTML.
        guard content != self.content, content != .markdown, isHTML else { return }
        // Scripts were turned on or off: load the page again, as it is now.
        self.content = content
        if hasStartedLoading { loadPage(displayedMarkdown ?? "") }
    }

    func show(_ text: String) {
        guard text != displayedMarkdown else { return }
        if isHTML && !hasStartedLoading {
            loadPage(text)
            return
        }
        if runsScripts {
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

    func waitUntilShown() async {
        if isHTML && !hasStartedLoading { loadPage(displayedMarkdown ?? "") }
        guard !isShowingLatest else { return }
        await withCheckedContinuation { shownWaiters.append($0) }
    }

    private var isShowingLatest: Bool {
        isLoaded && shownText == (displayedMarkdown ?? "")
    }

    private func didShow(_ text: String) {
        shownText = text
        guard isShowingLatest else { return }
        let waiters = shownWaiters
        shownWaiters = []
        for waiter in waiters { waiter.resume() }
    }

    /// Loads an HTML document as the page itself, so that its relative links, images and stylesheets
    /// resolve against its folder.
    private func loadPage(_ text: String) {
        reloadTask?.cancel()
        reloadTask = nil
        hasStartedLoading = true
        isLoaded = false
        isLoadingPage = true
        displayedMarkdown = text
        loadedText = text
        webView.loadHTMLString(text, baseURL: URL(string: baseURL))
    }

    private func push(_ text: String) {
        // When the change was made while working in this pane (such as Undo here), it keeps its own
        // scroll position; only changes made in the source pane bring it back in line with that pane.
        let followsSourcePane = !hasFocus
        let function = isHTML ? "\(HTMLEditorScriptAPI.setSource)(markdown)" : "\(MarkdownEditorScriptAPI.setMarkdown)(markdown)"
        Task {
            _ = await call(function, ["markdown": text])
            didShow(text)
            if followsSourcePane { scrollCoordinator?.renderedPaneDidReload() }
        }
    }

    /// Keyboard focus: the key window's first responder is in the web view. A window that isn't key has no
    /// keyboard focus, whatever its first responder.
    private var hasFocus: Bool {
        guard let window = webView.window, window.isKeyWindow,
              let responder = window.firstResponder as? NSView else { return false }
        return responder.isDescendant(of: webView)
    }

    fileprivate func call(_ body: String, _ arguments: [String: Any] = [:]) async -> Any? {
        try? await webView.callAsyncJavaScript(body, arguments: arguments, contentWorld: contentWorld)
    }

    fileprivate func callForResult(_ body: String, _ arguments: [String: Any] = [:]) async -> FindResult {
        guard let json = await call(body, arguments) as? String,
              let result = try? JSONDecoder().decode(FindResult.self, from: Data(json.utf8)) else { return FindResult() }
        return result
    }

    // MARK: Messages from the page

    fileprivate func didReceive(_ message: WKScriptMessage) {
        if message.name == RenderedScrollScriptAPI.scrollMessage, let line = message.body as? Double {
            scrollCoordinator?.pane(.rendered, didScrollTo: line)
            return
        }
        guard let body = message.body as? String else { return }
        switch message.name {
        case MarkdownEditorMessage.markdown.rawValue:
            guard isEditable, !runsScripts, body != displayedMarkdown else { return }
            displayedMarkdown = body
            didShow(body)
            onTextChange(body)
        case MarkdownEditorMessage.state.rawValue:
            guard let page = try? JSONDecoder().decode(MarkdownEditorState.self, from: Data(body.utf8)),
                  let controller else { return }
            let state = FormattingState(page)
            guard state != controller.formattingState else { return }
            if state.focused && !controller.formattingState.focused {
                findCoordinator?.paneDidBecomeActive(.rendered)
            }
            controller.formattingState = state
        case RenderedFindScriptAPI.updateMessage:
            guard let result = try? JSONDecoder().decode(FindResult.self, from: Data(body.utf8)) else { return }
            findCoordinator?.engine(self, didUpdate: result)
        case MarkdownEditorMessage.openLink.rawValue:
            guard let url = RenderedPaneUnit.linkToOpen(fromMessage: body) else { return }
            opener.open(.system(url))
        default:
            break
        }
    }

    // MARK: WKNavigationDelegate

    func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
        isLoaded = true
        let isEditable = isEditable
        if isHTML {
            let loaded = loadedText ?? ""
            let editable = isEditable && !runsScripts
            Task {
                _ = await call("\(HTMLEditorScriptAPI.adoptSource)(source, editable)", ["source": loaded, "editable": editable])
                didShow(loaded)
                // The source may have changed while the page loaded.
                if let shown = displayedMarkdown, shown != loaded {
                    if runsScripts { loadPage(shown) } else { push(shown) }
                }
                scrollCoordinator?.renderedPaneDidReload()
            }
            return
        }
        let text = displayedMarkdown ?? ""
        Task {
            _ = await call(
                "\(MarkdownEditorScriptAPI.setBaseURL)(base); \(MarkdownEditorScriptAPI.setEditable)(editable); "
                    + "\(MarkdownEditorScriptAPI.setMarkdown)(markdown)",
                ["base": baseURL, "editable": isEditable, "markdown": text]
            )
            didShow(text)
            if isEditable { scrollCoordinator?.renderedPaneDidReload() }
        }
    }

    func webView(
        _ webView: WKWebView, decidePolicyFor navigationAction: WKNavigationAction, preferences: WKWebpagePreferences
    ) async -> (WKNavigationActionPolicy, WKWebpagePreferences) {
        // Markdown's editor is the app's own page; an HTML page's scripts run only when asked to.
        preferences.allowsContentJavaScript = RenderedPaneUnit.allowsContentJavaScript(in: content)
        let frame: RenderedNavigationFrame = switch navigationAction.targetFrame?.isMainFrame {
        case .none: .newWindow
        case .some(true): .main
        case .some(false): .sub
        }
        let navigation = RenderedNavigation(url: navigationAction.request.url, frame: frame,
                                            isLinkActivation: navigationAction.navigationType == .linkActivated)
        let decision = RenderedPaneUnit.navigationDecision(for: navigation, in: content, baseURL: baseURL,
                                                           isLoadingPage: isLoadingPage, localFiles: fileServer)
        // Only the page itself, loaded from the document's text; never somewhere a script sends it.
        if isHTML, navigation.url != nil, frame != .sub, !navigation.isLinkActivation { isLoadingPage = false }
        switch decision {
        case .allow:
            return (.allow, preferences)
        case .cancel:
            return (.cancel, preferences)
        case .cancelAndOpen(let destination):
            // A link in an editable Markdown pane opens only from a ⌘-click (openLink), never by being followed.
            if !isHTML, isEditable { return (.cancel, preferences) }
            opener.open(destination)
            return (.cancel, preferences)
        }
    }
}

extension RenderedEditorHost {
    // MARK: RenderedEditorCommanding

    func run(_ command: EditorCommand) {
        guard isPaneEditable || command.isViewOnly else { return }
        if !command.isViewOnly { webView.window?.makeFirstResponder(webView) }
        let (name, value) = command.invocation
        Task { _ = await call("\(MarkdownEditorScriptAPI.editorCommand)(name, value)", ["name": name, "value": value]) }
    }

    /// Loads the page's images (and an HTML page's stylesheets) again, after access to their folder was allowed.
    func reloadLocalFiles() {
        Task { _ = await call("\(MarkdownEditorScriptAPI.reloadImages)()") }
    }

    var window: NSWindow? { webView.window }
}

extension RenderedEditorHost: FindEngine {
    func find(_ search: FindSearch?) async -> FindResult {
        guard let search else { return await callForResult("return \(RenderedFindScriptAPI.search)(null)") }
        let arguments: [String: Any] = [
            "query": search.query, "isRegex": search.isRegex, "matchCase": search.matchCase, "mode": search.mode.rawValue,
        ]
        return await callForResult("return \(RenderedFindScriptAPI.search)(search)", ["search": arguments])
    }

    func selectMatch(at index: Int) async {
        _ = await call("return \(RenderedFindScriptAPI.select)(index)", ["index": index])
    }

    func replaceMatch(at index: Int, with replacement: String) async -> FindResult {
        await callForResult("return \(RenderedFindScriptAPI.replace)(index, replacement)",
                            ["index": index, "replacement": replacement])
    }

    func replaceAll(with replacement: String) async -> FindResult {
        await callForResult("return \(RenderedFindScriptAPI.replaceAll)(replacement)", ["replacement": replacement])
    }

    func selectedText() async -> String {
        await call("return \(RenderedFindScriptAPI.selectedText)()") as? String ?? ""
    }

    func focusPane() {
        webView.window?.makeFirstResponder(webView)
    }
}

extension RenderedEditorHost: LineScrollable {
    func currentLine() async -> Double {
        await call("return \(RenderedScrollScriptAPI.currentLine)()") as? Double ?? 0
    }

    /// Coalesces requests: while one scroll is being applied, only the latest target is kept, so a
    /// fast trackpad scroll in the source pane never builds up a backlog of stale positions.
    func scroll(toLine line: Double) {
        guard !isApplyingScroll else {
            pendingScrollLine = line
            return
        }
        // The first request is applied as it is; those that arrive meanwhile keep only the latest.
        isApplyingScroll = true
        Task {
            var next: Double? = line
            while let target = next {
                _ = await call("\(RenderedScrollScriptAPI.scrollToLine)(line)", ["line": target])
                next = pendingScrollLine
                pendingScrollLine = nil
            }
            isApplyingScroll = false
        }
    }
}

/// Passes the page's messages on without keeping the editor alive: the web view's configuration holds its
/// message handlers strongly.
private final class WeakScriptMessageHandler: NSObject, WKScriptMessageHandler {
    weak var target: RenderedEditorHost?

    func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
        target?.didReceive(message)
    }
}

/// Read-only views serve no local files.
private final class NoLocalFileServer: LocalFileServing {
    func baseURL(forDocument document: URL?) -> String { "" }
    func fileURL(for url: URL) -> URL? { nil }
    func load(_ url: URL) -> LocalFileLoadResult { .notLocalFile }

    func makeSchemeHandler(onBlocked: @escaping @MainActor () -> Void) -> any WKURLSchemeHandler {
        NoLocalFileSchemeHandler()
    }
}

private final class NoLocalFileSchemeHandler: NSObject, WKURLSchemeHandler {
    func webView(_ webView: WKWebView, start task: any WKURLSchemeTask) {
        task.didFailWithError(URLError(.badURL))
    }

    func webView(_ webView: WKWebView, stop task: any WKURLSchemeTask) {}
}

/// Opens addresses as the app does when no opener is given: web and mail addresses with the system, in their
/// default app, and local files as documents in Markdown Studio, as File ▸ Open does.
private final class SystemLinkOpener: RenderedLinkOpening {
    func open(_ destination: RenderedLinkDestination) {
        switch destination {
        case .system(let url):
            NSWorkspace.shared.open(url)
        case .document(let url):
            Task {
                do {
                    _ = try await NSDocumentController.shared.openDocument(withContentsOf: url, display: true)
                } catch {
                    NSDocumentController.shared.presentError(error)
                }
            }
        }
    }
}

/// The pane's web view. In an editable pane it keeps WebKit's smart quotes, smart dashes and text replacement off,
/// so what the user types reaches the document unchanged. WebKit keeps these settings for the whole app, so they
/// are turned off again whenever the pane takes focus or a key is typed, and Edit ▸ Substitutions shows them off.
private final class RenderedWebView: WKWebView {
    private static let substitutionActions = [
        #selector(NSTextView.toggleAutomaticQuoteSubstitution(_:)),
        #selector(NSTextView.toggleAutomaticDashSubstitution(_:)),
        #selector(NSTextView.toggleAutomaticTextReplacement(_:)),
    ]
    private let keepsTextSubstitutionsOff: Bool

    init(frame: NSRect, configuration: WKWebViewConfiguration, keepsTextSubstitutionsOff: Bool) {
        self.keepsTextSubstitutionsOff = keepsTextSubstitutionsOff
        super.init(frame: frame, configuration: configuration)
        turnOffTextSubstitutions()
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { fatalError("init(coder:) is not supported") }

    override func becomeFirstResponder() -> Bool {
        turnOffTextSubstitutions()
        return super.becomeFirstResponder()
    }

    override func keyDown(with event: NSEvent) {
        turnOffTextSubstitutions()
        super.keyDown(with: event)
    }

    override func validateUserInterfaceItem(_ item: any NSValidatedUserInterfaceItem) -> Bool {
        guard keepsTextSubstitutionsOff, let action = item.action, Self.substitutionActions.contains(action) else {
            return super.validateUserInterfaceItem(item)
        }
        (item as? NSMenuItem)?.state = .off
        return false
    }

    /// Toggles each substitution WebKit has on, reading its state as WebKit reports it to the Edit menu.
    private func turnOffTextSubstitutions() {
        guard keepsTextSubstitutionsOff else { return }
        for action in Self.substitutionActions {
            let probe = NSMenuItem(title: "", action: action, keyEquivalent: "")
            _ = super.validateUserInterfaceItem(probe)
            if probe.state == .on { _ = tryToPerform(action, with: nil) }
        }
    }
}
