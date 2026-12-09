// clear-implements: source-pane#1.1
// clear-implements: source-pane#2.1
// clear-implements: source-pane#3.1
// clear-implements: source-pane#3.2
import AppKit
import SwiftUI
import SourcePaneContract

/// The source pane: the plain-text editor showing a document's source.
public enum SourcePaneUnit: SourcePaneEntryPoint {
    public static func makeSourceEditorView(text: Binding<String>, settings: SourcePaneSettings,
                                            dependencies: SourcePaneDependencies) -> AnyView {
        AnyView(SourceEditorView(text: text, settings: settings, dependencies: dependencies))
    }

    public static func makeSourceEditor(text: String, settings: SourcePaneSettings, dependencies: SourcePaneDependencies,
                                        onTextChange: @escaping @MainActor (String) -> Void) -> any SourceEditorControlling {
        SourceEditor(text: text, settings: settings, dependencies: dependencies, onTextChange: onTextChange)
    }

    public static func minimalReplacement(from old: String, to new: String) -> SourceTextReplacement? {
        minimalReplacement(from: old as NSString, to: new as NSString)
    }

    /// The longest common prefix, then the longest common suffix that doesn't overlap it, in UTF-16 units.
    static func minimalReplacement(from current: NSString, to updated: NSString) -> SourceTextReplacement? {
        guard !current.isEqual(to: updated as String) else { return nil }
        var prefix = 0
        let maxPrefix = min(current.length, updated.length)
        while prefix < maxPrefix, current.character(at: prefix) == updated.character(at: prefix) {
            prefix += 1
        }
        var suffix = 0
        let maxSuffix = min(current.length, updated.length) - prefix
        while suffix < maxSuffix,
              current.character(at: current.length - 1 - suffix) == updated.character(at: updated.length - 1 - suffix) {
            suffix += 1
        }
        return SourceTextReplacement(range: NSRange(location: prefix, length: current.length - prefix - suffix),
                                     replacementRange: NSRange(location: prefix, length: updated.length - prefix - suffix))
    }

    /// Offset 0 and the offset just after each line feed.
    public static func lineStarts(in text: String) -> [Int] {
        var starts = [0]
        for (index, unit) in text.utf16.enumerated() where unit == 0x0A {
            starts.append(index + 1)
        }
        return starts
    }

    public static func line(atCharacter index: Int, lineStarts starts: [Int]) -> Int {
        var low = 0
        var high = starts.count - 1
        while low < high {
            let mid = (low + high + 1) / 2
            if starts[mid] <= index { low = mid } else { high = mid - 1 }
        }
        return max(low, 0)
    }
}

/// The source editor as a SwiftUI view, bound to the document's text.
struct SourceEditorView: NSViewRepresentable {
    @Binding var text: String
    var settings: SourcePaneSettings
    /// Held here, as the window's view, while the editor holds them weakly.
    var dependencies: SourcePaneDependencies

    func makeCoordinator() -> SourceEditor {
        let text = $text
        return SourceEditor(text: self.text, settings: settings, dependencies: dependencies,
                            onTextChange: { text.wrappedValue = $0 })
    }

    func makeNSView(context: Context) -> NSScrollView {
        context.coordinator.scrollView
    }

    func updateNSView(_ scrollView: NSScrollView, context: Context) {
        let text = $text
        context.coordinator.onTextChange = { text.wrappedValue = $0 }
        context.coordinator.update(text: self.text, settings: settings)
    }

    static func dismantleNSView(_ scrollView: NSScrollView, coordinator: SourceEditor) {
        coordinator.tearDown()
    }
}
