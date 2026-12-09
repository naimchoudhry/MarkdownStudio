// clear-implements: document-window#5.1
// clear-implements: document-window#5.2
// clear-implements: document-window#5.3
// clear-implements: file-path-display#3.1
// clear-implements: help#2.3
// clear-implements: help#2.4
// clear-implements: help#4.1
// clear-implements: help#4.3
// clear-implements: local-files#2.1
// clear-implements: view-options#1.1
// clear-implements: view-options#4.3
// clear-implements: window-placement#6.2
import AppKit
import Combine
import DocumentFiles
import DocumentWindow
import DocumentWindowContract
import FilePathDisplay
import FilePathDisplayContract
import FindReplace
import FindReplaceContract
import HTMLEditing
import Help
import HelpContract
import LocalFiles
import LocalFilesContract
import MarkdownEditing
import MarkdownFormat
import RenderedPane
import RenderedPaneContract
import SwiftUI
import SyntaxColouring
import SyntaxColouringContract
import ViewOptions
import ViewOptionsContract
import WindowPlacement
import WindowPlacementContract

/// The app-wide objects, one each, made at launch and passed to the windows and menus that need them.
final class AppServices {
    let defaults = UserDefaults.standard

    let zoom: any ViewZoomControlling
    let pinch: any PinchToZooming
    let appearance: any AppAppearanceControlling
    let filePath: any FilePathDisplayControlling

    let registry: any DocumentWindowRegistering<DocumentWindowEntry>
    /// The registry, as the menus observe it.
    let frontDocument: FrontDocumentObserver
    let placement: any WindowPlacementControlling

    let localFiles: RenderedPaneLocalFiles
    let resources: RenderedPageResources
    let tokenizer: any SyntaxTokenizing
    let matcher: any TextMatching

    let guideNavigation: any GuideNavigating
    let versionHistoryMarkdown: String

    init() {
        zoom = ViewOptionsUnit.makeZoom(defaults: defaults)
        pinch = ViewOptionsUnit.makePinchToZoom(zoom: zoom)
        // Sets the whole app's appearance, including the web views' `prefers-color-scheme`.
        appearance = ViewOptionsUnit.makeAppearance(defaults: defaults) { appearance in
            switch appearance {
            case .dark: NSApp.appearance = NSAppearance(named: .darkAqua)
            case .system: NSApp.appearance = nil
            case .light: NSApp.appearance = NSAppearance(named: .aqua)
            }
        }
        filePath = FilePathDisplayUnit.makeSettings(defaults: defaults)

        let registry: any DocumentWindowRegistering<DocumentWindowEntry> = DocumentWindowUnit.makeRegistry(
            environment: DocumentWindowUnit.makeAppEnvironment(),
            isRenderedPaneFocused: { entry in entry.editor.formattingState.focused }
        )
        registry.startObservingWindows()
        self.registry = registry
        frontDocument = FrontDocumentObserver(registry: registry)
        placement = WindowPlacementUnit.makeWindowPlacement(
            defaults: defaults, readableTypes: DocumentFilesUnit.readableContentTypes,
            environment: AppWindowPlacementEnvironment(registry: registry)
        )

        let access = LocalFilesUnit.makeFolderAccess(
            defaults: defaults, bookmarks: LocalFilesUnit.makeSystemBookmarks(), chooser: LocalFilesUnit.makeOpenPanelChooser()
        )
        localFiles = RenderedPaneLocalFiles(
            access: access, server: LocalFilesUnit.makeFileServer(access: access, readFile: { try Data(contentsOf: $0) })
        )
        resources = RenderedPageResources(
            markdownPageHTML: MarkdownEditingUnit.editorPageHTML(
                converterScript: MarkdownFormatUnit.converterScriptSource,
                tokenizerScript: SyntaxColouringUnit.tokenizerScriptSource
            ),
            htmlEditingScript: HTMLEditingUnit.editingScriptSource
        )
        tokenizer = SyntaxColouringUnit.makeTokenizer()
        matcher = FindReplaceUnit.makeTextMatcher()

        guideNavigation = HelpUnit.makeGuideNavigation()
        versionHistoryMarkdown = HelpUnit.versionHistoryMarkdown(
            currentVersion: HelpUnit.versionText(bundleInfo: Bundle.main.infoDictionary)
        )
    }

    /// Shows Markdown read-only at the current zoom, for the guide and Version History.
    var renderReadOnly: (String) -> AnyView {
        { [zoom, resources] markdown in
            RenderedPaneUnit.makeReadOnlyView(markdown: markdown, zoom: zoom.zoom, resources: resources)
        }
    }
}

/// The document-window registry, as an `ObservableObject` menus can observe: SwiftUI's `@ObservedObject` needs a
/// concrete type, and `DocumentWindowUnit.makeRegistry` returns `any DocumentWindowRegistering`. It shares the
/// registry's own change publisher (always an `ObservableObjectPublisher`, document-window#5.2), so menus update
/// exactly when the registry publishes.
final class FrontDocumentObserver: ObservableObject {
    let registry: any DocumentWindowRegistering<DocumentWindowEntry>
    let objectWillChange: ObservableObjectPublisher

    init(registry: any DocumentWindowRegistering<DocumentWindowEntry>) {
        self.registry = registry
        objectWillChange = registry.objectWillChange
    }

    /// The front document's window entry, looked up now (document-window#5.1).
    func current() -> DocumentWindowEntry? { registry.current() }
    var isFrontRenderedPaneFocused: Bool { registry.isFrontRenderedPaneFocused }
}
