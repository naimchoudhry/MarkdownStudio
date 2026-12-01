import AppKit
import DocumentWindowContract
import DocumentWindow

func makeWindow() -> NSWindow {
    _ = NSApplication.shared
    let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
                          styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: true)
    window.isReleasedWhenClosed = false
    return window
}

/// The app's windows, as the registry sees them.
final class FakeWindowEnvironment: DocumentWindowEnvironment {
    var keyWindow: NSWindow?
    var mainWindow: NSWindow?
    var orderedWindows: [NSWindow] = []
    var hidden: Set<ObjectIdentifier> = []
    func isVisible(_ window: NSWindow) -> Bool { !hidden.contains(ObjectIdentifier(window)) }
}

/// An app's per-window bundle of controllers.
final class Entry {
    let name: String
    var renderedPaneFocused = false
    init(_ name: String) { self.name = name }
}

struct RegistryRig {
    let environment = FakeWindowEnvironment()
    let registry: any DocumentWindowRegistering<Entry>
    init() {
        let environment = self.environment
        _ = environment
        registry = DocumentWindowUnit.makeRegistry(environment: environment, isRenderedPaneFocused: { (entry: Entry) in entry.renderedPaneFocused })
    }
}

/// A scripted split: a width, a divider thickness and the source pane's current width.
final class FakeSplit: PaneSplitAccess {
    var laidOut = true
    var totalWidth = 901.0
    var dividerThickness = 1.0
    var sourceWidth = 300.0
    var setCalls: [Double] = []

    func sourcePaneFraction() -> Double? {
        laidOut ? sourceWidth / totalWidth : nil
    }
    func setSourcePaneFraction(_ fraction: Double) -> Bool {
        setCalls.append(fraction)
        guard laidOut else { return false }
        sourceWidth = (totalWidth - dividerThickness) * fraction
        return true
    }
    /// The user drags the divider so the source pane is `fraction` of the split.
    func userDrag(toFraction fraction: Double) { sourceWidth = totalWidth * fraction }
}
