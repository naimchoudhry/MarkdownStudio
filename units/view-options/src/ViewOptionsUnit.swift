// clear-implements: view-options#1.1, view-options#2.5, view-options#2.6, view-options#3.4, view-options#4.3, view-options#4.4, view-options#4.5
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
struct ZoomMenuItems: View {
    let zoom: any ViewZoomControlling

    var body: some View {
        ForEach(ZoomCommand.allCases, id: \.self) { command in
            Button(command.title) { perform(command) }
                .keyboardShortcut(KeyEquivalent(command.keyEquivalent))
        }
    }

    private func perform(_ command: ZoomCommand) {
        switch command {
        case .zoomIn: zoom.zoomIn()
        case .zoomOut: zoom.zoomOut()
        case .actualSize: zoom.actualSize()
        }
    }
}

public enum ViewOptionsUnit: ViewOptionsEntryPoint {
    public static func makeZoom(defaults: UserDefaults) -> any ViewZoomControlling {
        ViewZoom(defaults: defaults)
    }

    public static func makePinchToZoom(zoom: any ViewZoomControlling) -> any PinchToZooming {
        // The settled zoom is stored through the app's `ViewZoom`, made by `makeZoom`.
        PinchToZoom(zoom: zoom) { settled in
            (zoom as? ViewZoom)?.set(settled)
        }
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
