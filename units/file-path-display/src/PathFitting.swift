// clear-implements: file-path-display#1.1
// clear-implements: file-path-display#2.1
// clear-implements: file-path-display#2.2
// clear-implements: file-path-display#4.1
import FilePathDisplayContract
import Foundation

/// The document's folder path as shown in the window title, its tab and the status bar.
enum PathFitting {
    /// The whole path, with the home folder shown as `~`.
    static func displayPath(_ url: URL, homeDirectory home: String) -> String {
        let path = url.path
        if !home.isEmpty, path.hasPrefix(home + "/") {
            return "~" + path.dropFirst(home.count)
        }
        return path
    }

    /// The user's real home folder: the sandbox's home is the app container.
    static var realHomeDirectory: String {
        getpwuid(getuid())?.pointee.pw_dir.map { String(cString: $0) } ?? NSHomeDirectory()
    }

    /// The longest form of the path that fits: `~/a/b/file.md`, then `…/b/file.md`, then `…/file.md`.
    static func fitting(_ url: URL, width: Double, homeDirectory: String, measure: (String) -> Double) -> String {
        let path = displayPath(url, homeDirectory: homeDirectory)
        var components = path.split(separator: "/", omittingEmptySubsequences: true).map(String.init)
        if path.hasPrefix("/") { components.insert("", at: 0) } // keep the leading "/" for absolute paths
        let fileName = components.last ?? url.lastPathComponent
        func fits(_ text: String) -> Bool { measure(text) <= width }

        let full = components.joined(separator: "/")
        if fits(full) { return full }
        var best = fileName
        for count in 1..<max(components.count, 1) {
            let candidate = FilePathDisplayText.ellipsisPrefix + components.suffix(count).joined(separator: "/")
            guard fits(candidate) else { break }
            best = candidate
        }
        return best
    }

    /// Tabs share the tab bar equally, less room for each one's close button and padding.
    static func tabTitleWidth(tabBarWidth: Double, tabCount: Int) -> Double {
        tabBarWidth / Double(max(tabCount, 1)) - FilePathTabLayout.tabTitleInset
    }

    static func statusBarText(for url: URL?, homeDirectory: String) -> String {
        url.map { displayPath($0, homeDirectory: homeDirectory) } ?? FilePathDisplayText.notSavedYet
    }
}
