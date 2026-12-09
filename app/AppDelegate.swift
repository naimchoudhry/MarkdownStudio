// clear-implements: view-options#3.1
// clear-implements: view-options#4.3
// clear-implements: window-placement#3.1
// clear-implements: window-placement#6.2
import AppKit
import ViewOptionsContract
import WindowPlacement
import WindowPlacementContract

/// Owns the app-wide objects, and applies the saved appearance before any window (including the open panel)
/// appears.
final class AppDelegate: NSObject, NSApplicationDelegate {
    let services = AppServices()

    func applicationWillFinishLaunching(_ notification: Notification) {
        services.appearance.applyStoredAppearance()
        WindowPlacementUnit.migrateTabBarSetting(defaults: services.defaults)
        services.pinch.start()
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Give restored windows time to appear before new ones are placed by the user's choice.
        let placement = services.placement
        Task {
            try? await Task.sleep(for: WindowPlacementUnit.launchSettleDelay)
            placement.launchDidSettle()
        }
    }
}
