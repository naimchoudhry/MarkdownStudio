// clear-contract: file-path-display
import Foundation
import SwiftUI

/// Stored state: release 1.7 keeps both settings in user defaults as Bools under these keys. Missing means
/// on (true).
nonisolated public enum FilePathDisplaySettings {
    /// View ▸ Show File Path in Title, and the toolbar's Show File Path button.
    public static let showPathKey = "ShowFilePathInTitle"
    /// View ▸ Show Status Bar.
    public static let showStatusBarKey = "ShowStatusBar"
    public static let showPathDefault = true
    public static let showStatusBarDefault = true
}

/// User-visible text and symbols of the path display.
nonisolated public enum FilePathDisplayText {
    /// The status bar's text for a document that has no file.
    public static let notSavedYet = "Not saved yet"
    /// Put in front of a path shortened from the front: "…/folder/file.md".
    public static let ellipsisPrefix = "…/"
    public static let statusBarSymbol = "folder"

    public static let showPathButtonTitle = "Show File Path"
    public static let showPathButtonSymbol = "arrow.turn.down.right"
    public static let showPathButtonHelpWhenShown = "Hide the file's folder path in the title and tabs"
    public static let showPathButtonHelpWhenHidden = "Show the file's folder path in the title and tabs"

    public static let showPathMenuItem = "Show File Path in Title"
    public static let showStatusBarMenuItem = "Show Status Bar"
    /// ⌘/ toggles the status bar.
    public static let showStatusBarKey: Character = "/"
}

/// How much room a tab's title has.
nonisolated public enum FilePathTabLayout {
    /// Taken from each tab's share of the tab bar for its close button and padding, in points.
    public static let tabTitleInset = 64.0
}

/// The show-path and status-bar settings.
public protocol FilePathDisplayControlling: AnyObject, Observable {
    var showsPath: Bool { get set }
    var showsStatusBar: Bool { get set }
}

/// Implemented by `public enum FilePathDisplayUnit` in `src/`.
public protocol FilePathDisplayEntryPoint {
    /// `url`'s whole path, with the home folder `homeDirectory` (the user's real home, not the sandbox
    /// container) shown as "~".
    static func displayPath(of url: URL, homeDirectory: String) -> String
    /// The status bar's text: the display path, or `FilePathDisplayText.notSavedYet` for nil.
    static func statusBarText(for url: URL?, homeDirectory: String) -> String
    /// The longest form of the display path that fits in `width` as measured by `measure`: the whole path,
    /// else "…/" and as many trailing folders as fit with the file name, else the file name alone.
    static func fittingTitle(for url: URL, width: Double, homeDirectory: String, measure: (String) -> Double) -> String
    /// The width a tab's title has: an equal share of the tab bar, less `FilePathTabLayout.tabTitleInset`.
    static func tabTitleWidth(tabBarWidth: Double, tabCount: Int) -> Double

    static func makeSettings(defaults: UserDefaults) -> any FilePathDisplayControlling

    /// Keeps the window's title and its tab's title fitted to `fileURL`, re-fitting as the window, the tab
    /// bar or the file changes. Placed in the background of the window's content.
    static func makeTitleUpdater(fileURL: URL?, showsPath: Bool) -> AnyView
    /// The status bar along the bottom of the window, with `accessory` (such as the Revert menu) at its right end.
    static func makeStatusBar(fileURL: URL?, accessory: AnyView) -> AnyView
    /// The toolbar's Show File Path toggle.
    static func makeShowPathButton(settings: any FilePathDisplayControlling) -> AnyView
    /// View menu: Show File Path in Title and Show Status Bar.
    static func makeMenuItems(settings: any FilePathDisplayControlling) -> AnyView
}
