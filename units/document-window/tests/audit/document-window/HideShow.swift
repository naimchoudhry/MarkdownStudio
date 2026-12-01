import AppKit
import Testing
import DocumentWindowContract
import DocumentWindow

// Requirement 2: Hiding and showing the source pane

private func markdownLayout(split: (any PaneSplitAccess)? = nil, kind: WindowContentKind = .markdown, name: String = "Markdown") -> any PaneLayoutModel {
    let layout = DocumentWindowUnit.makePaneLayout(split: split)
    layout.configure(formatName: name, kind: kind)
    return layout
}

// clear-clause: document-window#2.1
@Test("document-window#2.1: toggling hides then shows the source pane of a two-pane document")
func toggleTwoPane() {
    for (kind, name) in [(WindowContentKind.markdown, "Markdown"), (.html, "HTML")] {
        let layout = markdownLayout(kind: kind, name: name)
        #expect(layout.isSourcePaneVisible, "clause 2.1: \(kind) expected visible initially")
        #expect(layout.canHideSourcePane, "clause 2.1: \(kind) expected canHideSourcePane")
        layout.toggleSourcePane()
        #expect(!layout.isSourcePaneVisible, "clause 2.1: \(kind) expected hidden after one toggle")
        layout.toggleSourcePane()
        #expect(layout.isSourcePaneVisible, "clause 2.1: \(kind) expected visible after two toggles")
    }
}

// clear-clause: document-window#2.1
@Test("document-window#2.1: toggling does nothing for a one-pane document")
func toggleOnePane() {
    for (kind, name) in [(WindowContentKind.json, "JSON"), (.text, "Swift")] {
        let layout = markdownLayout(kind: kind, name: name)
        layout.toggleSourcePane()
        #expect(layout.isSourcePaneVisible, "clause 2.1: \(kind) expected the source pane to stay visible")
        layout.toggleSourcePane()
        #expect(layout.isSourcePaneVisible, "clause 2.1: \(kind) expected the source pane to stay visible")
    }
}

// clear-clause: document-window#2.1
@Test("document-window#2.1: after any number of toggles visibility is the parity of toggles (property)")
func toggleParity() {
    var rng = SeededGenerator()
    let seed = rng.seed
    for _ in 0..<120 {
        let kind = WindowContentKind.allCases.randomElement(using: &rng)!
        let layout = markdownLayout(kind: kind)
        let toggles = Int.random(in: 0...9, using: &rng)
        for _ in 0..<toggles { layout.toggleSourcePane() }
        let expected = kind.hasRenderedPane ? toggles % 2 == 0 : true
        #expect(layout.isSourcePaneVisible == expected, "clause 2.1: \(kind) after \(toggles) toggles expected visible \(expected), got \(layout.isSourcePaneVisible) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: document-window#2.1
@Test("document-window#2.1: hiding shows only the rendered pane, filling the window", .disabled("BACKLOG: needs a UI scenario test"))
func hiddenFillsWindow() {
    // Scenario: Markdown document, hide the source pane -> only the rendered pane, filling the window;
    // show it again -> both panes.
}

// clear-clause: document-window#2.2
@Test("document-window#2.2: every new window starts with the source pane shown")
func startsShown() {
    for kind in WindowContentKind.allCases {
        let layout = markdownLayout(kind: kind)
        #expect(layout.isSourcePaneVisible, "clause 2.2: \(kind) expected shown in a new window")
    }
}

// clear-clause: document-window#2.2
@Test("document-window#2.2: hiding in one tab doesn't hide it in another, nor in a window opened later")
func perTab() {
    let tab1 = markdownLayout()
    let tab2 = markdownLayout()
    tab1.toggleSourcePane()
    #expect(!tab1.isSourcePaneVisible, "clause 2.2: expected tab 1 hidden")
    #expect(tab2.isSourcePaneVisible, "clause 2.2: expected tab 2 still shown")
    tab1.toggleSourcePane()
    tab1.toggleSourcePane()
    let reopened = markdownLayout()
    #expect(reopened.isSourcePaneVisible, "clause 2.2: expected a window opened later to start shown, not to remember the hidden state")
}

// clear-clause: document-window#2.3
@Test("document-window#2.3: the Hide/Show button's titles, help text and symbols")
func buttonText() {
    #expect(DocumentWindowText.hideSourcePaneTitle("Markdown") == "Hide Markdown Pane", "clause 2.3: got \(DocumentWindowText.hideSourcePaneTitle("Markdown"))")
    #expect(DocumentWindowText.showSourcePaneTitle("Markdown") == "Show Markdown Pane", "clause 2.3: got \(DocumentWindowText.showSourcePaneTitle("Markdown"))")
    #expect(DocumentWindowText.hideSourcePaneTitle("HTML") == "Hide HTML Pane", "clause 2.3: got \(DocumentWindowText.hideSourcePaneTitle("HTML"))")
    #expect(DocumentWindowText.hideSourcePaneHelp("Markdown") == "Hide the Markdown pane (⌃⌘M)", "clause 2.3: got \(DocumentWindowText.hideSourcePaneHelp("Markdown"))")
    #expect(DocumentWindowText.showSourcePaneHelp("Markdown") == "Show the Markdown pane (⌃⌘M)", "clause 2.3: got \(DocumentWindowText.showSourcePaneHelp("Markdown"))")
    #expect(DocumentWindowText.hideSourcePaneSymbol == "rectangle.lefthalf.inset.filled.arrow.left", "clause 2.3: got \(DocumentWindowText.hideSourcePaneSymbol)")
    #expect(DocumentWindowText.showSourcePaneSymbol == "rectangle.righthalf.inset.filled.arrow.right", "clause 2.3: got \(DocumentWindowText.showSourcePaneSymbol)")
}

// clear-clause: document-window#2.3
@Test("document-window#2.3: the button is named for the document's format and absent for one-pane documents")
func buttonNamedForFormat() {
    let layout = markdownLayout(kind: .html, name: "HTML")
    #expect(layout.sourceName == "HTML", "clause 2.3: expected HTML, got \(layout.sourceName)")
    #expect(DocumentWindowText.hideSourcePaneTitle(layout.sourceName) == "Hide HTML Pane", "clause 2.3: expected Hide HTML Pane")
    let fresh = DocumentWindowUnit.makePaneLayout(split: nil)
    #expect(fresh.sourceName == "Markdown", "clause 2.3: expected Markdown until configured, got \(fresh.sourceName)")
    #expect(!markdownLayout(kind: .text, name: "Swift").canHideSourcePane, "clause 2.3: expected no button (canHideSourcePane false) for a one-pane document")
}

// clear-clause: document-window#2.3
@Test("document-window#2.3: the button sits at the start of the header while shown, and of the formatting toolbar while hidden, in the secondary / accent colour", .disabled("BACKLOG: needs a UI scenario test"))
func buttonPlacement() {
    // Scenario: Markdown, pane shown -> help "Hide the Markdown pane (⌃⌘M)" at the start of the source header,
    // secondary colour; hidden -> "Show the Markdown pane (⌃⌘M)" at the start of the formatting toolbar, accent colour.
}

// clear-clause: document-window#2.4
@Test("document-window#2.4: the View menu item's title and key")
func menuItemText() {
    #expect(DocumentWindowText.sourcePaneMenuItem("HTML") == "Show or Hide HTML Pane", "clause 2.4: got \(DocumentWindowText.sourcePaneMenuItem("HTML"))")
    #expect(DocumentWindowText.sourcePaneMenuItem("Swift") == "Show or Hide Swift Pane", "clause 2.4: got \(DocumentWindowText.sourcePaneMenuItem("Swift"))")
    #expect(DocumentWindowText.sourcePaneMenuDefaultName == "Markdown", "clause 2.4: got \(DocumentWindowText.sourcePaneMenuDefaultName)")
    #expect(DocumentWindowText.sourcePaneMenuItem(DocumentWindowText.sourcePaneMenuDefaultName) == "Show or Hide Markdown Pane", "clause 2.4: guide-only title")
    #expect(DocumentWindowText.sourcePaneMenuKey == "m", "clause 2.4: got \(DocumentWindowText.sourcePaneMenuKey)")
}

// clear-clause: document-window#2.4
@Test("document-window#2.4: the menu item acts on the front document's layout only, and does nothing for a one-pane document", .disabled("BACKLOG: needs a UI scenario test"))
func menuItemActsOnFront() {
    // Scenario: two tabs A and B, B in front; ⌃⌘M hides B's source pane, A unchanged. With only the guide open
    // the item reads "Show or Hide Markdown Pane" and does nothing. With a Swift file in front it reads
    // "Show or Hide Swift Pane" and does nothing.
}

// clear-clause: document-window#2.5
@Test("document-window#2.5: the width share at hiding is remembered and restored")
func shareRemembered() {
    let split = FakeSplit()
    let layout = markdownLayout(split: split)
    layout.applyInitialSplit()
    split.userDrag(toFraction: 0.5)
    layout.toggleSourcePane()
    #expect(abs(layout.sourceFraction - 0.5) < 1e-9, "clause 2.5: expected the remembered share 0.5, got \(layout.sourceFraction)")
    split.laidOut = false
    layout.toggleSourcePane()
    split.laidOut = true
    let restored = layout.restoreSourcePaneWidth()
    #expect(restored, "clause 2.5: expected restore to succeed on a laid out split")
    #expect(abs(split.setCalls.last! - 0.5) < 1e-9, "clause 2.5: expected the divider set back to 0.5, got \(split.setCalls)")
}

// clear-clause: document-window#2.5
@Test("document-window#2.5: any measured share comes back, never the minimum width (property)")
func shareRememberedProperty() {
    var rng = SeededGenerator()
    let seed = rng.seed
    for _ in 0..<120 {
        let fraction = Double.random(in: 0.1...0.9, using: &rng)
        let split = FakeSplit()
        let layout = markdownLayout(split: split)
        layout.applyInitialSplit()
        split.userDrag(toFraction: fraction)
        layout.toggleSourcePane()
        #expect(abs(layout.sourceFraction - fraction) < 1e-9, "clause 2.5: expected \(fraction), got \(layout.sourceFraction) (CLEAR_SEED=\(seed))")
        split.laidOut = false
        layout.toggleSourcePane()
        split.laidOut = true
        _ = layout.restoreSourcePaneWidth()
        #expect(abs(split.setCalls.last! - fraction) < 1e-9, "clause 2.5: expected restored share \(fraction), got \(String(describing: split.setCalls.last)) (CLEAR_SEED=\(seed))")
        let minimum = DocumentWindowLayout.sourcePaneMinWidth / split.totalWidth
        #expect(split.setCalls.last! > minimum * 0.999 || fraction <= minimum, "clause 2.5: came back at the minimum width (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: document-window#2.5
@Test("document-window#2.5: a share never measured is a third")
func shareDefaultsToThird() {
    let layout = markdownLayout(split: FakeSplit())
    #expect(abs(layout.sourceFraction - 1.0 / 3) < 1e-12, "clause 2.5: expected 1/3, got \(layout.sourceFraction)")
}

// clear-clause: document-window#2.5
@Test("document-window#2.5: hiding with a split that isn't laid out keeps the previous share")
func hidingUnlaidKeepsShare() {
    let split = FakeSplit()
    let layout = markdownLayout(split: split)
    layout.applyInitialSplit()
    split.userDrag(toFraction: 0.45)
    layout.toggleSourcePane()
    layout.toggleSourcePane()
    let measured = layout.sourceFraction
    split.laidOut = false
    layout.toggleSourcePane()
    #expect(layout.sourceFraction == measured, "clause 2.5: expected sourceFraction unchanged at \(measured), got \(layout.sourceFraction)")
    let neverMeasured = markdownLayout(split: { let s = FakeSplit(); s.laidOut = false; return s }())
    neverMeasured.toggleSourcePane()
    #expect(abs(neverMeasured.sourceFraction - 1.0 / 3) < 1e-12, "clause 2.5: expected a third when never measured, got \(neverMeasured.sourceFraction)")
}

// clear-clause: document-window#2.5
@Test("document-window#2.5: restoring on a split that isn't laid out reports false and sets nothing")
func restoreNotLaidOut() {
    let split = FakeSplit()
    split.laidOut = false
    let layout = markdownLayout(split: split)
    let restored = layout.restoreSourcePaneWidth()
    #expect(!restored, "clause 2.5: expected false when the split isn't laid out, got \(restored)")
    #expect(split.sourceWidth == 300, "clause 2.5: expected the divider untouched, got \(split.sourceWidth)")
}

// clear-clause: document-window#2.6
@Test("document-window#2.6: showing the source pane scrolls it to the rendered pane's place; hiding moves Find and focus to the rendered pane", .disabled("BACKLOG: needs a UI scenario test"))
func showAlignsAndHideRetargets() {
    // Scenario: rendered pane at the third heading, show the source pane -> source pane at the third heading
    // (not the top). Hide the source pane -> Find searches the rendered pane; keyboard focus moves to it.
}
