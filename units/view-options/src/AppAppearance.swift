// clear-implements: view-options#4.1
// clear-implements: view-options#4.2
// clear-implements: view-options#4.3
// clear-implements: view-options#4.4
// clear-implements: view-options#4.5
import Foundation
import Observation
import SwiftUI
import ViewOptionsContract

/// The app's Dark Mode setting, applied to every window. Stored in user defaults so it's remembered.
@Observable
final class AppAppearanceSetting: AppAppearanceControlling {
    @ObservationIgnored private let defaults: UserDefaults
    /// Sets the appearance of the whole app, including the web views' `prefers-color-scheme`.
    @ObservationIgnored private let apply: (AppAppearance) -> Void
    /// Bumped on every change, so observers of `appearance` (read from user defaults) update.
    private var revision = 0

    init(defaults: UserDefaults, apply: @escaping (AppAppearance) -> Void) {
        self.defaults = defaults
        self.apply = apply
    }

    var appearance: AppAppearance {
        _ = revision
        return AppAppearance(rawValue: defaults.string(forKey: AppAppearance.key) ?? "") ?? .system
    }

    func setAppearance(_ appearance: AppAppearance) {
        defaults.set(appearance.rawValue, forKey: AppAppearance.key)
        revision += 1
        apply(appearance)
    }

    /// Applies the saved appearance before any window (including the open panel) appears.
    func applyStoredAppearance() {
        apply(appearance)
    }
}

/// The Dark Mode choices, On, System Default and Off, the current one checked. Setting it applies the choice
/// at once (menus don't run `onChange`).
struct DarkModePicker: View {
    let appearance: any AppAppearanceControlling

    var body: some View {
        Picker("Dark Mode", selection: Binding(get: { appearance.appearance }, set: { appearance.setAppearance($0) })) {
            ForEach(AppAppearance.allCases) { option in
                Text(option.title).tag(option)
            }
        }
    }
}

/// A menu for choosing Dark Mode: On, System Default or Off.
struct DarkModeMenu: View {
    let appearance: any AppAppearanceControlling

    var body: some View {
        let current = appearance.appearance
        Menu {
            DarkModePicker(appearance: appearance)
                .pickerStyle(.inline)
        } label: {
            Label("Dark Mode", systemImage: current.symbol)
        }
        .help("Dark Mode: \(current.title)")
    }
}
