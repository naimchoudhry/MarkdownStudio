// clear-implements: file-path-display#1.1
// clear-implements: file-path-display#2.1
// clear-implements: file-path-display#2.2
// clear-implements: file-path-display#3.1
// clear-implements: file-path-display#3.2
// clear-implements: file-path-display#3.3
// clear-implements: file-path-display#4.1
// clear-implements: file-path-display#4.2
// clear-implements: file-path-display#4.3
// clear-implements: file-path-display#4.4
import FilePathDisplayContract
import Observation
import SwiftUI

/// View ▸ Show File Path in Title and View ▸ Show Status Bar, for every window, stored in user defaults.
@Observable
final class FilePathDisplaySettingsModel: FilePathDisplayControlling {
    @ObservationIgnored private let defaults: UserDefaults

    init(defaults: UserDefaults) {
        self.defaults = defaults
        showsPath = defaults.object(forKey: FilePathDisplaySettings.showPathKey) as? Bool ?? FilePathDisplaySettings.showPathDefault
        showsStatusBar = defaults.object(forKey: FilePathDisplaySettings.showStatusBarKey) as? Bool ?? FilePathDisplaySettings.showStatusBarDefault
    }

    var showsPath: Bool {
        didSet { defaults.set(showsPath, forKey: FilePathDisplaySettings.showPathKey) }
    }

    var showsStatusBar: Bool {
        didSet { defaults.set(showsStatusBar, forKey: FilePathDisplaySettings.showStatusBarKey) }
    }
}

/// A slim bar along the bottom of the window with the document's whole path, and any controls
/// (such as Revert) at its right end. View ▸ Show Status Bar turns it on or off for every window.
struct PathStatusBar: View {
    let fileURL: URL?
    let accessory: AnyView

    var body: some View {
        let text = PathFitting.statusBarText(for: fileURL, homeDirectory: PathFitting.realHomeDirectory)
        HStack(spacing: 6) {
            Image(systemName: FilePathDisplayText.statusBarSymbol)
                .foregroundStyle(.secondary)
            Text(text)
                .lineLimit(1)
                .truncationMode(.middle)
                .textSelection(.enabled)
                .help(text)
            Spacer(minLength: 0)
            accessory
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
        .padding(.horizontal, 12)
        .frame(height: 28)
        .background(.bar)
    }
}

/// The toolbar's Show File Path toggle, highlighted while the path is shown.
struct ShowPathButton: View {
    let settings: any FilePathDisplayControlling

    var body: some View {
        let showsPath = settings.showsPath
        Toggle(isOn: Binding(get: { settings.showsPath }, set: { settings.showsPath = $0 })) {
            Label(FilePathDisplayText.showPathButtonTitle, systemImage: FilePathDisplayText.showPathButtonSymbol)
        }
        .toggleStyle(.button)
        .help(showsPath ? FilePathDisplayText.showPathButtonHelpWhenShown : FilePathDisplayText.showPathButtonHelpWhenHidden)
    }
}

/// View menu: Show File Path in Title, and Show Status Bar (⌘/).
struct FilePathMenuItems: View {
    let settings: any FilePathDisplayControlling

    var body: some View {
        Toggle(FilePathDisplayText.showPathMenuItem, isOn: Binding(get: { settings.showsPath }, set: { settings.showsPath = $0 }))
        Toggle(FilePathDisplayText.showStatusBarMenuItem, isOn: Binding(get: { settings.showsStatusBar }, set: { settings.showsStatusBar = $0 }))
            .keyboardShortcut(KeyEquivalent(FilePathDisplayText.showStatusBarKey), modifiers: .command)
    }
}

public enum FilePathDisplayUnit: FilePathDisplayEntryPoint {
    public static func displayPath(of url: URL, homeDirectory: String) -> String {
        PathFitting.displayPath(url, homeDirectory: homeDirectory)
    }

    public static func statusBarText(for url: URL?, homeDirectory: String) -> String {
        PathFitting.statusBarText(for: url, homeDirectory: homeDirectory)
    }

    public static func fittingTitle(for url: URL, width: Double, homeDirectory: String, measure: (String) -> Double) -> String {
        PathFitting.fitting(url, width: width, homeDirectory: homeDirectory, measure: measure)
    }

    public static func tabTitleWidth(tabBarWidth: Double, tabCount: Int) -> Double {
        PathFitting.tabTitleWidth(tabBarWidth: tabBarWidth, tabCount: tabCount)
    }

    public static func makeSettings(defaults: UserDefaults) -> any FilePathDisplayControlling {
        FilePathDisplaySettingsModel(defaults: defaults)
    }

    public static func makeTitleUpdater(fileURL: URL?, showsPath: Bool) -> AnyView {
        AnyView(PathTitle(fileURL: fileURL, showsPath: showsPath))
    }

    public static func makeStatusBar(fileURL: URL?, accessory: AnyView) -> AnyView {
        AnyView(PathStatusBar(fileURL: fileURL, accessory: accessory))
    }

    public static func makeShowPathButton(settings: any FilePathDisplayControlling) -> AnyView {
        AnyView(ShowPathButton(settings: settings))
    }

    public static func makeMenuItems(settings: any FilePathDisplayControlling) -> AnyView {
        AnyView(FilePathMenuItems(settings: settings))
    }
}
