// find-replace view clauses: the contract hands out the find bar and toolbar button only as `AnyView`
// (FindReplaceUnit.makeFindBar / makeFindToolbarButton), with no model or accessibility identifiers to test, so these
// are known but not checked. The model behind each (matchCount, currentIndex, matchDescription, showsReplace, ...)
// is covered in the find bar tests.
import Testing

@Suite("find-replace view clauses")
struct DFindBarViewBacklog {

    // clear-clause: find-replace#1.6
    @Test("find-replace#1.6: view, see comments", .disabled("BACKLOG: needs a UI scenario test"))
    func view1_6() {
        // Scenario: the Find / Replace segmented control shows or hides the replace row without closing the bar or changing the search; help tag "Show or hide the replace field (⌥⌘F)".
    }

    // clear-clause: find-replace#1.7
    @Test("find-replace#1.7: view, see comments", .disabled("BACKLOG: needs a UI scenario test"))
    func view1_7() {
        // Scenario: the toolbar's Find button: title "Find", magnifying-glass symbol, help "Show or hide Find (⌘F)", present for text and code files; clicking it twice shows then hides the bar.
    }

    // clear-clause: find-replace#2.1
    @Test("find-replace#2.1: view, see comments", .disabled("BACKLOG: needs a UI scenario test"))
    func view2_1() {
        // Scenario: the options menu: help tag "Search options", toggles Match Case / Regular Expression / Wrap Around, a divider, one of Contains / Starts With / Whole Word / Ends With chosen; default Wrap Around checked and Contains chosen.
    }

    // clear-clause: find-replace#2.2
    @Test("find-replace#2.2: view, see comments", .disabled("BACKLOG: needs a UI scenario test"))
    func view2_2() {
        // Scenario: the options menu's symbol is magnifyingglass.circle.fill while Regular Expression is on, magnifyingglass otherwise.
    }

    // clear-clause: find-replace#2.3
    @Test("find-replace#2.3: view, see comments", .disabled("BACKLOG: needs a UI scenario test"))
    func view2_3() {
        // Scenario: the match description in red for an error and secondary colour otherwise (the text itself is covered by model tests).
    }

    // clear-clause: find-replace#2.4
    @Test("find-replace#2.4: view, see comments", .disabled("BACKLOG: needs a UI scenario test"))
    func view2_4() {
        // Scenario: the Clear button (xmark.circle.fill, label "Clear") shows only for a non-empty query and empties only the query.
    }

    // clear-clause: find-replace#2.5
    @Test("find-replace#2.5: view, see comments", .disabled("BACKLOG: needs a UI scenario test"))
    func view2_5() {
        // Scenario: Previous / Next buttons with help tags "Find Previous (⇧⌘G)" and "Find Next (⌘G)", disabled while the match count is 0.
    }

    // clear-clause: find-replace#2.6
    @Test("find-replace#2.6: view, see comments", .disabled("BACKLOG: needs a UI scenario test"))
    func view2_6() {
        // Scenario: the Search In segmented control (source name and "Rendered", help "Search the <source name> source or the rendered text"), shown only for two-pane documents with the source pane showing.
    }

    // clear-clause: find-replace#2.7
    @Test("find-replace#2.7: view, see comments", .disabled("BACKLOG: needs a UI scenario test"))
    func view2_7() {
        // Scenario: Return in the search field finds the next match, Shift-Return the previous, and inserts no line break.
    }

    // clear-clause: find-replace#2.8
    @Test("find-replace#2.8: view, see comments", .disabled("BACKLOG: needs a UI scenario test"))
    func view2_8() {
        // Scenario: the replace row: Replace field, Replace and Replace All buttons, the status message, Return in the Replace field acts as Replace; no status while the row is hidden.
    }

    // clear-clause: find-replace#2.9
    @Test("find-replace#2.9: view, see comments", .disabled("BACKLOG: needs a UI scenario test"))
    func view2_9() {
        // Scenario: the Replace button is disabled while there is no current match and Replace All while there are no matches.
    }

    // clear-clause: find-replace#2.10
    @Test("find-replace#2.10: view, see comments", .disabled("BACKLOG: needs a UI scenario test"))
    func view2_10() {
        // Scenario: the Replace field's help tag "Use $1, $2… to insert captured groups, and $0 for the whole match" only while Regular Expression is on.
    }

    // clear-clause: find-replace#8.3
    @Test("find-replace#8.3: view, see comments", .disabled("BACKLOG: needs a UI scenario test"))
    func view8_3() {
        // Scenario: a document with no rendered pane (a text or code file) keeps the find bar's target at the source pane.
    }

    // clear-clause: find-replace#4.7
    @Test("find-replace#4.7: view, see comments", .disabled("BACKLOG: needs a UI scenario test"))
    func view4_7() {
        // Scenario: "Search took too long" shows in red at the end of the search field (the text and the empty count are covered by model tests).
    }
}
