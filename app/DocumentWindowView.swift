// clear-implements: document-files#4.6
// clear-implements: document-files#4.8
// clear-implements: document-files#5.1
// clear-implements: document-files#7.1
// clear-implements: document-window#1.1
// clear-implements: document-window#1.2
// clear-implements: document-window#1.3
// clear-implements: document-window#1.4
// clear-implements: document-window#1.5
// clear-implements: document-window#1.6
// clear-implements: document-window#2.1
// clear-implements: document-window#2.3
// clear-implements: document-window#2.5
// clear-implements: document-window#2.6
// clear-implements: document-window#3.1
// clear-implements: document-window#3.4
// clear-implements: document-window#4.1
// clear-implements: document-window#5.4
// clear-implements: document-window#5.5
// clear-implements: file-path-display#2.1
// clear-implements: file-path-display#3.2
// clear-implements: file-path-display#4.1
// clear-implements: file-path-display#4.2
// clear-implements: find-replace#1.7
// clear-implements: find-replace#2.6
// clear-implements: find-replace#8.3
// clear-implements: find-replace#8.4
// clear-implements: linked-scrolling#1.1
// clear-implements: linked-scrolling#5.2
// clear-implements: rendered-editing#3.3
// clear-implements: view-options#2.6
// clear-implements: view-options#4.4
// clear-implements: window-placement#1.2
// clear-implements: window-placement#5.1
// clear-implements: window-placement#6.1
import AppKit
import DocumentFiles
import DocumentFilesContract
import DocumentWindow
import DocumentWindowContract
import FilePathDisplay
import FindReplace
import LinkedScrolling
import RenderedPane
import RenderedPaneContract
import SourcePane
import SourcePaneContract
import SwiftUI
import ViewOptions
import WindowPlacement

/// One document window (tab): the find bar, the source and rendered panes, the status bar and the toolbar.
struct DocumentWindowView: View {
    @Binding var document: DocumentFilesUnit.Document
    var fileURL: URL?
    let services: AppServices
    @State private var entry: DocumentWindowEntry

    init(document: Binding<DocumentFilesUnit.Document>, fileURL: URL?, services: AppServices) {
        _document = document
        self.fileURL = fileURL
        self.services = services
        let pinch = services.pinch
        _entry = State(initialValue: DocumentWindowEntry(defaults: services.defaults, isPinching: { pinch.isPinching }))
    }

    /// Follows the file's name, so saving under another name can change it (document-files#4.6), and the text, whose
    /// first line can name a script's interpreter (document-files#4.8).
    private var format: DocumentFormat { DocumentFilesUnit.format(for: fileURL, text: document.text) }
    private var kind: WindowContentKind { format.windowContentKind }

    var body: some View {
        let layout = entry.layout
        let find = entry.find
        VStack(spacing: 0) {
            if find.isVisible {
                FindReplaceUnit.makeFindBar(
                    controller: find, sourceName: format.name,
                    showsTargetPicker: kind.hasRenderedPane && layout.isSourcePaneVisible
                )
                Divider()
            }

            if kind.hasRenderedPane {
                splitPanes
            } else {
                sourcePane
                    .frame(minWidth: DocumentWindowLayout.sourcePaneMinWidth, maxWidth: .infinity, maxHeight: .infinity)
            }

            // The document's whole path, and Revert once the document has changed.
            if services.filePath.showsStatusBar {
                Divider()
                FilePathDisplayUnit.makeStatusBar(fileURL: fileURL, accessory: revertMenu)
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                FilePathDisplayUnit.makeShowPathButton(settings: services.filePath)
                ViewOptionsUnit.makeDarkModeMenu(appearance: services.appearance)
                ViewOptionsUnit.makeZoomButtons(zoom: services.zoom)
                if kind.hasRenderedPane {
                    LinkedScrollingUnit.makeScrollLinkControl(controller: entry.scroll, sourceName: format.name)
                }
                FindReplaceUnit.makeFindToolbarButton(controller: find)
            }
        }
        .onAppear {
            if kind.hasRenderedPane { layout.applyInitialSplit() }
            // Each tab remembers the text it opened with, for Revert to Last Opened.
            entry.revertHost.text = $document.text
            entry.revert.documentDidOpen(with: document.text)
        }
        .onChange(of: format, initial: true) { _, format in
            layout.configure(formatName: format.name, kind: format.windowContentKind)
            // With only the source pane, that's where searches run.
            if !format.hasRenderedPane { find.target = .source }
        }
        .onChange(of: layout.isSourcePaneVisible) { _, visible in
            if visible {
                // The pane is recreated at its minimum width and scrolled to the top: restore its width,
                // then bring it to where the rendered pane is.
                let scroll = entry.scroll
                Task {
                    try? await Task.sleep(for: .milliseconds(50))
                    layout.restoreSourcePaneWidth()
                    try? await Task.sleep(for: .milliseconds(100))
                    scroll.align(to: .rendered)
                    // Once more after layout has settled, in case the first pass ran too early.
                    try? await Task.sleep(for: .milliseconds(400))
                    scroll.align(to: .rendered)
                }
            } else {
                // Searches can only run in the pane that's still showing.
                find.sourcePaneDidHide()
            }
        }
        .onChange(of: entry.editor.formattingState.focused) { _, focused in
            services.registry.renderedPaneFocusChanged(focused, in: entry)
        }
        .background(FilePathDisplayUnit.makeTitleUpdater(fileURL: fileURL, showsPath: services.filePath.showsPath))
        .background(WindowReader { [entry, services] window in
            DocumentWindowUnit.prepareWindow(window)
            WindowPlacementUnit.configureTabbing(of: window)
            DocumentWindowUnit.attach(entry.layout, to: window)
            entry.revertHost.window = window
            services.registry.register(entry, for: window)
            services.placement.place(window)
            services.placement.handleNewTabButton(in: window)
        })
    }

    /// The Markdown or HTML source and the editable rendered document, side by side.
    private var splitPanes: some View {
        HSplitView {
            if entry.layout.isSourcePaneVisible {
                sourcePane
                    .frame(minWidth: DocumentWindowLayout.sourcePaneMinWidth, maxWidth: .infinity, maxHeight: .infinity)
            }
            renderedPane
                .frame(minWidth: DocumentWindowLayout.renderedPaneMinWidth, maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    /// The source pane under its header.
    private var sourcePane: some View {
        let isJSON = kind == .json
        let folding = entry.folding
        return VStack(spacing: 0) {
            DocumentWindowUnit.makeSourceHeader(
                text: document.text, formatName: format.name, kind: kind, layout: entry.layout,
                foldAll: isJSON ? { folding.foldAll() } : nil,
                unfoldAll: isJSON ? { folding.unfoldAll() } : nil
            )
            Divider()
            SourcePaneUnit.makeSourceEditorView(
                text: $document.text,
                settings: SourcePaneSettings(
                    zoom: services.zoom.zoom, syntaxLanguage: format.syntaxLanguage,
                    background: kind.hasRenderedPane ? .paper : .plain
                ),
                dependencies: SourcePaneDependencies(
                    folding: isJSON ? folding : nil, findCoordinator: entry.find, scrollCoordinator: entry.scroll,
                    textMatcher: services.matcher, tokenizer: services.tokenizer
                )
            )
        }
    }

    /// The formatting toolbar, the bar offering access to local files, and the rendered document. Made again when
    /// the document changes between Markdown and HTML.
    private var renderedPane: some View {
        let layout = entry.layout
        return RenderedPaneUnit.makeRenderedPane(
            text: $document.text,
            configuration: RenderedPaneConfiguration(
                kind: kind == .html ? .html : .markdown, documentURL: fileURL, zoom: services.zoom.zoom,
                controller: entry.editor, find: entry.find, scroll: entry.scroll, localFiles: services.localFiles,
                resources: services.resources,
                leadingAccessory: layout.isSourcePaneVisible ? nil : DocumentWindowUnit.makeSourcePaneButton(layout: layout)
            )
        )
        .id(kind)
    }

    /// The status bar's Revert menu, while the text differs from what this tab opened.
    private var revertMenu: AnyView {
        guard entry.revert.hasChanges(in: document.text) else { return AnyView(EmptyView()) }
        return DocumentFilesUnit.makeRevertMenu(model: entry.revert, text: document.text)
    }
}

/// Reports the window a view is in, once it's added to one.
struct WindowReader: NSViewRepresentable {
    let onWindow: (NSWindow) -> Void

    func makeNSView(context: Context) -> ReaderView {
        let view = ReaderView()
        view.onWindow = onWindow
        return view
    }

    func updateNSView(_ view: ReaderView, context: Context) {}

    final class ReaderView: NSView {
        var onWindow: ((NSWindow) -> Void)?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            if let window { onWindow?(window) }
        }
    }
}
