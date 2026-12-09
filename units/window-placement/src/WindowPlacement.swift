// clear-implements: window-placement#1.1
// clear-implements: window-placement#1.2
// clear-implements: window-placement#1.3
// clear-implements: window-placement#1.4
// clear-implements: window-placement#1.5
// clear-implements: window-placement#1.6
// clear-implements: window-placement#2.1
// clear-implements: window-placement#2.2
// clear-implements: window-placement#3.1
// clear-implements: window-placement#4.1
// clear-implements: window-placement#4.2
// clear-implements: window-placement#4.3
// clear-implements: window-placement#5.2
// clear-implements: window-placement#5.3
import AppKit
import Observation
import UniformTypeIdentifiers
import WindowPlacementContract

/// Puts each new document window in a tab or its own window, according to the user's choice.
@Observable
final class WindowPlacement: WindowPlacementControlling {
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored private let readableTypes: [UTType]
    @ObservationIgnored private let environment: any WindowPlacementEnvironment
    /// Bumped on every change, so the Open Documents In picker (read from user defaults) updates.
    private var revision = 0

    init(defaults: UserDefaults, readableTypes: [UTType], environment: any WindowPlacementEnvironment) {
        self.defaults = defaults
        self.readableTypes = readableTypes
        self.environment = environment
    }

    /// File ▸ Open Documents In.
    var placement: OpenPlacement {
        get {
            _ = revision
            return OpenPlacement(rawValue: defaults.string(forKey: OpenPlacement.key) ?? "") ?? .ask
        }
        set {
            defaults.set(newValue.rawValue, forKey: OpenPlacement.key)
            revision += 1
        }
    }

    /// Windows restored at launch keep their saved arrangement.
    @ObservationIgnored private var hasFinishedLaunching = false
    /// One-off choices from Open in New Tab / New Window, used by the next windows that open.
    @ObservationIgnored private var pendingOverrides: [OpenPlacement] = []
    /// Windows already decided. Weak, so a closed window's reused address isn't mistaken for a window
    /// already placed.
    @ObservationIgnored private let decisions = NSHashTable<NSWindow>.weakObjects()

    func launchDidSettle() {
        hasFinishedLaunching = true
    }

    func arrangement(forNewWindow window: NSWindow, hasOtherDocumentWindow: Bool) -> WindowArrangement {
        // Decided already: asking again leaves the window alone.
        guard !decisions.contains(window) else { return .leaveAsIs }
        let choice = pendingOverrides.isEmpty ? placement : pendingOverrides.removeFirst()
        let arrangement: WindowArrangement
        if !hasFinishedLaunching || !hasOtherDocumentWindow {
            arrangement = .leaveAsIs
        } else {
            switch choice {
            case .ask: arrangement = .ask
            case .tab: arrangement = .tab
            case .window: arrangement = .window
            case .system: arrangement = .leaveAsIs
            }
        }
        decisions.add(window)
        return arrangement
    }

    func answerAsk(_ answer: AskAnswer, alwaysDoThis: Bool) -> WindowArrangement {
        let choice: OpenPlacement = answer == .newTab ? .tab : .window
        if alwaysDoThis { placement = choice }
        return choice == .tab ? .tab : .window
    }

    /// Called when a document window's content is installed, usually before the window is shown.
    func place(_ window: NSWindow) {
        guard !decisions.contains(window) else { return }
        let host = environment.frontDocumentWindow(excluding: window)
        let arrangement = arrangement(forNewWindow: window, hasOtherDocumentWindow: host != nil)
        guard arrangement != .leaveAsIs, let host else { return }

        // Steer AppKit's own tabbing before the window is shown; it's checked and corrected below.
        switch arrangement {
        case .tab: window.tabbingMode = .preferred
        case .window: window.tabbingMode = .disallowed
        case .ask, .leaveAsIs: break
        }
        Task {
            // Wait until the window is on screen (up to a few seconds); tabs can only be arranged then.
            for _ in 0..<60 where !window.isVisible {
                try? await Task.sleep(for: .milliseconds(50))
            }
            try? await Task.sleep(for: .milliseconds(100))
            guard window.isVisible else { return }
            if arrangement == .ask {
                await ask(about: window, host: host)
            } else {
                arrange(window, host: host, arrangement)
            }
        }
    }

    private func arrange(_ window: NSWindow, host: NSWindow, _ arrangement: WindowArrangement) {
        defer { window.tabbingMode = .automatic }
        let isTabbedWithHost = host.tabbedWindows?.contains(window) == true
        if arrangement == .tab, !isTabbedWithHost {
            host.addTabbedWindow(window, ordered: .above)
            window.makeKeyAndOrderFront(nil)
        } else if arrangement == .window, (window.tabbedWindows?.count ?? 1) > 1 {
            window.moveTabToNewWindow(nil)
            window.makeKeyAndOrderFront(nil)
        }
    }

    private func ask(about window: NSWindow, host: NSWindow) async {
        let alert = NSAlert()
        alert.messageText = WindowPlacementText.askMessage(fileName: window.representedURL?.lastPathComponent)
        alert.informativeText = WindowPlacementText.askInformative
        alert.addButton(withTitle: WindowPlacementText.askTabButton)
        alert.addButton(withTitle: WindowPlacementText.askWindowButton)
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = WindowPlacementText.askAlwaysCheckbox
        let response = await alert.beginSheetModal(for: window)
        let answer: AskAnswer = response == .alertFirstButtonReturn ? .newTab : .newWindow
        let arrangement = answerAsk(answer, alwaysDoThis: alert.suppressionButton?.state == .on)
        arrange(window, host: host, arrangement)
    }

    /// A new untitled document, placed like `openDocuments(in:)`.
    func newDocument(in placement: OpenPlacement) {
        pendingOverrides.append(placement)
        environment.makeNewDocument()
    }

    /// File ▸ Open in New Tab / Open in New Window.
    func openDocuments(in placement: OpenPlacement) async {
        let urls = await environment.chooseFilesToOpen(types: readableTypes)
        for url in urls {
            pendingOverrides.append(placement)
            // No new window opens for a document that's already open or can't be opened, so don't leave the
            // choice waiting for another one.
            if await !environment.openDocument(at: url), let index = pendingOverrides.firstIndex(of: placement) {
                pendingOverrides.remove(at: index)
            }
        }
    }

    /// Responders for the tab bar's + button, kept alive here: a window doesn't retain its next responder.
    @ObservationIgnored private let newTabResponders = NSMapTable<NSWindow, NewTabResponder>.weakToStrongObjects()

    /// Makes the tab bar's + button ask whether to create a new document or open existing ones.
    func handleNewTabButton(in window: NSWindow) {
        guard newTabResponders.object(forKey: window) == nil else { return }
        let responder = NewTabResponder(window: window, placement: self)
        // The window passes the button's action on to its next responder (SwiftUI's window controller,
        // which would create an untitled document); this responder goes in between and handles it first.
        responder.nextResponder = window.nextResponder
        window.nextResponder = responder
        newTabResponders.setObject(responder, forKey: window)
    }

    func answerNewTab(_ answer: NewTabAnswer) async {
        switch answer {
        case .newDocument: newDocument(in: .tab)
        case .open: await openDocuments(in: .tab)
        case .cancel: break
        }
    }
}
