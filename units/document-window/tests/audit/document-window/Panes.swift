import AppKit
import Testing
import DocumentWindowContract
import DocumentWindow

// Requirement 1: Panes

private let nameFor: [WindowContentKind: String] = [.markdown: "Markdown", .html: "HTML", .json: "JSON", .text: "Swift"]

// clear-clause: document-window#1.1, document-window#1.2
@Test("document-window#1.1: Markdown and HTML have a rendered pane; JSON and text don't")
func renderedPaneByKind() {
    #expect(WindowContentKind.markdown.hasRenderedPane, "clause 1.1: markdown expected a rendered pane")
    #expect(WindowContentKind.html.hasRenderedPane, "clause 1.1: html expected a rendered pane")
    #expect(!WindowContentKind.json.hasRenderedPane, "clause 1.2: json expected no rendered pane")
    #expect(!WindowContentKind.text.hasRenderedPane, "clause 1.2: text expected no rendered pane")
    #expect(WindowContentKind.allCases.count == 4, "clause 1.1: expected exactly four content kinds, got \(WindowContentKind.allCases)")
}

// clear-clause: document-window#1.1
@Test("document-window#1.1: Markdown or HTML shows source on the left and rendered pane on the right, with a draggable divider", .disabled("BACKLOG: needs a UI scenario test"))
func twoPaneLayout() {
    // Scenario: open notes.md -> Markdown source left under its header, formatted document right under the
    // formatting toolbar, a draggable divider. page.html -> HTML source left, the page right.
}

// clear-clause: document-window#1.2
@Test("document-window#1.2: one-pane kinds cannot hide the source pane and have no hide button state")
func onePaneKinds() {
    for kind in [WindowContentKind.json, .text] {
        let layout = DocumentWindowUnit.makePaneLayout(split: nil)
        layout.configure(formatName: nameFor[kind]!, kind: kind)
        #expect(!layout.canHideSourcePane, "clause 1.2: \(kind) expected canHideSourcePane false, got \(layout.canHideSourcePane)")
        #expect(layout.isSourcePaneVisible, "clause 1.2: \(kind) expected the source pane visible")
    }
}

// clear-clause: document-window#1.2
@Test("document-window#1.2: a text file shows only the source pane, headed by its name, filling the window", .disabled("BACKLOG: needs a UI scenario test"))
func onePaneWindow() {
    // Scenario: open main.swift -> one pane headed "Swift"; no rendered pane, no formatting toolbar, no hide button.
}

// clear-clause: document-window#1.3
@Test("document-window#1.3: window size and minimum pane widths")
func layoutConstants() {
    #expect(DocumentWindowLayout.defaultWidth == 1100, "clause 1.3: expected width 1100, got \(DocumentWindowLayout.defaultWidth)")
    #expect(DocumentWindowLayout.defaultHeight == 720, "clause 1.3: expected height 720, got \(DocumentWindowLayout.defaultHeight)")
    #expect(DocumentWindowLayout.sourcePaneMinWidth == 280, "clause 1.3: expected source min 280, got \(DocumentWindowLayout.sourcePaneMinWidth)")
    #expect(DocumentWindowLayout.renderedPaneMinWidth == 360, "clause 1.3: expected rendered min 360, got \(DocumentWindowLayout.renderedPaneMinWidth)")
}

// clear-clause: document-window#1.3
@Test("document-window#1.3: dragging the divider all the way left stops with the source pane 280 points wide", .disabled("BACKLOG: needs a UI scenario test"))
func dividerMinimum() {
    // Scenario: drag the divider fully left -> source pane 280 wide; fully right -> rendered pane 360 wide.
    // A new document window opens at 1100 x 720.
}

// clear-clause: document-window#1.4
@Test("document-window#1.4: the initial split gives the source pane a third of the width less the divider")
func initialSplitThird() {
    #expect(abs(DocumentWindowLayout.initialSourceFraction - 1.0 / 3) < 1e-12, "clause 1.4: expected 1/3, got \(DocumentWindowLayout.initialSourceFraction)")
    for kind in [WindowContentKind.markdown, .html] {
        let split = FakeSplit()
        let layout = DocumentWindowUnit.makePaneLayout(split: split)
        layout.configure(formatName: nameFor[kind]!, kind: kind)
        layout.applyInitialSplit()
        #expect(split.setCalls.count == 1, "clause 1.4: \(kind) expected one initial split, got \(split.setCalls)")
        #expect(abs(split.sourceWidth - 300) < 1e-6, "clause 1.4: \(kind) split 901 wide, 1 divider: expected source 300, got \(split.sourceWidth)")
    }
}

// clear-clause: document-window#1.4
@Test("document-window#1.4: the initial split isn't applied again after the user moves the divider")
func initialSplitOnlyOnce() {
    let split = FakeSplit()
    let layout = DocumentWindowUnit.makePaneLayout(split: split)
    layout.configure(formatName: "Markdown", kind: .markdown)
    layout.applyInitialSplit()
    split.userDrag(toFraction: 0.5)
    let before = split.sourceWidth
    layout.applyInitialSplit()
    #expect(split.setCalls.count == 1, "clause 1.4: expected the split applied once, got \(split.setCalls)")
    #expect(split.sourceWidth == before, "clause 1.4: expected the user's divider kept at \(before), got \(split.sourceWidth)")
}

// clear-clause: document-window#1.4
@Test("document-window#1.4: a split that isn't laid out yet is split once it is")
func initialSplitWaitsForLayout() {
    let split = FakeSplit()
    split.laidOut = false
    let layout = DocumentWindowUnit.makePaneLayout(split: split)
    layout.configure(formatName: "Markdown", kind: .markdown)
    layout.applyInitialSplit()
    split.laidOut = true
    layout.applyInitialSplit()
    #expect(abs(split.sourceWidth - 300) < 1e-6, "clause 1.4: expected source 300 once laid out, got \(split.sourceWidth)")
}

// clear-clause: document-window#1.4
@Test("document-window#1.4: a one-pane document is never split")
func initialSplitOnePane() {
    for kind in [WindowContentKind.json, .text] {
        let split = FakeSplit()
        let layout = DocumentWindowUnit.makePaneLayout(split: split)
        layout.configure(formatName: nameFor[kind]!, kind: kind)
        layout.applyInitialSplit()
        #expect(split.setCalls.isEmpty, "clause 1.4: \(kind) expected no split, got \(split.setCalls)")
    }
}

// clear-clause: document-window#1.5
@Test("document-window#1.5: panes, divider and find bar stay below the title bar, toolbar and tab bar", .disabled("BACKLOG: needs a UI scenario test"))
func contentBelowChrome() {
    // Scenario: open a document with the tab bar shown; the find bar and the source header sit just below the
    // toolbar, never behind it; prepareWindow(_:) keeps content out from under title bar, toolbar and tab bar.
}

// clear-clause: document-window#1.6
@Test("document-window#1.6: a format change reconfigures name, panes and counts")
func formatChange() {
    let layout = DocumentWindowUnit.makePaneLayout(split: nil)
    layout.configure(formatName: "Markdown", kind: .markdown)
    #expect(layout.sourceName == "Markdown", "clause 1.6: expected Markdown, got \(layout.sourceName)")
    #expect(layout.canHideSourcePane, "clause 1.6: markdown expected canHideSourcePane")
    layout.configure(formatName: "Plain Text", kind: .text)
    #expect(layout.sourceName == "Plain Text", "clause 1.6: expected Plain Text, got \(layout.sourceName)")
    #expect(!layout.canHideSourcePane, "clause 1.6: a text document has no rendered pane to keep")
    #expect(DocumentWindowUnit.headerCountText("a\nb\n", kind: .text) == "2 lines", "clause 1.6: expected the header to count lines")
}

// clear-clause: document-window#1.6
@Test("document-window#1.6: a hidden source pane is shown again when the format loses its rendered pane")
func formatChangeShowsSource() {
    let layout = DocumentWindowUnit.makePaneLayout(split: nil)
    layout.configure(formatName: "Markdown", kind: .markdown)
    layout.toggleSourcePane()
    #expect(!layout.isSourcePaneVisible, "clause 1.6: setup, expected hidden")
    layout.configure(formatName: "Plain Text", kind: .text)
    #expect(layout.isSourcePaneVisible, "clause 1.6: with no rendered pane the source pane must show, got hidden")
}

// clear-clause: document-window#1.6
@Test("document-window#1.6: an untitled document saved as notes.txt loses its rendered pane", .disabled("BACKLOG: needs a UI scenario test"))
func savedAsText() {
    // Scenario: untitled Markdown document, Save as notes.txt -> rendered pane goes away; header reads
    // "Plain Text" and counts lines.
}
