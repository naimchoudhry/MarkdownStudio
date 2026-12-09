// clear-implements: document-window#1.4
// clear-implements: document-window#1.5
// clear-implements: document-window#2.4
// clear-implements: document-window#3.2
// clear-implements: document-window#3.3
// clear-implements: document-window#5.1
import AppKit
import DocumentWindowContract
import SwiftUI

public enum DocumentWindowUnit: DocumentWindowEntryPoint {
    public static func makeRegistry<Entry: AnyObject>(
        environment: any DocumentWindowEnvironment,
        isRenderedPaneFocused: @escaping (Entry) -> Bool
    ) -> any DocumentWindowRegistering<Entry> {
        DocumentRegistry(environment: environment, isRenderedPaneFocused: isRenderedPaneFocused)
    }

    public static func makeAppEnvironment() -> any DocumentWindowEnvironment {
        AppWindowEnvironment()
    }

    public static func makePaneLayout(split: (any PaneSplitAccess)?) -> any PaneLayoutModel {
        PaneLayout(split: split)
    }

    public static func attach(_ layout: any PaneLayoutModel, to window: NSWindow) {
        (layout as? PaneLayout)?.attach(to: window)
    }

    public static func wordCount(_ text: String) -> Int {
        SourceCounts.wordCount(text)
    }

    public static func lineCount(_ text: String) -> Int {
        SourceCounts.lineCount(text)
    }

    public static func headerCountText(_ text: String, kind: WindowContentKind) -> String {
        SourceCounts.headerText(text, kind: kind)
    }

    public static func makeSourcePaneButton(layout: any PaneLayoutModel) -> AnyView {
        AnyView(SourcePaneButton(layout: layout))
    }

    public static func makeSourceHeader(
        text: String, formatName: String, kind: WindowContentKind, layout: any PaneLayoutModel,
        foldAll: (() -> Void)?, unfoldAll: (() -> Void)?
    ) -> AnyView {
        AnyView(SourceHeader(text: text, formatName: formatName, kind: kind, layout: layout, foldAll: foldAll, unfoldAll: unfoldAll))
    }

    public static func makeSourcePaneMenuItem(frontLayout: (any PaneLayoutModel)?) -> AnyView {
        AnyView(SourcePaneMenuItem(frontLayout: frontLayout))
    }

    /// Keeps the content (and the split view's divider) below the title bar, toolbar and tab bar.
    public static func prepareWindow(_ window: NSWindow) {
        window.styleMask.remove(.fullSizeContentView)
    }
}
