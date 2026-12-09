// clear-implements: document-window#5.3
// clear-implements: window-placement#1.3
// clear-implements: window-placement#4.1
// clear-implements: window-placement#4.3
// clear-implements: window-placement#5.2
import AppKit
import DocumentWindowContract
import UniformTypeIdentifiers
import WindowPlacementContract

/// What window placement needs from the rest of the app: the document-window registry and AppKit's document
/// controller and open panel.
final class AppWindowPlacementEnvironment: WindowPlacementEnvironment {
    private let registry: any DocumentWindowRegistering<DocumentWindowEntry>

    init(registry: any DocumentWindowRegistering<DocumentWindowEntry>) {
        self.registry = registry
    }

    func frontDocumentWindow(excluding window: NSWindow) -> NSWindow? {
        registry.frontDocumentWindow(excluding: window)
    }

    func makeNewDocument() {
        NSDocumentController.shared.newDocument(nil)
    }

    func chooseFilesToOpen(types: [UTType]) async -> [URL] {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = types
        panel.allowsMultipleSelection = true
        guard await panel.begin() == .OK else { return [] }
        return panel.urls
    }

    func openDocument(at url: URL) async -> Bool {
        do {
            let (_, wasAlreadyOpen) = try await NSDocumentController.shared.openDocument(withContentsOf: url, display: true)
            return !wasAlreadyOpen
        } catch {
            return false
        }
    }
}
