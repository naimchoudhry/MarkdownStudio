// clear-implements: document-files#5.4
// clear-implements: document-window#2.4
// clear-implements: document-window#5.1
// clear-implements: document-window#5.6
// clear-implements: file-path-display#3.3
// clear-implements: file-path-display#4.3
// clear-implements: find-replace#3.1
// clear-implements: find-replace#3.2
// clear-implements: find-replace#3.3
// clear-implements: help#1.1
// clear-implements: help#1.2
// clear-implements: help#1.3
// clear-implements: linked-scrolling#1.4
// clear-implements: linked-scrolling#1.5
// clear-implements: outline-folding#2.2
// clear-implements: rendered-editing#4.1
// clear-implements: rendered-editing#4.2
// clear-implements: view-options#2.5
// clear-implements: view-options#4.5
// clear-implements: window-placement#1.1
// clear-implements: window-placement#4.1
import AppKit
import DocumentFilesContract
import DocumentWindow
import DocumentWindowContract
import FilePathDisplay
import FindReplace
import FindReplaceContract
import Help
import HelpContract
import LinkedScrolling
import LinkedScrollingContract
import RenderedPaneContract
import SwiftUI
import ViewOptions
import WindowPlacement
import WindowPlacementContract

/// The Format menu. Its items act on the rendered view and are enabled while it has focus,
/// so shortcuts like ⌘B don't fire while typing in the source.
struct FormatCommands: Commands {
    @ObservedObject var front: FrontDocumentObserver

    var body: some Commands {
        CommandMenu("Format") {
            RenderedMenuEntries(entries: RenderedPaneMenus.format) { action in
                front.current()?.editor.perform(action)
            }
            .disabled(!front.isFrontRenderedPaneFocused)
        }
    }
}

/// Edit ▸ Find, replacing the standard text-finding items with the window's find bar.
struct FindCommands: Commands {
    @ObservedObject var front: FrontDocumentObserver

    var body: some Commands {
        CommandGroup(replacing: .textEditing) {
            // Always enabled: each command does nothing (or beeps) when it doesn't apply. Enabling them
            // from find-bar state would go stale, as menus don't observe it.
            Menu("Find") {
                ForEach(FindReplaceUnit.findMenu.indices, id: \.self) { index in
                    switch FindReplaceUnit.findMenu[index] {
                    case let .item(command, title, shortcut):
                        // Resolved when the command runs, so it always acts on the window in front.
                        Button(title) { front.current()?.find.perform(command) }
                            .keyboardShortcut(shortcut.map(KeyboardShortcut.init))
                    case .divider:
                        Divider()
                    }
                }
            }
        }
    }
}

/// View menu items for zoom, the source pane, the file path, appearance, linked scrolling and outline.
struct ViewCommands: Commands {
    @ObservedObject var front: FrontDocumentObserver
    let services: AppServices

    var body: some Commands {
        let current = front.current()
        // "Markdown" or "HTML" (or a text file's format), for the front document's source pane.
        let sourceName = current?.layout.sourceName ?? DocumentWindowText.sourcePaneMenuDefaultName
        CommandGroup(before: .toolbar) {
            ViewOptionsUnit.makeZoomMenuItems(zoom: services.zoom)
            Divider()
            DocumentWindowUnit.makeSourcePaneMenuItem(frontLayout: current?.layout)
            FilePathDisplayUnit.makeMenuItems(settings: services.filePath)
            ViewOptionsUnit.makeDarkModeMenuItems(appearance: services.appearance)
            Divider()
            ForEach(LinkedScrollingUnit.viewMenuItems(sourceName: sourceName), id: \.self) { item in
                Button(item.title) { front.current()?.scroll.perform(item.command) }
                    .keyboardShortcut(item.shortcutKey.map { KeyboardShortcut(KeyEquivalent($0), modifiers: [.command, .option]) })
            }
            Divider()
            Menu("Outline") {
                RenderedMenuEntries(entries: RenderedPaneMenus.outline) { action in
                    front.current()?.editor.perform(action)
                }
            }
            Divider()
        }
    }
}

/// File menu: revert the document in the front tab.
struct RevertCommands: Commands {
    @ObservedObject var front: FrontDocumentObserver

    var body: some Commands {
        CommandGroup(after: .saveItem) {
            Button(DocumentRevertText.fileMenuItem) { revertToLastOpened() }
                .keyboardShortcut(KeyEquivalent(DocumentRevertText.fileMenuKey), modifiers: [.command, .option])
        }
    }

    private func revertToLastOpened() {
        guard let revert = front.current()?.revert else {
            NSSound.beep()
            return
        }
        Task {
            if await revert.revertToLastOpened() == .unavailable { NSSound.beep() }
        }
    }
}

/// File menu: where newly opened documents go.
struct OpenCommands: Commands {
    let placement: any WindowPlacementControlling

    var body: some Commands {
        CommandGroup(after: .newItem) {
            WindowPlacementUnit.makeFileMenuItems(placement: placement)
        }
    }
}

/// Replaces the default Help menu with links into the in-app guide.
struct HelpCommands: Commands {
    let navigation: any GuideNavigating
    @Environment(\.openWindow) private var openWindow

    var body: some Commands {
        CommandGroup(replacing: .help) {
            HelpUnit.makeHelpMenuItems(navigation: navigation, openWindow: { [openWindow] id in openWindow(id: id) })
        }
    }
}

/// The items of a rendered-pane menu (Format, or View ▸ Outline), with their submenus.
private struct RenderedMenuEntries: View {
    let entries: [MenuEntry]
    let perform: (MenuAction) -> Void

    var body: some View {
        ForEach(entries.indices, id: \.self) { index in
            switch entries[index] {
            case let .item(title, shortcut, action):
                Button(title) { perform(action) }
                    .keyboardShortcut(shortcut.map(KeyboardShortcut.init))
            case .divider:
                Divider()
            case let .submenu(title, items):
                Menu(title) {
                    RenderedMenuEntries(entries: items, perform: perform)
                }
            }
        }
    }
}

extension EditorControlling {
    /// Runs a menu item's action on this window's rendered pane.
    func perform(_ action: MenuAction) {
        switch action {
        case .command(let command): perform(command)
        case .toggleBulletList: toggleBulletList()
        case .toggleNumberedList: toggleNumberedList()
        case .editLink: isEditingLink = true
        }
    }
}

extension KeyboardShortcut {
    init(_ shortcut: MenuShortcut) {
        var modifiers: EventModifiers = []
        if shortcut.modifiers.contains(.command) { modifiers.insert(.command) }
        if shortcut.modifiers.contains(.shift) { modifiers.insert(.shift) }
        if shortcut.modifiers.contains(.option) { modifiers.insert(.option) }
        if shortcut.modifiers.contains(.control) { modifiers.insert(.control) }
        self.init(KeyEquivalent(shortcut.key), modifiers: modifiers)
    }

    init(_ shortcut: FindShortcut) {
        var modifiers: EventModifiers = []
        if shortcut.modifiers.contains(.command) { modifiers.insert(.command) }
        if shortcut.modifiers.contains(.shift) { modifiers.insert(.shift) }
        if shortcut.modifiers.contains(.option) { modifiers.insert(.option) }
        if shortcut.modifiers.contains(.control) { modifiers.insert(.control) }
        self.init(KeyEquivalent(shortcut.key), modifiers: modifiers)
    }
}
