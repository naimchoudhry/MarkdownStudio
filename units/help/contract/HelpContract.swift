// clear-contract: help
import Foundation
import SwiftUI

/// One page of the guide, written in Markdown.
nonisolated public struct GuideSection: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    /// The sidebar's SF Symbol.
    public let symbol: String
    public let markdown: String

    public init(id: String, title: String, symbol: String, markdown: String) {
        self.id = id
        self.title = title
        self.symbol = symbol
        self.markdown = markdown
    }
}

/// A group of sections in the guide's sidebar.
nonisolated public struct GuideChapter: Identifiable, Hashable, Sendable {
    public let id: String
    public let title: String
    public let sections: [GuideSection]

    public init(id: String, title: String, sections: [GuideSection]) {
        self.id = id
        self.title = title
        self.sections = sections
    }
}

/// Section ids the Help menu and other text link to.
nonisolated public enum GuideSectionID {
    public static let welcome = "welcome"
    public static let findReplace = "find-replace"
    public static let syntax = "syntax"
    public static let shortcuts = "shortcuts"
}

/// The help windows and their text.
nonisolated public enum HelpWindows {
    public static let guideWindowID = "guide"
    public static let guideWindowTitle = "Markdown Studio Guide"
    public static let guideDefaultWidth = 960.0
    public static let guideDefaultHeight = 700.0
    public static let searchPrompt = "Search the Guide"

    public static let versionHistoryWindowID = "version-history"
    public static let versionHistoryWindowTitle = "Version History"
    public static let versionHistoryDefaultWidth = 720.0
    public static let versionHistoryDefaultHeight = 760.0
    public static let versionHistoryMinWidth = 480.0
    public static let versionHistoryMinHeight = 400.0
}

/// The Help menu's items, in order (a divider before Version History).
nonisolated public enum HelpMenuItem: String, CaseIterable, Sendable {
    case guide
    case syntaxReference
    case keyboardShortcuts
    case versionHistory

    public var title: String {
        switch self {
        case .guide: "Markdown Studio Guide"
        case .syntaxReference: "Markdown Syntax Reference"
        case .keyboardShortcuts: "Keyboard Shortcuts"
        case .versionHistory: "Version History"
        }
    }

    /// The guide section the item opens, or nil for Version History.
    public var sectionID: String? {
        switch self {
        case .guide: GuideSectionID.welcome
        case .syntaxReference: GuideSectionID.syntax
        case .keyboardShortcuts: GuideSectionID.shortcuts
        case .versionHistory: nil
        }
    }

    /// ⌘? for the guide; the others have no shortcut.
    public var keyEquivalent: Character? { self == .guide ? "?" : nil }
}

/// Which guide section the guide window shows. One for the app, shared by the Help menu and the guide window.
public protocol GuideNavigating: AnyObject, Observable {
    var selection: String? { get set }
}

/// Implemented by `public enum HelpUnit` in `src/`.
public protocol HelpEntryPoint {
    /// The guide, in sidebar order.
    static var guideChapters: [GuideChapter] { get }
    /// The section with `id`, or nil.
    static func guideSection(id: String?) -> GuideSection?
    /// The section the guide shows for `selection`: that section, or the first section of the first chapter.
    static func displayedGuideSection(for selection: String?) -> GuideSection
    /// The sidebar's search: chapters keep only the sections whose title or text contains `query`
    /// (case-insensitively, after trimming spaces); chapters left with none are omitted.
    static func filterGuide(_ chapters: [GuideChapter], query: String) -> [GuideChapter]

    /// Starts at the welcome section.
    static func makeGuideNavigation() -> any GuideNavigating

    /// "version (build)" from a bundle's info dictionary (`CFBundleShortVersionString`, `CFBundleVersion`),
    /// with "?" for any that's missing, such as "1.7 (12)".
    static func versionText(bundleInfo: [String: Any]?) -> String
    /// The Version History page: a title, the running version, then each release, newest first.
    static func versionHistoryMarkdown(currentVersion: String) -> String

    /// The guide window's content. `render` shows Markdown read-only at the current zoom (the rendered pane's
    /// `makeReadOnlyView`, wired by the app).
    static func makeGuideView(navigation: any GuideNavigating, render: @escaping (String) -> AnyView) -> AnyView
    static func makeVersionHistoryView(markdown: String, render: @escaping (String) -> AnyView) -> AnyView
    /// The Help menu's items, replacing the standard Help menu. `openWindow` opens a window by id.
    static func makeHelpMenuItems(navigation: any GuideNavigating, openWindow: @escaping (String) -> Void) -> AnyView
}
