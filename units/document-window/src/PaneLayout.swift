// clear-implements: document-window#1.4
// clear-implements: document-window#1.6
// clear-implements: document-window#2.1
// clear-implements: document-window#2.2
// clear-implements: document-window#2.5
import AppKit
import DocumentWindowContract
import Observation

/// Which panes a document tab shows. Each tab (window) has its own, so hiding the source pane
/// in one tab leaves the others as they are.
@Observable
final class PaneLayout: PaneLayoutModel {
    private(set) var isSourcePaneVisible = true
    /// What the source pane holds, such as "Markdown" or "HTML", for its name in buttons and menus.
    private(set) var sourceName = DocumentWindowText.sourcePaneMenuDefaultName
    /// Only Markdown and HTML files have a rendered pane to fall back on; other text files always show their source.
    @ObservationIgnored private(set) var canHideSourcePane = true

    /// The source pane's share of the split's width: a third when a document opens (the rendered pane
    /// gets two thirds), then whatever it was when the pane was hidden, restored when it's shown.
    @ObservationIgnored private(set) var sourceFraction = DocumentWindowLayout.initialSourceFraction
    @ObservationIgnored private var hasAppliedInitialSplit = false
    /// The split given to `makePaneLayout`, else the vertical split view in the attached window.
    @ObservationIgnored private let injectedSplit: (any PaneSplitAccess)?
    @ObservationIgnored private let windowSplit = WindowSplitAccess()

    init(split: (any PaneSplitAccess)?) {
        injectedSplit = split
    }

    private var split: any PaneSplitAccess { injectedSplit ?? windowSplit }

    func attach(to window: NSWindow) {
        windowSplit.window = window
    }

    func configure(formatName: String, kind: WindowContentKind) {
        if sourceName != formatName { sourceName = formatName }
        canHideSourcePane = kind.hasRenderedPane
        // With no rendered pane to fall back on, the source pane is all there is.
        if !kind.hasRenderedPane, !isSourcePaneVisible { isSourcePaneVisible = true }
    }

    func toggleSourcePane() {
        guard canHideSourcePane else { return }
        if isSourcePaneVisible, let fraction = split.sourcePaneFraction() {
            sourceFraction = fraction
        }
        isSourcePaneVisible.toggle()
    }

    /// The split view comes back with the source pane at its minimum width; put the divider back.
    @discardableResult
    func restoreSourcePaneWidth() -> Bool {
        split.setSourcePaneFraction(sourceFraction)
    }

    /// Splits a newly opened two-pane document a third / two thirds, once its window is laid out: now if it
    /// already is, else as soon as it is. Only once, so a divider the user has moved stays where it is.
    func applyInitialSplit() {
        guard canHideSourcePane, !hasAppliedInitialSplit else { return }
        if applyInitialSplitNow() { return }
        Task {
            for _ in 0..<40 {
                try? await Task.sleep(for: .milliseconds(50))
                if hasAppliedInitialSplit || applyInitialSplitNow() { return }
            }
        }
    }

    private func applyInitialSplitNow() -> Bool {
        hasAppliedInitialSplit = restoreSourcePaneWidth()
        return hasAppliedInitialSplit
    }
}

/// The side-by-side split view in a document window.
final class WindowSplitAccess: PaneSplitAccess {
    weak var window: NSWindow?

    func sourcePaneFraction() -> Double? {
        guard let split = splitView, let pane = split.arrangedSubviews.first, split.bounds.width > 0 else { return nil }
        return pane.frame.width / split.bounds.width
    }

    func setSourcePaneFraction(_ fraction: Double) -> Bool {
        guard let split = splitView, split.arrangedSubviews.count == 2, split.bounds.width > 0 else { return false }
        split.setPosition((split.bounds.width - split.dividerThickness) * fraction, ofDividerAt: 0)
        return true
    }

    private var splitView: NSSplitView? {
        func find(in view: NSView?) -> NSSplitView? {
            guard let view else { return nil }
            if let split = view as? NSSplitView, split.isVertical { return split }
            return view.subviews.lazy.compactMap { find(in: $0) }.first
        }
        return find(in: window?.contentView)
    }
}
