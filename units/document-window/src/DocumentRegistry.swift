// clear-implements: document-window#5.1
// clear-implements: document-window#5.2
// clear-implements: document-window#5.3
// clear-implements: document-window#5.4
// clear-implements: document-window#5.5
import AppKit
import Combine
import DocumentWindowContract

/// Tracks the document window in front, so menu commands act on it.
/// An `ObservableObject` because menu commands refresh reliably for these (not for `@Observable`).
final class DocumentRegistry<Entry: AnyObject>: DocumentWindowRegistering {
    @Published private(set) var front: Entry?
    /// Bumped when the front document's rendered-view focus changes, so the Format menu updates.
    @Published private(set) var isFrontRenderedPaneFocused = false

    private let environment: any DocumentWindowEnvironment
    private let isRenderedPaneFocused: (Entry) -> Bool
    private var byWindow: [ObjectIdentifier: Entry] = [:]
    private var observers: [NSObjectProtocol] = []

    init(environment: any DocumentWindowEnvironment, isRenderedPaneFocused: @escaping (Entry) -> Bool) {
        self.environment = environment
        self.isRenderedPaneFocused = isRenderedPaneFocused
    }

    /// Written out only to leave it unoptimised: in Release builds, Xcode 26's compiler (Swift 6.3.1) crashes while
    /// inlining into this generic class's deinit.
    @_optimize(none)
    deinit {}

    func startObservingWindows() {
        guard observers.isEmpty else { return }
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: nil, queue: nil) { [weak self] note in
            let window = note.object as? NSWindow
            MainActor.assumeIsolated { self?.windowDidBecomeKey(window) }
        })
        observers.append(center.addObserver(forName: NSWindow.willCloseNotification, object: nil, queue: nil) { [weak self] note in
            let window = note.object as? NSWindow
            MainActor.assumeIsolated {
                if let window { self?.windowWillClose(window) }
            }
        })
    }

    /// The document whose window is in front, looked up now rather than from the last notification.
    func current() -> Entry? {
        for window in [environment.keyWindow, environment.mainWindow] {
            if let window, let entry = byWindow[ObjectIdentifier(window)] { return entry }
        }
        return nil
    }

    /// The frontmost other visible document window, which a new document can join as a tab.
    func frontDocumentWindow(excluding window: NSWindow) -> NSWindow? {
        environment.orderedWindows.first { candidate in
            candidate !== window && environment.isVisible(candidate) && byWindow[ObjectIdentifier(candidate)] != nil
        }
    }

    func register(_ entry: Entry, for window: NSWindow) {
        byWindow[ObjectIdentifier(window)] = entry
        if environment.keyWindow === window || window.isKeyWindow { windowDidBecomeKey(window) }
    }

    func windowDidBecomeKey(_ window: NSWindow?) {
        // Only publish real changes: every assignment to a @Published property triggers a menu update.
        let newFront = window.flatMap { byWindow[ObjectIdentifier($0)] }
        if newFront !== front { front = newFront }
        let focused = newFront.map(isRenderedPaneFocused) ?? false
        if focused != isFrontRenderedPaneFocused { isFrontRenderedPaneFocused = focused }
    }

    /// Called by a document when its rendered view gains or loses focus.
    func renderedPaneFocusChanged(_ focused: Bool, in entry: Entry) {
        // Focus means this document is in front, even if its window became key before it registered.
        if focused, front !== entry, let current = current(), current === entry {
            front = current
        }
        guard front === entry, isFrontRenderedPaneFocused != focused else { return }
        isFrontRenderedPaneFocused = focused
    }

    func windowWillClose(_ window: NSWindow) {
        let entry = byWindow.removeValue(forKey: ObjectIdentifier(window))
        let wasKey = environment.keyWindow === window || window.isKeyWindow
        guard wasKey || (entry != nil && entry === front) else { return }
        if front != nil { front = nil }
        if isFrontRenderedPaneFocused { isFrontRenderedPaneFocused = false }
    }
}

/// The app's windows, from `NSApp`.
final class AppWindowEnvironment: DocumentWindowEnvironment {
    var keyWindow: NSWindow? { NSApp.keyWindow }
    var mainWindow: NSWindow? { NSApp.mainWindow }
    var orderedWindows: [NSWindow] { NSApp.orderedWindows }
    func isVisible(_ window: NSWindow) -> Bool { window.isVisible }
}
