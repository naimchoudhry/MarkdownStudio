// clear-contract: window-placement
import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Where a newly opened document goes when a document window is already open (File ▸ Open Documents In).
/// Stored state: release 1.7 keeps the raw value in user defaults under `key`; missing or unknown means `.ask`.
nonisolated public enum OpenPlacement: String, CaseIterable, Identifiable, Sendable {
    case ask
    case tab
    case window
    case system

    public static let key = "OpenDocumentsIn"

    public var id: Self { self }

    /// The menu title.
    public var title: String {
        switch self {
        case .ask: "Ask Each Time"
        case .tab: "New Tab"
        case .window: "New Window"
        case .system: "System Setting"
        }
    }
}

/// Window tabbing. Stored state: AppKit remembers View ▸ Show Tab Bar per tabbing identifier, so the
/// identifier must not change.
nonisolated public enum DocumentTabbing {
    /// Every document window's tabbing identifier.
    public static let identifier = "MarkdownStudio.Document"
    /// Set (true) once the tab-bar setting has been carried over.
    public static let migratedKey = "TabBarSettingMigrated"
    /// AppKit's key for "show the tab bar", followed by the tabbing identifier. AppKit stores true when shown
    /// and removes the key when hidden. (The misspelling is AppKit's.)
    public static let showTabBarKeyPrefix = "NSWindowTabbingShoudShowTabBarKey-"
    /// SwiftUI's old tabbing identifiers, built from the document types, begin with this.
    public static let oldSwiftUIIdentifierPrefix = "SwiftUI-DocumentGroup"
}

/// What happens to a new document window when it's placed.
nonisolated public enum WindowArrangement: Equatable, Sendable {
    /// Left where AppKit put it: restored at launch, no other document window, or the System Setting.
    case leaveAsIs
    /// Joined to the front document window as a tab.
    case tab
    /// In a window of its own.
    case window
    /// The ask sheet decides.
    case ask
}

/// User-visible text of the sheets and menu items.
nonisolated public enum WindowPlacementText {
    /// The ask sheet. `askMessage(fileName:)` uses "this document" when the window has no file.
    public static func askMessage(fileName: String?) -> String {
        "Open “\(fileName ?? "this document")” in a new tab or a new window?"
    }
    public static let askInformative = "You can change this later in File ▸ Open Documents In."
    public static let askTabButton = "New Tab"
    public static let askWindowButton = "New Window"
    public static let askAlwaysCheckbox = "Always do this"

    /// The tab bar's + button sheet.
    public static let newTabMessage = "New Tab"
    public static let newTabInformative = "Create a new document, or open existing documents in new tabs?"
    public static let newTabNewDocumentButton = "New Document"
    public static let newTabOpenButton = "Open…"
    public static let newTabCancelButton = "Cancel"

    /// File menu, after New: Open in New Tab… (⌥⌘O), Open in New Window…, and the Open Documents In picker.
    public static let openInNewTabMenuItem = "Open in New Tab…"
    public static let openInNewTabKey: Character = "o"
    public static let openInNewWindowMenuItem = "Open in New Window…"
    public static let openDocumentsInMenu = "Open Documents In"
}

/// The answer to the ask sheet.
nonisolated public enum AskAnswer: Sendable {
    case newTab
    case newWindow
}

/// The answer to the tab bar's + button sheet.
nonisolated public enum NewTabAnswer: Sendable {
    case newDocument
    case open
    case cancel
}

/// What the placement controller needs from the rest of the app.
public protocol WindowPlacementEnvironment: AnyObject {
    /// The frontmost other visible document window, which a new document can join as a tab
    /// (from the document-window registry).
    func frontDocumentWindow(excluding window: NSWindow) -> NSWindow?
    /// Creates a new untitled document (`NSDocumentController.newDocument`).
    func makeNewDocument()
    /// Shows the open panel for these types, allowing several files, and returns the chosen files
    /// (empty when cancelled).
    func chooseFilesToOpen(types: [UTType]) async -> [URL]
    /// Opens `url` in a new window. Returns false when no new window opened for it: the document was already
    /// open, or it couldn't be opened.
    func openDocument(at url: URL) async -> Bool
}

/// Puts each new document window in a tab or its own window. One for the app. Observable, so the Open
/// Documents In picker shows the current choice.
public protocol WindowPlacementControlling: AnyObject, Observable {
    var placement: OpenPlacement { get set }
    /// Called once windows restored at launch have had time to appear (`launchSettleDelay` after launch).
    /// Until then, every new window is left as it is.
    func launchDidSettle()

    /// Decides what happens to a new document window, taking the oldest one-off choice from Open in New
    /// Tab / Open in New Window / the + button if there is one, else `placement`. Each window is decided once.
    func arrangement(forNewWindow window: NSWindow, hasOtherDocumentWindow: Bool) -> WindowArrangement
    /// The ask sheet's answer: stores it as `placement` when "Always do this" is ticked.
    func answerAsk(_ answer: AskAnswer, alwaysDoThis: Bool) -> WindowArrangement

    /// Called when a document window's content is installed: decides and, once the window is on screen,
    /// arranges it (showing the ask sheet when needed).
    func place(_ window: NSWindow)
    /// File ▸ Open in New Tab… / Open in New Window…: each chosen file opens with that one-off placement.
    func openDocuments(in placement: OpenPlacement) async
    /// A new untitled document with a one-off placement.
    func newDocument(in placement: OpenPlacement)
    /// Makes the tab bar's + button in `window` ask whether to create a new document or open existing ones.
    func handleNewTabButton(in window: NSWindow)
    /// Acts on the + button sheet's answer: both choices open in new tabs.
    func answerNewTab(_ answer: NewTabAnswer) async
}

/// Implemented by `public enum WindowPlacementUnit` in `src/`.
public protocol WindowPlacementEntryPoint {
    /// How long after launch windows are still taken to be restored ones (1.5 seconds).
    static var launchSettleDelay: Duration { get }

    static func makeWindowPlacement(defaults: UserDefaults, readableTypes: [UTType], environment: any WindowPlacementEnvironment) -> any WindowPlacementControlling
    /// Sets `window`'s tabbing identifier to `DocumentTabbing.identifier`.
    static func configureTabbing(of window: NSWindow)
    /// Carries a shown tab bar over from SwiftUI's old tabbing identifiers, once (at launch).
    static func migrateTabBarSetting(defaults: UserDefaults)
    /// File menu: Open in New Tab…, Open in New Window… and the Open Documents In picker.
    static func makeFileMenuItems(placement: any WindowPlacementControlling) -> AnyView
}
