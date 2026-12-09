// clear-implements: window-placement#5.1
// clear-implements: window-placement#5.2
// clear-implements: window-placement#5.3
import AppKit
import WindowPlacementContract

/// Handles the tab bar's + button by asking whether to create a new document or open existing ones,
/// in new tabs of this window.
final class NewTabResponder: NSResponder {
    private weak var window: NSWindow?
    private weak var placement: (any WindowPlacementControlling)?

    init(window: NSWindow, placement: any WindowPlacementControlling) {
        self.window = window
        self.placement = placement
        super.init()
    }

    required init?(coder: NSCoder) { fatalError("init(coder:) is not used") }

    override func newWindowForTab(_ sender: Any?) {
        guard let window else { return }
        let alert = NSAlert()
        alert.messageText = WindowPlacementText.newTabMessage
        alert.informativeText = WindowPlacementText.newTabInformative
        alert.addButton(withTitle: WindowPlacementText.newTabNewDocumentButton)
        alert.addButton(withTitle: WindowPlacementText.newTabOpenButton)
        alert.addButton(withTitle: WindowPlacementText.newTabCancelButton)
        Task {
            let answer: NewTabAnswer = switch await alert.beginSheetModal(for: window) {
            case .alertFirstButtonReturn: .newDocument
            case .alertSecondButtonReturn: .open
            default: .cancel
            }
            await placement?.answerNewTab(answer)
        }
    }
}
