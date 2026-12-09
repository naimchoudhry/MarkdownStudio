// clear-implements: window-placement#1.1
// clear-implements: window-placement#3.1
// clear-implements: window-placement#4.1
// clear-implements: window-placement#6.1
// clear-implements: window-placement#6.2
import AppKit
import SwiftUI
import UniformTypeIdentifiers
import WindowPlacementContract

/// File menu: where newly opened documents go.
struct OpenMenuItems: View {
    let placement: any WindowPlacementControlling

    var body: some View {
        Button(WindowPlacementText.openInNewTabMenuItem) { Task { await placement.openDocuments(in: .tab) } }
            .keyboardShortcut(KeyEquivalent(WindowPlacementText.openInNewTabKey), modifiers: [.command, .option])
        Button(WindowPlacementText.openInNewWindowMenuItem) { Task { await placement.openDocuments(in: .window) } }
        Picker(WindowPlacementText.openDocumentsInMenu, selection: Binding(get: { placement.placement }, set: { placement.placement = $0 })) {
            ForEach(OpenPlacement.allCases) { option in
                Text(option.title).tag(option)
            }
        }
    }
}

public enum WindowPlacementUnit: WindowPlacementEntryPoint {
    public static var launchSettleDelay: Duration { .milliseconds(1500) }

    public static func makeWindowPlacement(defaults: UserDefaults, readableTypes: [UTType], environment: any WindowPlacementEnvironment) -> any WindowPlacementControlling {
        WindowPlacement(defaults: defaults, readableTypes: readableTypes, environment: environment)
    }

    /// A fixed tabbing identifier for document windows. SwiftUI's default is built from the document's
    /// file types, so it (and with it the remembered View ▸ Show Tab Bar setting) changes whenever the
    /// supported types do.
    public static func configureTabbing(of window: NSWindow) {
        window.tabbingIdentifier = DocumentTabbing.identifier
    }

    /// Carries the View ▸ Show Tab Bar setting over from SwiftUI's old, type-based tabbing identifiers (once).
    /// AppKit stores "shown" as true and "hidden" by removing the key, so only a shown tab bar is copied.
    public static func migrateTabBarSetting(defaults: UserDefaults) {
        guard !defaults.bool(forKey: DocumentTabbing.migratedKey) else { return }
        defaults.set(true, forKey: DocumentTabbing.migratedKey)
        let prefix = DocumentTabbing.showTabBarKeyPrefix
        let wasShown = defaults.dictionaryRepresentation().contains { key, value in
            key.hasPrefix(prefix + DocumentTabbing.oldSwiftUIIdentifierPrefix) && (value as? Bool) == true
        }
        if wasShown { defaults.set(true, forKey: prefix + DocumentTabbing.identifier) }
    }

    public static func makeFileMenuItems(placement: any WindowPlacementControlling) -> AnyView {
        AnyView(OpenMenuItems(placement: placement))
    }
}
