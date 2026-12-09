// clear-implements: document-files#5.1
// clear-implements: document-window#2.2
// clear-implements: document-window#5.5
// clear-implements: find-replace#1.8
// clear-implements: linked-scrolling#2.4
// clear-implements: linked-scrolling#2.5
// clear-implements: linked-scrolling#4.3
import AppKit
import DocumentFiles
import DocumentFilesContract
import DocumentWindow
import DocumentWindowContract
import FindReplace
import FindReplaceContract
import JSONFolding
import JSONFoldingContract
import LinkedScrolling
import LinkedScrollingContract
import RenderedPane
import RenderedPaneContract

/// The controllers of one document window (tab). Registered with the document-window registry, so menu commands
/// act on the window in front.
final class DocumentWindowEntry {
    let editor: any EditorControlling
    let find: any FindControlling
    let scroll: any LinkedScrollingControlling
    let layout: any PaneLayoutModel
    let revertHost: DocumentRevertHostAdapter
    let revert: any DocumentRevertModel
    /// Folding for a JSON file's source pane, which holds it weakly, so the window keeps it.
    let folding: any JSONFoldingControlling

    /// `isPinching` is the app's pinch to zoom, which linked scrolling waits out.
    init(defaults: UserDefaults, isPinching: @escaping () -> Bool) {
        editor = RenderedPaneUnit.makeEditorController()
        find = FindReplaceUnit.makeFindController(beep: { NSSound.beep() })
        scroll = LinkedScrollingUnit.makeController(defaults: defaults, now: { .now }, isPinching: isPinching)
        layout = DocumentWindowUnit.makePaneLayout(split: nil)
        revertHost = DocumentRevertHostAdapter()
        revert = DocumentFilesUnit.makeRevertModel(host: revertHost)
        folding = JSONFoldingUnit.makeFolding()
    }
}

extension DocumentFormat {
    /// What the window shows for this format: Markdown and HTML by kind, JSON by its syntax language.
    var windowContentKind: WindowContentKind {
        switch kind {
        case .markdown: .markdown
        case .html: .html
        case .text: syntaxLanguage == JSONFoldingLanguage.name ? .json : .text
        }
    }
}
