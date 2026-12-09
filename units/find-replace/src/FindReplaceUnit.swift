// clear-implements: find-replace#1.7
// clear-implements: find-replace#1.8
// clear-implements: find-replace#3.1
// clear-implements: find-replace#3.2
// clear-implements: find-replace#9.10
import SwiftUI
import FindReplaceContract

/// The find & replace unit's entry point.
public enum FindReplaceUnit: FindReplaceEntryPoint {
    public static func makeTextMatcher() -> any TextMatching {
        FindTextMatcher()
    }

    public static func makeFindController(beep: @escaping () -> Void) -> any FindControlling {
        FindController(beep: beep)
    }

    public static func makeFindBar(controller: any FindControlling, sourceName: String, showsTargetPicker: Bool) -> AnyView {
        findBar(controller, sourceName: sourceName, showsTargetPicker: showsTargetPicker)
    }

    /// Opens the existential, so the bar can bind to the concrete controller.
    private static func findBar(_ controller: some FindControlling, sourceName: String, showsTargetPicker: Bool) -> AnyView {
        AnyView(FindBar(find: controller, sourceName: sourceName, showsTargetPicker: showsTargetPicker))
    }

    public static func makeFindToolbarButton(controller: any FindControlling) -> AnyView {
        findToolbarButton(controller)
    }

    private static func findToolbarButton(_ controller: some FindControlling) -> AnyView {
        AnyView(FindToolbarButton(find: controller))
    }

    /// Edit ▸ Find, replacing the standard text-finding items. Every item stays enabled: each does nothing (or
    /// beeps) when it doesn't apply, as menus don't observe find-bar state.
    public static let findMenu: [FindMenuEntry] = [
        .item(command: .find, title: "Find…", shortcut: FindShortcut(key: "f", modifiers: .command)),
        .item(command: .findAndReplace, title: "Find and Replace…", shortcut: FindShortcut(key: "f", modifiers: [.command, .option])),
        .item(command: .findNext, title: "Find Next", shortcut: FindShortcut(key: "g", modifiers: .command)),
        .item(command: .findPrevious, title: "Find Previous", shortcut: FindShortcut(key: "g", modifiers: [.command, .shift])),
        .item(command: .useSelectionForFind, title: "Use Selection for Find", shortcut: FindShortcut(key: "e", modifiers: .command)),
        .divider,
        .item(command: .replace, title: "Replace", shortcut: nil),
        .item(command: .replaceAll, title: "Replace All", shortcut: nil),
        .divider,
        .item(command: .hideFindBar, title: "Hide Find Bar", shortcut: nil),
    ]
}
