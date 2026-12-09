// clear-implements: document-files#5.1
// clear-implements: document-files#5.2
// clear-implements: document-files#5.3
// clear-implements: document-files#6.1
// clear-implements: document-files#6.2
// clear-implements: document-files#7.1
// clear-implements: document-files#7.2
import DocumentFilesContract
import SwiftUI

/// Revert for one tab (window): back to the text as it was when this tab opened the document, back to
/// the last save, or browse all versions. Each tab keeps its own "last opened" text.
final class DocumentRevert: DocumentRevertModel {
    /// The document's text when this tab opened it.
    private(set) var openedText: String?
    /// The tab's window and document, which do the replacing, confirming and standard reverts. Held strongly:
    /// the app's host is a small adapter that refers to its window weakly.
    private let host: any DocumentRevertHost

    init(host: any DocumentRevertHost) {
        self.host = host
    }

    func documentDidOpen(with text: String) {
        if openedText == nil { openedText = text }
    }

    /// Whether `text` differs from what this tab opened, so the Revert menu should show.
    func hasChanges(in text: String) -> Bool {
        guard let openedText else { return false }
        return text != openedText
    }

    var canRevertToLastOpened: Bool {
        guard let openedText else { return false }
        return host.currentText() != openedText
    }

    var canRevertToLastSaved: Bool { host.hasFile && host.hasUnsavedChanges }
    var canBrowseVersions: Bool { host.hasFile }

    /// Asks first; the revert itself can be undone with Edit ▸ Undo.
    func revertToLastOpened() async -> RevertOutcome {
        guard let openedText, canRevertToLastOpened else { return .unavailable }
        guard await host.confirmRevertToLastOpened() else { return .cancelled }
        host.replaceText(with: openedText)
        return .reverted
    }

    /// The standard File ▸ Revert To Saved, which asks for confirmation itself.
    func revertToLastSaved() {
        guard canRevertToLastSaved else { return }
        host.revertToSaved()
    }

    /// The standard Time Machine-style version browser.
    func browseVersions() {
        guard canBrowseVersions else { return }
        host.browseVersions()
    }
}

/// Status bar menu for reverting the tab's document.
struct RevertMenu: View {
    let revert: any DocumentRevertModel
    /// The document's text, so the menu's enabled states are worked out again whenever it changes.
    let text: String

    var body: some View {
        Menu {
            Button(DocumentRevertText.revertToLastOpened) { Task { await revert.revertToLastOpened() } }
                .disabled(!revert.canRevertToLastOpened)
            Button(DocumentRevertText.revertToLastSaved) { revert.revertToLastSaved() }
                .disabled(!revert.canRevertToLastSaved)
            Divider()
            Button(DocumentRevertText.browseAllVersions) { revert.browseVersions() }
                .disabled(!revert.canBrowseVersions)
        } label: {
            Label(DocumentRevertText.menuTitle, systemImage: DocumentRevertText.menuSymbol)
                .labelStyle(.titleAndIcon)
        }
        .menuStyle(.borderlessButton)
        .controlSize(.small)
        .font(.subheadline)
        .fixedSize()
        .help(DocumentRevertText.menuHelp)
    }
}
