// clear-implements: local-files#3.1
// clear-implements: local-files#4.2
// clear-implements: local-files#4.3
// clear-implements: rendered-editing#1.1
// clear-implements: rendered-editing#3.2
// clear-implements: rendered-editing#6.4
// clear-implements: rendered-editing#9.1
// clear-implements: rendered-editing#9.2
// clear-implements: rendered-editing#10.3
// clear-implements: web-content-safety#1.1
// clear-implements: web-content-safety#1.2
// clear-implements: web-content-safety#2.1
// clear-implements: web-content-safety#2.2
// clear-implements: web-content-safety#2.3
// clear-implements: web-content-safety#2.5
// clear-implements: web-content-safety#2.6
// clear-implements: web-content-safety#2.7
// clear-implements: web-content-safety#2.8
import AppKit
import SwiftUI
import LocalFilesContract
import RenderedPaneContract

/// The rendered pane: the formatting toolbar, the bar offering access to local files, and the editor.
public enum RenderedPaneUnit: RenderedPaneEntryPoint {
    public static func makeEditorController() -> any EditorControlling {
        EditorController()
    }

    public static func makeRenderedPane(text: Binding<String>, configuration: RenderedPaneConfiguration) -> AnyView {
        AnyView(RenderedPane(text: text, configuration: configuration))
    }

    public static func makeReadOnlyView(markdown: String, zoom: Double, resources: RenderedPageResources) -> AnyView {
        AnyView(RenderedEditorView(
            markdown: .constant(markdown),
            configuration: RenderedEditorConfiguration(
                content: .markdown, isEditable: false, zoom: zoom, documentURL: nil, resources: resources,
                localFiles: nil, controller: nil, find: nil, scroll: nil
            )
        ))
    }

    public static func makeEditorHost(configuration: RenderedEditorConfiguration,
                                      onTextChange: @escaping (String) -> Void) -> any RenderedEditorHosting {
        RenderedEditorHost(configuration: configuration, onTextChange: onTextChange)
    }

    /// Markdown's editor is the app's own page; an HTML page's scripts run only when asked to.
    public static func allowsContentJavaScript(in content: RenderedContent) -> Bool {
        content == .markdown || content == .html(runsScripts: true)
    }

    public static func navigationDecision(for navigation: RenderedNavigation, in content: RenderedContent,
                                          baseURL: String, isLoadingPage: Bool,
                                          localFiles: any LocalFileServing) -> RenderedNavigationDecision {
        guard let url = navigation.url else { return .cancel }
        let isHTML = content != .markdown
        // Frames inside an HTML page, such as embedded videos, load as they would in a browser.
        if isHTML, navigation.frame == .sub { return .allow }
        if navigation.isLinkActivation {
            if let file = localFiles.fileURL(for: url) {
                // A relative link: open the file it points to in Markdown Studio, unless it's just a #heading in
                // this document.
                let folder = URL(string: baseURL).flatMap { localFiles.fileURL(for: $0)?.standardizedFileURL.path }
                let isThisFolder = file.standardizedFileURL.path == folder
                return isThisFolder && url.fragment != nil ? .cancel : .cancelAndOpen(.document(file))
            }
            // Only web and mail addresses go to the system; a file or an app could run something.
            guard let scheme = url.scheme?.lowercased(), Self.systemSchemes.contains(scheme) else { return .cancel }
            return .cancelAndOpen(.system(url))
        }
        // A page never opens a window of its own.
        if navigation.frame == .newWindow { return .cancel }
        if isHTML {
            // Only the page itself, loaded from the document's text; never somewhere a script sends it.
            return isLoadingPage ? .allow : .cancel
        }
        return url.isFileURL ? .allow : .cancel
    }

    /// A ⌘-clicked link opens only web and mail addresses.
    public static func linkToOpen(fromMessage body: String) -> URL? {
        guard let url = URL(string: body), let scheme = url.scheme?.lowercased(),
              systemSchemes.contains(scheme) else { return nil }
        return url
    }

    /// The schemes a link may be opened with the system for.
    private static let systemSchemes: Set<String> = ["http", "https", "mailto"]
}

/// The whole rendered pane of a document window, stacked: toolbar, access bar (when needed) and editor.
struct RenderedPane: View {
    @Binding var text: String
    let configuration: RenderedPaneConfiguration

    /// The window's controller: any `EditorControlling`, used through the protocol alone.
    private var controller: any EditorControlling { configuration.controller }

    private var isHTML: Bool { configuration.kind == .html }

    var body: some View {
        VStack(spacing: 0) {
            FormattingToolbar(controller: controller, leadingAccessory: configuration.leadingAccessory, isHTML: isHTML)
            Divider()
            if controller.isImageAccessNeeded {
                ImageAccessBar(controller: controller, access: configuration.localFiles.access,
                               documentURL: configuration.documentURL, isHTML: isHTML)
                Divider()
            }
            RenderedEditorView(
                markdown: $text,
                configuration: RenderedEditorConfiguration(
                    content: isHTML ? .html(runsScripts: controller.runsScripts) : .markdown, isEditable: true,
                    zoom: configuration.zoom, documentURL: configuration.documentURL, resources: configuration.resources,
                    localFiles: configuration.localFiles, controller: controller, find: configuration.find,
                    scroll: configuration.scroll, opener: configuration.opener
                )
            )
        }
    }
}
