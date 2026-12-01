// find-replace#1.1-1.5, 1.8, 3.1, 3.3: showing and hiding the find bar, the Edit > Find menu (find controller, fake panes).
import Foundation
import Testing
import FindReplace
import FindReplaceContract

@Suite("find-replace find bar visibility")
struct DFindBarVisibilityTests {
    // clear-clause: find-replace#1.1
    @Test("find-replace#1.1: showing the hidden bar focuses the field and searches the query it holds")
    func showSearchesHeldQuery() async {
        let rig = DFindRig()
        await rig.search("cat")
        rig.controller.close()
        await rig.controller.settle()
        #expect(!rig.controller.isVisible, "clause 1.1 premise: bar closed")
        let focusBefore = rig.controller.focusRequest
        rig.controller.toggle()
        await rig.controller.settle()
        #expect(rig.controller.isVisible, "clause 1.1: expected the bar to show")
        #expect(rig.controller.query == "cat", "clause 1.1: expected query \"cat\", got \(rig.controller.query.debugDescription)")
        #expect(rig.controller.matchDescription == "1 of 3", "clause 1.1: expected \"1 of 3\", got \(rig.controller.matchDescription.debugDescription)")
        #expect(rig.source.highlightedCount == 3, "clause 1.1: expected 3 highlights, got \(rig.source.highlightedCount)")
        #expect(rig.controller.focusRequest > focusBefore, "clause 1.1: expected the search field to be focused (focusRequest \(focusBefore) -> \(rig.controller.focusRequest))")
    }

    // clear-clause: find-replace#1.1
    @Test("find-replace#1.1: closing and showing keeps query, replacement, options and the replace row")
    func showKeepsState() async {
        let rig = DFindRig()
        rig.controller.show(replace: true)
        rig.controller.query = "cat"
        rig.controller.replacement = "dog"
        rig.controller.matchCase = true
        rig.controller.usesRegularExpression = true
        rig.controller.wrapsAround = false
        rig.controller.mode = .wholeWord
        await rig.controller.settle()
        rig.controller.close()
        rig.controller.toggle()
        await rig.controller.settle()
        let c = rig.controller
        #expect(c.query == "cat" && c.replacement == "dog", "clause 1.1: expected query/replacement kept, got \(c.query.debugDescription)/\(c.replacement.debugDescription)")
        #expect(c.matchCase && c.usesRegularExpression && !c.wrapsAround && c.mode == .wholeWord,
                "clause 1.1: expected options kept, got case \(c.matchCase) regex \(c.usesRegularExpression) wrap \(c.wrapsAround) mode \(c.mode)")
        #expect(c.showsReplace, "clause 1.1: expected the replace row to show as it was left")
        #expect(c.isVisible, "clause 1.1: expected the bar to show")
    }

    // clear-clause: find-replace#1.2
    @Test("find-replace#1.2: Find while the bar shows closes it, with or without the replace row")
    func toggleCloses() async {
        for replace in [false, true] {
            let rig = DFindRig()
            rig.controller.show(replace: replace)
            await rig.controller.settle()
            rig.controller.toggle()
            await rig.controller.settle()
            #expect(!rig.controller.isVisible, "clause 1.2: replace row \(replace): expected the bar hidden after ⌘F")
        }
    }

    // clear-clause: find-replace#1.3
    @Test("find-replace#1.3: Find and Replace shows the bar with the replace row, then closes it")
    func toggleReplaceCycle() async {
        let rig = DFindRig()
        rig.controller.toggleReplace()
        await rig.controller.settle()
        #expect(rig.controller.isVisible && rig.controller.showsReplace, "clause 1.3: expected bar and replace row showing")
        rig.controller.toggleReplace()
        await rig.controller.settle()
        #expect(!rig.controller.isVisible, "clause 1.3: expected the bar hidden after the second ⌥⌘F")
    }

    // clear-clause: find-replace#1.3
    @Test("find-replace#1.3: Find and Replace on a bar without the replace row adds it and focuses the field")
    func toggleReplaceAddsRow() async {
        let rig = DFindRig()
        rig.controller.show(replace: false)
        await rig.controller.settle()
        let before = rig.controller.focusRequest
        rig.controller.toggleReplace()
        await rig.controller.settle()
        #expect(rig.controller.isVisible, "clause 1.3: a bar showing without its replace row must not close")
        #expect(rig.controller.showsReplace, "clause 1.3: expected the replace row to appear")
        #expect(rig.controller.focusRequest > before, "clause 1.3: expected the search field to take focus (\(before) -> \(rig.controller.focusRequest))")
    }

    // clear-clause: find-replace#1.3
    @Test("find-replace#1.3: Find and Replace on a hidden bar searches as in 1.1")
    func toggleReplaceSearches() async {
        let rig = DFindRig()
        await rig.search("cat")
        rig.controller.close()
        await rig.controller.settle()
        rig.controller.toggleReplace()
        await rig.controller.settle()
        #expect(rig.controller.matchDescription == "1 of 3", "clause 1.3: expected \"1 of 3\", got \(rig.controller.matchDescription.debugDescription)")
    }

    // clear-clause: find-replace#1.4
    @Test("find-replace#1.4: closing hides the bar, focuses the target pane, removes highlights from both panes and clears the status")
    func closeEffects() async {
        let rig = DFindRig(sourceText: "cat cat cat")
        await rig.search("cat", replace: true)
        rig.controller.replacement = "cats"
        rig.controller.replaceAll()
        await rig.controller.settle()
        #expect(rig.controller.statusMessage != nil, "clause 1.4 premise: a status message after Replace All")
        _ = await rig.rendered.find(dSearch("cat"))   // the rendered pane also has highlights, say
        rig.rendered.scripted = FindResult(count: 2, current: 0)
        _ = await rig.rendered.find(dSearch("cat"))
        let edits = rig.source.textEdits, selects = rig.source.selectCalls.count, text = rig.source.text
        rig.controller.close()
        await rig.controller.settle()
        #expect(!rig.controller.isVisible, "clause 1.4: expected the bar hidden")
        #expect(rig.source.focusCalls >= 1, "clause 1.4: expected the target (source) pane to get focus, focusPane calls \(rig.source.focusCalls)")
        #expect(rig.source.highlightedCount == 0 && rig.rendered.highlightedCount == 0,
                "clause 1.4: expected no highlights, got source \(rig.source.highlightedCount) rendered \(rig.rendered.highlightedCount)")
        #expect(rig.controller.statusMessage == nil, "clause 1.4: expected the status message cleared, got \(String(describing: rig.controller.statusMessage))")
        #expect(rig.source.text == text && rig.source.textEdits == edits && rig.source.selectCalls.count == selects,
                "clause 1.4: closing must not change the text or selection")
        #expect(rig.controller.query == "cat" && rig.controller.replacement == "cats" && rig.controller.showsReplace,
                "clause 1.4: expected query, replacement and replace row remembered")
    }

    // clear-clause: find-replace#1.4
    @Test("find-replace#1.4: with the rendered pane as target, closing focuses the rendered pane")
    func closeFocusesRenderedTarget() async {
        let rig = DFindRig(renderedText: "cat")
        rig.controller.target = .rendered
        await rig.search("cat")
        rig.controller.close()
        await rig.controller.settle()
        #expect(rig.rendered.focusCalls >= 1, "clause 1.4: expected the rendered pane to get focus, got \(rig.rendered.focusCalls)")
        #expect(rig.source.focusCalls == 0, "clause 1.4: the source pane must not get focus, got \(rig.source.focusCalls)")
        #expect(rig.rendered.highlightedCount == 0, "clause 1.4: expected no rendered highlights")
    }

    // clear-clause: find-replace#1.5
    @Test("find-replace#1.5: showing a bar that already shows focuses the field again without searching again")
    func showWhileShowing() async {
        let rig = DFindRig()
        await rig.search("cat")
        let calls = rig.source.findCalls.count, focus = rig.controller.focusRequest
        rig.controller.show(replace: true)
        await rig.controller.settle()
        #expect(rig.controller.focusRequest > focus, "clause 1.5: expected a new focus request (\(focus) -> \(rig.controller.focusRequest))")
        #expect(rig.controller.showsReplace && rig.controller.isVisible, "clause 1.5: expected the replace row to show, bar still showing")
        #expect(rig.source.findCalls.count == calls, "clause 1.5: expected no new search, find calls \(calls) -> \(rig.source.findCalls.count)")
    }

    // clear-clause: find-replace#1.8
    @Test("find-replace#1.8: initial state")
    func initialState() {
        let c = DFindRig().controller
        #expect(!c.isVisible && !c.showsReplace, "clause 1.8: expected hidden bar and replace row")
        #expect(c.query == "" && c.replacement == "", "clause 1.8: expected empty query and replacement")
        #expect(!c.matchCase && !c.usesRegularExpression && c.wrapsAround && c.mode == .contains,
                "clause 1.8: expected Match Case off, Regular Expression off, Wrap Around on, Contains; got \(c.matchCase) \(c.usesRegularExpression) \(c.wrapsAround) \(c.mode)")
        #expect(c.target == .source, "clause 1.8: expected the source pane as target, got \(c.target)")
        #expect(c.matchCount == 0 && c.currentIndex == nil && c.errorMessage == nil && c.statusMessage == nil && c.matchDescription == "",
                "clause 1.8: expected an idle search, got \(c.matchCount) \(String(describing: c.currentIndex)) \(c.matchDescription.debugDescription)")
    }

    // clear-clause: find-replace#1.8
    @Test("find-replace#1.8: windows keep separate state, and nothing is stored between launches")
    func separateWindows() async {
        let a = DFindRig(), b = DFindRig()
        await a.search("cat", replace: true)
        a.controller.matchCase = true
        a.controller.replacement = "x"
        b.controller.toggle()
        await b.controller.settle()
        #expect(b.controller.query == "" && b.controller.replacement == "" && !b.controller.matchCase && !b.controller.showsReplace,
                "clause 1.8: expected the second window's bar to start empty, got query \(b.controller.query.debugDescription)")
        let c = DFindRig()   // "a new launch"
        #expect(c.controller.query == "" && !c.controller.isVisible, "clause 1.8: a new controller must start from the defaults")
    }

    // clear-clause: find-replace#3.1
    @Test("find-replace#3.1: the Find submenu lists the commands in order with their shortcuts")
    func findMenu() {
        let cmd: FindShortcutModifiers = .command
        let expected: [FindMenuEntry] = [
            .item(command: .find, title: "Find…", shortcut: FindShortcut(key: "f", modifiers: cmd)),
            .item(command: .findAndReplace, title: "Find and Replace…", shortcut: FindShortcut(key: "f", modifiers: [.command, .option])),
            .item(command: .findNext, title: "Find Next", shortcut: FindShortcut(key: "g", modifiers: cmd)),
            .item(command: .findPrevious, title: "Find Previous", shortcut: FindShortcut(key: "g", modifiers: [.command, .shift])),
            .item(command: .useSelectionForFind, title: "Use Selection for Find", shortcut: FindShortcut(key: "e", modifiers: cmd)),
            .divider,
            .item(command: .replace, title: "Replace", shortcut: nil),
            .item(command: .replaceAll, title: "Replace All", shortcut: nil),
            .divider,
            .item(command: .hideFindBar, title: "Hide Find Bar", shortcut: nil),
        ]
        let actual = FindReplaceUnit.findMenu
        #expect(actual == expected, "clause 3.1: expected \(expected), got \(actual)")
        #expect(actual[1] == .item(command: .findAndReplace, title: "Find and Replace…", shortcut: FindShortcut(key: "f", modifiers: [.command, .option])),
                "clause 3.1: findMenu[1] example")
        #expect(actual[5] == .divider, "clause 3.1: findMenu[5] is a divider")
    }

    // clear-clause: find-replace#3.3
    @Test("find-replace#3.3: perform(.find) and perform(.hideFindBar) map to show/hide")
    func performFindAndHide() async {
        let rig = DFindRig()
        rig.controller.perform(.find)
        await rig.controller.settle()
        #expect(rig.controller.isVisible && !rig.controller.showsReplace, "clause 3.3: .find while hidden expected the bar to show without the replace row")
        rig.controller.perform(.find)
        #expect(!rig.controller.isVisible, "clause 3.3: .find while showing expected the bar to hide (1.2)")
        rig.controller.perform(.find)
        rig.controller.perform(.hideFindBar)
        await rig.controller.settle()
        #expect(!rig.controller.isVisible, "clause 3.3: .hideFindBar expected the bar hidden")
        rig.controller.perform(.hideFindBar)
        #expect(!rig.controller.isVisible, "clause 3.3: .hideFindBar on a hidden bar leaves it hidden")
    }

    // clear-clause: find-replace#3.3
    @Test("find-replace#3.3: perform(.findAndReplace) acts as ⌥⌘F (1.3)")
    func performFindAndReplace() async {
        let rig = DFindRig()
        rig.controller.perform(.findAndReplace)
        #expect(rig.controller.isVisible && rig.controller.showsReplace, "clause 3.3: expected bar with replace row")
        rig.controller.perform(.findAndReplace)
        #expect(!rig.controller.isVisible, "clause 3.3: expected the second ⌥⌘F to hide the bar")
    }

    // clear-clause: find-replace#3.3
    @Test("find-replace#3.3: each navigation, selection and replace command does its own action")
    func performMapping() async {
        let rig = DFindRig(sourceText: "cat dog cat dog cat")
        await rig.search("cat", replace: true)
        rig.controller.replacement = "bird"
        rig.controller.perform(.findNext)
        await rig.controller.settle()
        #expect(rig.controller.currentIndex == 1, "clause 3.3: .findNext expected index 1, got \(String(describing: rig.controller.currentIndex))")
        rig.controller.perform(.findPrevious)
        await rig.controller.settle()
        #expect(rig.controller.currentIndex == 0, "clause 3.3: .findPrevious expected index 0, got \(String(describing: rig.controller.currentIndex))")
        rig.controller.perform(.replace)
        await rig.controller.settle()
        #expect(rig.source.text == "bird dog cat dog cat" && rig.source.replaceAllCalls.isEmpty,
                "clause 3.3: .replace expected one replacement, got \(rig.source.text.debugDescription)")
        rig.controller.perform(.replaceAll)
        await rig.controller.settle()
        #expect(rig.source.text == "bird dog bird dog bird", "clause 3.3: .replaceAll expected all replaced, got \(rig.source.text.debugDescription)")
        rig.source.selectedValue = "dog"
        rig.controller.perform(.useSelectionForFind)
        await rig.controller.settle()
        #expect(rig.controller.query == "dog", "clause 3.3: .useSelectionForFind expected the query \"dog\", got \(rig.controller.query.debugDescription)")
    }

    // clear-clause: find-replace#3.2
    @Test("find-replace#3.2: Find menu items act on the front window only", .disabled("BACKLOG: needs a UI scenario test"))
    func menuActsOnFrontWindow() {
        // Scenario: two tabs, the second in front, ⌘F -> only the second tab's find bar shows; with no document window in
        // front every Find item does nothing; no item is ever greyed out by find-bar state.
    }
}
