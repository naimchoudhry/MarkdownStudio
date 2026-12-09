// clear-implements: view-options#1.1
// clear-implements: view-options#2.5
// clear-implements: view-options#2.6
// clear-implements: view-options#3.4
// clear-implements: view-options#4.3
// clear-implements: view-options#4.4
// clear-implements: view-options#4.5
import AppKit
import SwiftUI
import ViewOptionsContract

/// Zooms the text in both panes; the tooltips show the current zoom.
struct ZoomButtons: View {
    let zoom: any ViewZoomControlling

    var body: some View {
        let percentage = zoom.percentageText()
        ControlGroup {
            Button("Zoom Out", systemImage: "textformat.size.smaller") { zoom.zoomOut() }
                .disabled(!zoom.canZoomOut)
                .help("Zoom Out (⌘−) — currently \(percentage)")
            Button("Zoom In", systemImage: "textformat.size.larger") { zoom.zoomIn() }
                .disabled(!zoom.canZoomIn)
                .help("Zoom In (⌘+) — currently \(percentage)")
        } label: {
            Label("Zoom", systemImage: "textformat.size")
        }
    }
}

/// View menu: Zoom In, Zoom Out and Actual Size, always enabled (at a limit they leave the zoom as it is).
/// Zoom In also answers ⌘=, which has no menu item of its own.
struct ZoomMenuItems: View {
    let zoom: any ViewZoomControlling
    /// Kept for as long as the menu, so the alternate keys work with or without a window open.
    @State private var alternateKeys: ZoomAlternateKeys

    init(zoom: any ViewZoomControlling) {
        self.zoom = zoom
        _alternateKeys = State(initialValue: ZoomAlternateKeys(zoom: zoom))
    }

    var body: some View {
        ForEach(ZoomCommand.allCases, id: \.self) { command in
            Button(command.title) { zoom.perform(command) }
                .keyboardShortcut(KeyEquivalent(command.keyEquivalent))
        }
    }
}

/// Performs a zoom command for its `alternateKeyEquivalent` with ⌘. A menu item can have only one key, and
/// SwiftUI leaves hidden menu items out altogether, so these keys are caught before the menu sees them.
final class ZoomAlternateKeys {
    private var monitor: Any?

    init(zoom: any ViewZoomControlling) {
        let commands = ZoomCommand.allCases.compactMap { command in
            command.alternateKeyEquivalent.map { (key: String($0), command: command) }
        }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak zoom] event in
            guard let zoom, event.modifierFlags.intersection([.command, .option, .control]) == .command,
                  let match = commands.first(where: { $0.key == event.charactersIgnoringModifiers }) else { return event }
            zoom.perform(match.command)
            return nil
        }
    }

    isolated deinit {
        if let monitor { NSEvent.removeMonitor(monitor) }
    }
}

extension ViewZoomControlling {
    func perform(_ command: ZoomCommand) {
        switch command {
        case .zoomIn: zoomIn()
        case .zoomOut: zoomOut()
        case .actualSize: actualSize()
        }
    }
}

public enum ViewOptionsUnit: ViewOptionsEntryPoint {
    public static func makeZoom(defaults: UserDefaults) -> any ViewZoomControlling {
        ViewZoom(defaults: defaults)
    }

    public static func makePinchToZoom(zoom: any ViewZoomControlling) -> any PinchToZooming {
        PinchToZoom(zoom: zoom)
    }

    public static func makeAppearance(defaults: UserDefaults, apply: @escaping (AppAppearance) -> Void) -> any AppAppearanceControlling {
        AppAppearanceSetting(defaults: defaults, apply: apply)
    }

    public static func makeZoomButtons(zoom: any ViewZoomControlling) -> AnyView {
        AnyView(ZoomButtons(zoom: zoom))
    }

    public static func makeDarkModeMenu(appearance: any AppAppearanceControlling) -> AnyView {
        AnyView(DarkModeMenu(appearance: appearance))
    }

    public static func makeZoomMenuItems(zoom: any ViewZoomControlling) -> AnyView {
        AnyView(ZoomMenuItems(zoom: zoom))
    }

    public static func makeDarkModeMenuItems(appearance: any AppAppearanceControlling) -> AnyView {
        AnyView(DarkModePicker(appearance: appearance))
    }
}
