// clear-implements: document-files#5.3
// clear-implements: document-files#5.5
// clear-implements: document-files#6.1
// clear-implements: document-files#6.2
import AppKit
import DocumentFilesContract
import SwiftUI

/// The window and document one tab's revert acts on. Refers to its window weakly; the document's text goes
/// through the document binding, so a revert is one change Edit ▸ Undo undoes.
final class DocumentRevertHostAdapter: DocumentRevertHost {
    weak var window: NSWindow?
    /// The document's text, set when the tab's content appears.
    var text: Binding<String>?

    private var document: NSDocument? {
        window.flatMap { NSDocumentController.shared.document(for: $0) }
    }

    func currentText() -> String {
        text?.wrappedValue ?? ""
    }

    func replaceText(with text: String) {
        self.text?.wrappedValue = text
    }

    func confirmRevertToLastOpened() async -> Bool {
        let alert = NSAlert()
        alert.messageText = DocumentRevertText.confirmMessage
        alert.informativeText = DocumentRevertText.confirmInformative
        alert.addButton(withTitle: DocumentRevertText.confirmButton)
        alert.addButton(withTitle: DocumentRevertText.cancelButton)
        // With no window to hold a sheet, ask with an app-modal alert instead.
        let response = if let window { await alert.beginSheetModal(for: window) } else { alert.runModal() }
        return response == .alertFirstButtonReturn
    }

    var hasFile: Bool { document?.fileURL != nil }
    var hasUnsavedChanges: Bool { document?.isDocumentEdited == true }

    func revertToSaved() {
        document?.revertToSaved(nil)
    }

    func browseVersions() {
        document?.browseVersions(nil)
    }
}
