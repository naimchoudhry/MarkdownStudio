import SwiftUI

struct ContentView: View {
    @Binding var document: MarkdownDocument
    var fileURL: URL?
    @State private var controller = EditorController()
    @State private var find = FindController()
    @State private var scrollSync = ScrollSync()
    @State private var layout = PaneLayout()
    @State private var revert = DocumentRevert()
    @State private var folding = CodeFolding()
    @AppStorage(ViewZoom.key) private var zoom = 1.0
    @AppStorage(PathTitle.showPathKey) private var showsFilePath = true
    @AppStorage(PathTitle.showStatusBarKey) private var showsStatusBar = true

    /// Markdown and HTML files get both panes; other text files (code, config, plain text) only the source pane.
    private var format: DocumentFormat { DocumentFormat(url: fileURL) }

    var body: some View {
        VStack(spacing: 0) {
            if find.isVisible {
                FindBar(find: find, sourceName: format.name, showsTargetPicker: format.hasRenderedPane && layout.isMarkdownPaneVisible)
                Divider()
            }

            if format.hasRenderedPane {
                splitPanes
            } else {
                VStack(spacing: 0) {
                    SourceHeader(text: document.text, format: format, layout: layout, folding: folding)
                    Divider()
                    SourceEditorView(
                        text: $document.text, findController: find, scrollSync: scrollSync, zoom: zoom,
                        syntaxLanguage: format.syntaxLanguage, hasPaperBackground: false, folding: folding
                    )
                }
                .frame(minWidth: 280, maxWidth: .infinity, maxHeight: .infinity)
            }

            // The document's whole path, and Revert once the document has changed.
            if showsStatusBar {
                Divider()
                PathStatusBar(fileURL: fileURL) {
                    if revert.hasChanges(in: document.text) {
                        RevertMenu(revert: revert, text: document.text)
                    }
                }
            }
        }
        .toolbar {
            ToolbarItemGroup(placement: .primaryAction) {
                Toggle(isOn: $showsFilePath) {
                    Label("Show File Path", systemImage: "arrow.turn.down.right")
                }
                .toggleStyle(.button)
                .help(showsFilePath ? "Hide the file's folder path in the title and tabs" : "Show the file's folder path in the title and tabs")
                DarkModeMenu()
                ZoomButtons(zoom: zoom)
                if format.hasRenderedPane {
                    ScrollLinkButton(scrollSync: scrollSync, sourceName: format.name)
                }
                Button("Find", systemImage: "magnifyingglass") { find.toggle() }
                    .help("Show or hide Find (⌘F)")
            }
        }
        .onAppear {
            if format.hasRenderedPane { layout.applyInitialSplit() }
            // Each tab remembers the text it opened with, for Revert to Last Opened.
            let text = $document.text
            revert.documentDidOpen(with: text.wrappedValue)
            revert.currentText = { text.wrappedValue }
            revert.replaceText = { text.wrappedValue = $0 }
        }
        .onChange(of: format, initial: true) { _, format in
            layout.canHideMarkdownPane = format.hasRenderedPane
            layout.sourceName = format.name
            // With only the source pane, that's where searches run.
            if !format.hasRenderedPane { find.target = .markdown }
        }
        .onChange(of: layout.isMarkdownPaneVisible) { _, visible in
            if visible {
                // The pane is recreated at its minimum width and scrolled to the top: restore its width,
                // then bring it to where the rendered pane is.
                Task {
                    try? await Task.sleep(for: .milliseconds(50))
                    layout.restoreDividerPosition()
                    try? await Task.sleep(for: .milliseconds(100))
                    scrollSync.align(to: .rendered)
                    // Once more after layout has settled, in case the first pass ran too early.
                    try? await Task.sleep(for: .milliseconds(400))
                    scrollSync.align(to: .rendered)
                }
            } else {
                // Searches can only run in the pane that's still showing.
                find.target = .rendered
                find.renderedEngine?.focusPane()
            }
        }
        .onChange(of: controller.state.focused) { _, focused in
            ActiveDocument.shared.renderedEditorFocusChanged(focused, in: controller)
        }
        .background(PathTitle(fileURL: fileURL, showsPath: showsFilePath))
        .background(WindowReader { window in
            // Keep the content (and the split view's divider) below the title bar, toolbar and tab bar.
            window.styleMask.remove(.fullSizeContentView)
            window.tabbingIdentifier = WindowPlacement.tabbingIdentifier
            layout.window = window
            revert.window = window
            ActiveDocument.shared.register(
                DocumentControllers(editor: controller, find: find, scroll: scrollSync, layout: layout, revert: revert),
                for: window
            )
            WindowPlacement.shared.place(window)
            WindowPlacement.shared.handleNewTabButton(in: window)
        })
    }

    /// The Markdown or HTML source and the editable rendered document, side by side.
    private var splitPanes: some View {
        HSplitView {
            if layout.isMarkdownPaneVisible {
                VStack(spacing: 0) {
                    SourceHeader(text: document.text, format: format, layout: layout)
                    Divider()
                    SourceEditorView(
                        text: $document.text, findController: find, scrollSync: scrollSync, zoom: zoom,
                        syntaxLanguage: format.syntaxLanguage, hasPaperBackground: true
                    )
                }
                .frame(minWidth: 280, maxWidth: .infinity, maxHeight: .infinity)
            }

            VStack(spacing: 0) {
                FormattingToolbar(controller: controller, layout: layout, isHTML: format.isHTML)
                Divider()
                if controller.isImageAccessNeeded {
                    ImageAccessBar(controller: controller, documentURL: fileURL, isHTML: format.isHTML)
                    Divider()
                }
                RenderedEditorView(
                    markdown: $document.text, controller: controller, findController: find, scrollSync: scrollSync, zoom: zoom,
                    documentURL: fileURL, content: format.isHTML ? .html(runsScripts: controller.runsScripts) : .markdown
                )
            }
            .frame(minWidth: 360, maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

/// Zooms the text in both panes; the tooltips show the current zoom.
private struct ZoomButtons: View {
    let zoom: Double

    var body: some View {
        ControlGroup {
            Button("Zoom Out", systemImage: "textformat.size.smaller") { ViewZoom.zoomOut() }
                .disabled(zoom <= ViewZoom.levels.first! + 0.001)
                .help("Zoom Out (⌘−) — currently \(ViewZoom.percentage(zoom))")
            Button("Zoom In", systemImage: "textformat.size.larger") { ViewZoom.zoomIn() }
                .disabled(zoom >= ViewZoom.levels.last! - 0.001)
                .help("Zoom In (⌘+) — currently \(ViewZoom.percentage(zoom))")
        } label: {
            Label("Zoom", systemImage: "textformat.size")
        }
    }
}

/// Toggles linked scrolling, plus a menu choosing which pane the other aligns to when linking is turned on.
private struct ScrollLinkButton: View {
    @Bindable var scrollSync: ScrollSync
    /// "Markdown" or "HTML", naming the source pane.
    let sourceName: String

    private func title(_ pane: ScrollSync.Pane) -> String { pane == .markdown ? sourceName : pane.title }

    var body: some View {
        ControlGroup {
            Toggle(isOn: $scrollSync.isLinked) {
                Label("Link Scrolling", systemImage: "arrow.up.and.down.text.horizontal")
            }
            .toggleStyle(.button)
            .help(scrollSync.isLinked
                  ? "Scrolling is linked (⌥⌘L). Click to scroll the panes independently."
                  : "Scrolling is independent (⌥⌘L). Click to link and align to the \(title(scrollSync.anchor)) pane.")

            Menu {
                Picker("When Linking, Align To", selection: $scrollSync.anchor) {
                    ForEach(ScrollSync.Pane.allCases) { pane in
                        Text("\(title(pane)) Pane").tag(pane)
                    }
                }
                .pickerStyle(.inline)
                Divider()
                Button("Align Rendered to \(sourceName) Now") { scrollSync.align(to: .markdown) }
                Button("Align \(sourceName) to Rendered Now") { scrollSync.align(to: .rendered) }
            } label: {
                Label("Scrolling Options", systemImage: "chevron.down")
            }
            .menuIndicator(.hidden)
            .help("Choose which pane to align to")
        } label: {
            Label("Link Scrolling", systemImage: "arrow.up.and.down.text.horizontal")
        }
    }
}

/// Hides or shows the Markdown (or HTML) pane. It sits at the start of that pane's header, and moves to the start
/// of the formatting toolbar while the pane is hidden.
struct MarkdownPaneButton: View {
    let layout: PaneLayout

    var body: some View {
        let visible = layout.isMarkdownPaneVisible
        // A panel with an arrow pointing the way it will go: collapse left, or expand back out.
        Button(
            visible ? "Hide \(layout.sourceName) Pane" : "Show \(layout.sourceName) Pane",
            systemImage: visible ? "rectangle.lefthalf.inset.filled.arrow.left" : "rectangle.righthalf.inset.filled.arrow.right"
        ) {
            layout.toggleMarkdownPane()
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        // Accent-coloured only while the pane is hidden and can be brought back.
        .foregroundStyle(visible ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tint))
        .help(visible ? "Hide the \(layout.sourceName) pane (⌃⌘M)" : "Show the \(layout.sourceName) pane (⌃⌘M)")
    }
}

/// Title bar for the source pane, matching the height of the formatting toolbar. It names the file's
/// format, such as Markdown or Swift.
private struct SourceHeader: View {
    let text: String
    let format: DocumentFormat
    let layout: PaneLayout
    var folding: CodeFolding?

    var body: some View {
        HStack {
            if format.hasRenderedPane {
                MarkdownPaneButton(layout: layout)
            }
            Label(format.name, systemImage: "number")
                .font(.callout.weight(.medium))
            Spacer()
            if let folding, format.syntaxLanguage == "json" {
                HStack(spacing: 2) {
                    Button("Fold All", systemImage: "arrow.down.right.and.arrow.up.left") { folding.foldAll() }
                        .help("Collapse every object and array inside the top level")
                    Button("Unfold All", systemImage: "arrow.up.left.and.arrow.down.right") { folding.unfoldAll() }
                        .help("Expand every collapsed object and array")
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .padding(.trailing, 6)
            }
            Group {
                if format.isMarkdown {
                    Text("\(wordCount) words")
                } else {
                    Text("\(lineCount) lines")
                }
            }
            .font(.callout)
            .monospacedDigit()
            .foregroundStyle(.secondary)
        }
        .padding(.leading, format.hasRenderedPane ? 10 : 12)
        .padding(.trailing, 12)
        .frame(height: 36)
        .background(.bar)
    }

    private var wordCount: Int {
        text.split(whereSeparator: { $0.isWhitespace }).count
    }

    private var lineCount: Int {
        guard !text.isEmpty else { return 0 }
        let newlines = text.utf8.reduce(0) { $1 == 0x0A ? $0 + 1 : $0 }
        return text.utf8.last == 0x0A ? newlines : newlines + 1
    }
}

#Preview {
    ContentView(document: .constant(MarkdownDocument(text: "# Hello\n\nSome **bold** text.")), fileURL: nil)
}
