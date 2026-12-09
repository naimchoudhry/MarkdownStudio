// clear-implements: linked-scrolling#1.1
// clear-implements: linked-scrolling#1.4
// clear-implements: linked-scrolling#2.4
// clear-implements: linked-scrolling#2.5
import SwiftUI
import LinkedScrollingContract

/// The linked-scrolling unit's entry point.
public enum LinkedScrollingUnit: LinkedScrollingEntryPoint {
    public static func makeController(defaults: UserDefaults, now: @escaping () -> ContinuousClock.Instant,
                                      isPinching: @escaping () -> Bool) -> any LinkedScrollingControlling {
        ScrollSync(defaults: defaults, now: now, isPinching: isPinching)
    }

    public static func makeScrollLinkControl(controller: any LinkedScrollingControlling, sourceName: String) -> AnyView {
        scrollLinkControl(controller, sourceName: sourceName)
    }

    /// Opens the existential, so the control can bind to the concrete controller.
    private static func scrollLinkControl(_ controller: some LinkedScrollingControlling, sourceName: String) -> AnyView {
        AnyView(ScrollLinkButton(scrollSync: controller, sourceName: sourceName))
    }

    /// View menu items; unlike the toolbar's options menu, their titles don't end in "Now".
    public static func viewMenuItems(sourceName: String) -> [LinkedScrollingMenuItem] {
        [
            LinkedScrollingMenuItem(command: .toggleLinking, title: "Toggle Linked Scrolling", shortcutKey: "l"),
            LinkedScrollingMenuItem(command: .alignRenderedToSource, title: "Align Rendered to \(sourceName)", shortcutKey: nil),
            LinkedScrollingMenuItem(command: .alignSourceToRendered, title: "Align \(sourceName) to Rendered", shortcutKey: nil),
        ]
    }
}
