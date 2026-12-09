// clear-implements: file-path-display#2.1
// clear-implements: file-path-display#2.2
// clear-implements: file-path-display#2.3
// clear-implements: file-path-display#2.4
// clear-implements: file-path-display#2.5
// clear-implements: file-path-display#2.6
import AppKit
import FilePathDisplayContract
import SwiftUI

/// Shows as much of the document's folder path as fits in the window title and its tab,
/// truncating whole folder names from the front: `…/parent/folder/file.md`.
struct PathTitle: NSViewRepresentable {
    let fileURL: URL?
    /// When off, the title and tab show just the file name.
    var showsPath = true

    func makeNSView(context: Context) -> TitleView {
        let view = TitleView()
        view.fileURL = fileURL
        view.showsPath = showsPath
        return view
    }

    func updateNSView(_ view: TitleView, context: Context) {
        guard view.fileURL != fileURL || view.showsPath != showsPath else { return }
        view.fileURL = fileURL
        view.showsPath = showsPath
        view.updateTitles()
    }

    static func dismantleNSView(_ view: TitleView, coordinator: ()) {
        view.stopObserving()
    }

    final class TitleView: NSView {
        var fileURL: URL?
        var showsPath = true
        private var observers: [NSObjectProtocol] = []
        private var titleObservation: NSKeyValueObservation?
        private var desiredTitle: String?
        /// What the titles were last fitted to, so the frequent update notification is cheap.
        private var fittedFor: FitInputs?

        /// The measured space for each label, taken after the title bar has laid out.
        private struct FitInputs: Equatable {
            var titleWidth: CGFloat
            var tabWidth: CGFloat
            var url: URL?
            var showsPath: Bool
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            stopObserving()
            guard let window else { return }
            // Posted after the window processes events, including resizing and tabs being added or
            // removed; the titles are only refitted when the width, tab count or file changed.
            observers.append(NotificationCenter.default.addObserver(forName: NSWindow.didUpdateNotification, object: window, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated { self?.updateTitlesIfNeeded() }
            })
            // Resizing (including in code, which posts no update) is refitted once the title bar has laid out.
            for name in [NSWindow.didResizeNotification, NSWindow.didEndLiveResizeNotification] {
                observers.append(NotificationCenter.default.addObserver(forName: name, object: window, queue: nil) { [weak self] _ in
                    Task { @MainActor in self?.updateTitlesIfNeeded() }
                })
            }
            // The document system resets the title (e.g. after saving); put ours back.
            titleObservation = window.observe(\.title) { [weak self] _, _ in
                Task { @MainActor in self?.reapplyTitleIfReset() }
            }
            Task { self.updateTitles() }
        }

        func stopObserving() {
            observers.forEach(NotificationCenter.default.removeObserver)
            observers = []
            titleObservation = nil
        }

        private func reapplyTitleIfReset() {
            guard let window, let desiredTitle, window.title != desiredTitle else { return }
            window.title = desiredTitle
        }

        private func fitInputs(for window: NSWindow) -> FitInputs {
            let tabBarWidth = tabBar(in: window)?.bounds.width ?? window.frame.width
            return FitInputs(
                titleWidth: availableTitleWidth(in: window),
                tabWidth: PathFitting.tabTitleWidth(tabBarWidth: tabBarWidth, tabCount: window.tabbedWindows?.count ?? 1),
                url: fileURL,
                showsPath: showsPath
            )
        }

        private func updateTitlesIfNeeded() {
            guard let window, fitInputs(for: window) != fittedFor else { return }
            updateTitles()
        }

        func updateTitles() {
            // An untitled document keeps the document system's title ("Untitled", "Untitled 2", …).
            guard let window, let fileURL else { return }
            let inputs = fitInputs(for: window)
            fittedFor = inputs
            guard showsPath else {
                let name = fileURL.lastPathComponent
                desiredTitle = name
                if window.title != name { window.title = name }
                if window.tab.title != name { window.tab.title = name }
                return
            }
            let home = PathFitting.realHomeDirectory
            let titleFont = titleField(in: window)?.font ?? .titleBarFont(ofSize: 0)
            let title = PathFitting.fitting(fileURL, width: inputs.titleWidth, homeDirectory: home, measure: Self.measure(in: titleFont))
            desiredTitle = title
            if window.title != title { window.title = title }

            let tabFont = NSFont.systemFont(ofSize: NSFont.systemFontSize)
            let tabTitle = PathFitting.fitting(fileURL, width: inputs.tabWidth, homeDirectory: home, measure: Self.measure(in: tabFont))
            if window.tab.title != tabTitle { window.tab.title = tabTitle }
        }

        private static func measure(in font: NSFont) -> (String) -> Double {
            { text in (text as NSString).size(withAttributes: [.font: font]).width }
        }

        /// Width of the toolbar's title area, less the document icon and autosave button beside the title.
        private func availableTitleWidth(in window: NSWindow) -> CGFloat {
            guard let titleView = descendant(of: window.contentView?.superview, named: "NSToolbarTitleView") else {
                return window.frame.width * 0.4
            }
            return max(titleView.bounds.width - 70, 80)
        }

        private func titleField(in window: NSWindow) -> NSTextField? {
            descendant(of: window.contentView?.superview, named: "_NSToolbarTitleField") as? NSTextField
        }

        private func tabBar(in window: NSWindow) -> NSView? {
            descendant(of: window.contentView?.superview, named: "NSTabBarTrackView")
        }

        private func descendant(of view: NSView?, named className: String) -> NSView? {
            guard let view else { return nil }
            if String(describing: type(of: view)) == className { return view }
            for subview in view.subviews {
                if let match = descendant(of: subview, named: className) { return match }
            }
            return nil
        }
    }
}
