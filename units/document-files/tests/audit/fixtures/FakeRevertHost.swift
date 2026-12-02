import Foundation
import DocumentFilesContract

/// A fake document window for the revert model. `replaceText` pushes an undo step, as the editor does.
final class FakeRevertHost: DocumentRevertHost {
    var text: String
    var hasFile: Bool
    var hasUnsavedChanges: Bool
    var confirmResult = true

    private(set) var undoStack: [String] = []
    private(set) var replaceCount = 0
    private(set) var confirmCount = 0
    private(set) var textAtConfirm: String?
    private(set) var replaceCountAtConfirm: Int?
    private(set) var revertToSavedCount = 0
    private(set) var browseVersionsCount = 0

    init(text: String = "", hasFile: Bool = false, hasUnsavedChanges: Bool = false) {
        self.text = text
        self.hasFile = hasFile
        self.hasUnsavedChanges = hasUnsavedChanges
    }

    func currentText() -> String { text }

    func replaceText(with newText: String) {
        undoStack.append(text)
        text = newText
        replaceCount += 1
    }

    func confirmRevertToLastOpened() async -> Bool {
        confirmCount += 1
        textAtConfirm = text
        replaceCountAtConfirm = replaceCount
        await Task.yield()
        await Task.yield()
        return confirmResult
    }

    func revertToSaved() { revertToSavedCount += 1 }
    func browseVersions() { browseVersionsCount += 1 }

    /// Edit ▸ Undo: undoes the last `replaceText`.
    func undo() {
        if let previous = undoStack.popLast() { text = previous }
    }
}
