// clear-implements: document-window#2.3
// clear-implements: document-window#2.4
// clear-implements: document-window#3.1
// clear-implements: document-window#3.2
// clear-implements: document-window#3.3
// clear-implements: document-window#3.4
import DocumentWindowContract
import SwiftUI

/// Hides or shows the source pane. It sits at the start of that pane's header, and moves to the start
/// of the formatting toolbar while the pane is hidden.
struct SourcePaneButton: View {
    let layout: any PaneLayoutModel

    var body: some View {
        let visible = layout.isSourcePaneVisible
        let name = layout.sourceName
        // A panel with an arrow pointing the way it will go: collapse left, or expand back out.
        Button(
            visible ? DocumentWindowText.hideSourcePaneTitle(name) : DocumentWindowText.showSourcePaneTitle(name),
            systemImage: visible ? DocumentWindowText.hideSourcePaneSymbol : DocumentWindowText.showSourcePaneSymbol
        ) {
            layout.toggleSourcePane()
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
        // Accent-coloured only while the pane is hidden and can be brought back.
        .foregroundStyle(visible ? AnyShapeStyle(.secondary) : AnyShapeStyle(.tint))
        .help(visible ? DocumentWindowText.hideSourcePaneHelp(name) : DocumentWindowText.showSourcePaneHelp(name))
    }
}

/// Title bar for the source pane, matching the height of the formatting toolbar. It names the file's
/// format, such as Markdown or Swift.
struct SourceHeader: View {
    let text: String
    let formatName: String
    let kind: WindowContentKind
    let layout: any PaneLayoutModel
    var foldAll: (() -> Void)?
    var unfoldAll: (() -> Void)?

    var body: some View {
        HStack {
            if kind.hasRenderedPane {
                SourcePaneButton(layout: layout)
            }
            Label(formatName, systemImage: DocumentWindowText.headerSymbol)
                .font(.callout.weight(.medium))
            Spacer()
            if kind == .json {
                HStack(spacing: 2) {
                    Button(DocumentWindowText.foldAllTitle, systemImage: DocumentWindowText.foldAllSymbol) { foldAll?() }
                        .help(DocumentWindowText.foldAllHelp)
                    Button(DocumentWindowText.unfoldAllTitle, systemImage: DocumentWindowText.unfoldAllSymbol) { unfoldAll?() }
                        .help(DocumentWindowText.unfoldAllHelp)
                }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless)
                .foregroundStyle(.secondary)
                .padding(.trailing, 6)
            }
            Text(SourceCounts.headerText(text, kind: kind))
                .font(.callout)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .padding(.leading, kind.hasRenderedPane ? 10 : 12)
        .padding(.trailing, 12)
        .frame(height: DocumentWindowLayout.headerHeight)
        .background(.bar)
    }
}

/// The header's word and line counts.
enum SourceCounts {
    static func wordCount(_ text: String) -> Int {
        text.split(whereSeparator: { $0.isWhitespace }).count
    }

    static func lineCount(_ text: String) -> Int {
        guard !text.isEmpty else { return 0 }
        let newlines = text.utf8.reduce(0) { $1 == 0x0A ? $0 + 1 : $0 }
        return text.utf8.last == 0x0A ? newlines : newlines + 1
    }

    /// Singular for exactly one ("1 word", "1 line"), plural otherwise ("0 words", "2 lines").
    static func headerText(_ text: String, kind: WindowContentKind) -> String {
        let (count, noun) = kind == .markdown ? (wordCount(text), "word") : (lineCount(text), "line")
        return count == 1 ? "1 \(noun)" : "\(count) \(noun)s"
    }
}

/// View menu: Show or Hide <Source> Pane (⌃⌘M) for the front document; does nothing for a one-pane document.
struct SourcePaneMenuItem: View {
    let frontLayout: (any PaneLayoutModel)?

    var body: some View {
        let name = frontLayout?.sourceName ?? DocumentWindowText.sourcePaneMenuDefaultName
        Button(DocumentWindowText.sourcePaneMenuItem(name)) { frontLayout?.toggleSourcePane() }
            .keyboardShortcut(KeyEquivalent(DocumentWindowText.sourcePaneMenuKey), modifiers: [.command, .control])
    }
}
