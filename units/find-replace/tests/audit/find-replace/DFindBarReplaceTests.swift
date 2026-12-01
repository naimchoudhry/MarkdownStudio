// find-replace#6.1-6.4, 6.6, 7.1-7.3: replacing and Use Selection for Find (find controller, fake panes).
import Foundation
import Testing
import FindReplace
import FindReplaceContract

@Suite("find-replace find bar replacing")
struct DFindBarReplaceTests {
    private func rig(_ text: String, query: String, replacement: String, current: Int = 0) async -> DFindRig {
        let rig = DFindRig(sourceText: text)
        await rig.search(query, replace: true)
        rig.controller.replacement = replacement
        for _ in 0..<current { rig.controller.findNext() }
        await rig.controller.settle()
        return rig
    }

    // clear-clause: find-replace#6.1
    @Test("find-replace#6.1: Replace asks the pane to replace the current match and shows the result (a-b-a)")
    func replaceExample1() async {
        let r = await rig("a-b-a", query: "a", replacement: "x")
        #expect(r.controller.matchDescription == "1 of 2", "clause 6.1 premise: \"1 of 2\"")
        r.controller.replaceCurrent()
        await r.controller.settle()
        #expect(r.source.text == "x-b-a" && r.controller.matchDescription == "1 of 1",
                "clause 6.1: expected \"x-b-a\" and \"1 of 1\", got \(r.source.text.debugDescription) \(r.controller.matchDescription.debugDescription)")
        #expect(r.source.replaceCalls.map(\.index) == [0] && r.source.replaceCalls.map(\.replacement) == ["x"],
                "clause 6.1: expected one replaceMatch(at: 0, with: \"x\"), got \(r.source.replaceCalls)")
    }

    // clear-clause: find-replace#6.1
    @Test("find-replace#6.1: Replace on the last match keeps the last index (a-a)")
    func replaceExample2() async {
        let r = await rig("a-a", query: "a", replacement: "x", current: 1)
        #expect(r.controller.matchDescription == "2 of 2", "clause 6.1 premise: \"2 of 2\", got \(r.controller.matchDescription.debugDescription)")
        r.controller.replaceCurrent()
        await r.controller.settle()
        #expect(r.source.text == "a-x" && r.controller.matchDescription == "1 of 1",
                "clause 6.1: expected \"a-x\" and \"1 of 1\", got \(r.source.text.debugDescription) \(r.controller.matchDescription.debugDescription)")
        #expect(r.source.replaceCalls.map(\.index) == [1], "clause 6.1: expected replaceMatch at index 1, got \(r.source.replaceCalls)")
    }

    // clear-clause: find-replace#6.1
    @Test("find-replace#6.1: a replacement that still matches does not advance the index")
    func replaceExample3() async {
        let r = await rig("a-b", query: "a", replacement: "aa")
        r.controller.replaceCurrent()
        await r.controller.settle()
        #expect(r.source.text == "aa-b" && r.controller.matchDescription == "1 of 2",
                "clause 6.1: expected \"aa-b\" and \"1 of 2\", got \(r.source.text.debugDescription) \(r.controller.matchDescription.debugDescription)")
    }

    // clear-clause: find-replace#6.1
    @Test("find-replace#6.1: the Replace field's text is passed unprocessed, for a regular expression too")
    func replacementRaw() async {
        let r = await rig("cat dog", query: "(c)at", replacement: "$1 \\n $$")
        r.controller.usesRegularExpression = true
        await r.controller.settle()
        r.controller.replaceCurrent()
        await r.controller.settle()
        #expect(r.source.replaceCalls.last?.replacement == "$1 \\n $$",
                "clause 6.1: expected the raw field text, got \(String(describing: r.source.replaceCalls.last?.replacement))")
    }

    // clear-clause: find-replace#6.1, find-replace#6.6
    @Test("find-replace#6.1: Replace clears the status message and replaces nothing else")
    func replaceClearsStatus() async {
        let r = await rig("cat cat cat", query: "cat", replacement: "cats")
        r.controller.replaceAll()
        await r.controller.settle()
        #expect(r.controller.statusMessage == "Replaced 3 matches", "clause 6.3 premise: got \(String(describing: r.controller.statusMessage))")
        r.controller.replaceCurrent()
        await r.controller.settle()
        #expect(r.controller.statusMessage == nil, "clause 6.1/6.6: expected the status cleared, got \(String(describing: r.controller.statusMessage))")
        #expect(r.source.replaceCalls.count == 1 && r.source.replaceAllCalls.count == 1, "clause 6.1: exactly one Replace expected, got \(r.source.replaceCalls)")
    }

    // clear-clause: find-replace#6.2
    @Test("find-replace#6.2: Replace with no current match, an empty query or a hidden bar beeps and changes nothing")
    func replaceBeeps() async {
        let hidden = await rig("cat", query: "cat", replacement: "x")
        hidden.controller.close()
        await hidden.controller.settle()
        hidden.controller.replaceCurrent()
        await hidden.controller.settle()
        #expect(hidden.beeps.count == 1 && hidden.source.replaceCalls.isEmpty && hidden.source.text == "cat",
                "clause 6.2: hidden bar expected 1 beep and no edit, got \(hidden.beeps.count) \(hidden.source.text.debugDescription)")
        let empty = DFindRig()
        empty.controller.show(replace: true)
        empty.controller.replacement = "x"
        empty.controller.replaceCurrent()
        await empty.controller.settle()
        #expect(empty.beeps.count == 1 && empty.source.replaceCalls.isEmpty, "clause 6.2: empty query expected 1 beep, got \(empty.beeps.count)")
        let none = DFindRig()
        none.source.scripted = FindResult(count: 3, current: -1)
        await none.search("cat", replace: true)
        none.controller.replaceCurrent()
        await none.controller.settle()
        #expect(none.beeps.count == 1 && none.source.replaceCalls.isEmpty, "clause 6.2: no current match expected 1 beep, got \(none.beeps.count)")
        let nomatch = await rig("cat", query: "zzz", replacement: "x")
        nomatch.controller.replaceCurrent()
        await nomatch.controller.settle()
        #expect(nomatch.beeps.count == 1 && nomatch.source.text == "cat", "clause 6.2: no matches expected 1 beep, got \(nomatch.beeps.count)")
    }

    // clear-clause: find-replace#6.3
    @Test("find-replace#6.3: Replace All replaces every match and shows the status")
    func replaceAllExample() async {
        let r = await rig("cat cat cat", query: "cat", replacement: "dog")
        r.controller.replaceAll()
        await r.controller.settle()
        #expect(r.source.text == "dog dog dog", "clause 6.3: expected \"dog dog dog\", got \(r.source.text.debugDescription)")
        #expect(r.controller.statusMessage == "Replaced 3 matches", "clause 6.3: expected \"Replaced 3 matches\", got \(String(describing: r.controller.statusMessage))")
        #expect(r.controller.matchDescription == "No matches", "clause 6.3: expected \"No matches\", got \(r.controller.matchDescription.debugDescription)")
        #expect(r.source.replaceAllCalls == ["dog"], "clause 6.3: expected one replaceAll(with: \"dog\"), got \(r.source.replaceAllCalls)")
    }

    // clear-clause: find-replace#6.3
    @Test("find-replace#6.3: the status uses the number the pane replaced, singular for 1")
    func replaceAllStatusWording() async {
        for (replaced, expected) in [(0, "Replaced 0 matches"), (1, "Replaced 1 match"), (2, "Replaced 2 matches"), (41, "Replaced 41 matches")] {
            let r = await rig("cat cat", query: "cat", replacement: "dog")
            r.source.replaceAllResult = FindResult(count: 0, current: -1, replaced: replaced)
            r.controller.replaceAll()
            await r.controller.settle()
            #expect(r.controller.statusMessage == expected, "clause 6.3: replaced \(replaced) expected \(expected.debugDescription), got \(String(describing: r.controller.statusMessage))")
        }
        // The pane replaced fewer than it found (11.4, 11.6): the status counts what it replaced.
        let r = await rig("cat cat", query: "cat", replacement: "dog")
        r.source.replaceAllResult = FindResult(count: 2, current: 0, replaced: 0)
        r.controller.replaceAll()
        await r.controller.settle()
        #expect(r.controller.statusMessage == "Replaced 0 matches" && r.controller.matchDescription == "1 of 2",
                "clause 6.3: expected the pane's new result shown, got \(String(describing: r.controller.statusMessage)) \(r.controller.matchDescription.debugDescription)")
    }

    // clear-clause: find-replace#6.4
    @Test("find-replace#6.4: Replace All with no matches, an empty query or a hidden bar beeps with no status")
    func replaceAllBeeps() async {
        let none = await rig("cat", query: "zzz", replacement: "x")
        none.controller.replaceAll()
        await none.controller.settle()
        #expect(none.beeps.count == 1 && none.controller.statusMessage == nil && none.source.replaceAllCalls.isEmpty && none.source.text == "cat",
                "clause 6.4: no matches expected 1 beep, no status and no edit, got \(none.beeps.count) \(String(describing: none.controller.statusMessage))")
        let empty = DFindRig()
        empty.controller.show(replace: true)
        empty.controller.replaceAll()
        await empty.controller.settle()
        #expect(empty.beeps.count == 1 && empty.controller.statusMessage == nil && empty.source.replaceAllCalls.isEmpty,
                "clause 6.4: empty query expected 1 beep, got \(empty.beeps.count)")
        let hidden = await rig("cat", query: "cat", replacement: "x")
        hidden.controller.close()
        await hidden.controller.settle()
        hidden.controller.replaceAll()
        await hidden.controller.settle()
        #expect(hidden.beeps.count == 1 && hidden.source.replaceAllCalls.isEmpty && hidden.controller.statusMessage == nil,
                "clause 6.4: hidden bar expected 1 beep and no edit, got \(hidden.beeps.count)")
    }

    // clear-clause: find-replace#6.6
    @Test("find-replace#6.6: the status clears when a search starts, the match moves, or the bar closes")
    func statusClears() async {
        func withStatus() async -> DFindRig {
            let r = await rig("cat dog cat", query: "cat", replacement: "cats")
            r.controller.replaceAll()
            await r.controller.settle()
            #expect(r.controller.statusMessage != nil, "clause 6.6 premise: a status message")
            return r
        }
        let search = await withStatus()
        search.controller.query = "dog"
        await search.controller.settle()
        #expect(search.controller.statusMessage == nil, "clause 6.6: a new query expected the status cleared, got \(String(describing: search.controller.statusMessage))")
        let options = await withStatus()
        options.controller.matchCase = true
        await options.controller.settle()
        #expect(options.controller.statusMessage == nil, "clause 6.6: an option change that searches expected the status cleared, got \(String(describing: options.controller.statusMessage))")
        let closing = await withStatus()
        closing.controller.close()
        await closing.controller.settle()
        #expect(closing.controller.statusMessage == nil, "clause 6.6: closing expected the status cleared, got \(String(describing: closing.controller.statusMessage))")
    }

    // MARK: 7 Use Selection for Find

    // clear-clause: find-replace#7.1
    @Test("find-replace#7.1: the selection becomes the query and searches, focus stays in the pane")
    func useSelectionShowing() async {
        let r = DFindRig(sourceText: "cat dog cat dog")
        await r.search("cat", replace: true)
        r.source.selectedValue = "dog"
        let focus = r.controller.focusRequest
        r.controller.useSelectionForFind()
        await r.controller.settle()
        #expect(r.controller.query == "dog" && r.controller.matchCount == 2, "clause 7.1: expected query \"dog\" with 2 matches, got \(r.controller.query.debugDescription) \(r.controller.matchCount)")
        #expect(r.controller.focusRequest == focus, "clause 7.1: the search field must not be focused again (\(focus) -> \(r.controller.focusRequest))")
        #expect(r.controller.showsReplace, "clause 7.1: the replace row must stay as it was")
    }

    // clear-clause: find-replace#7.1
    @Test("find-replace#7.1: on a hidden bar the bar shows and takes focus in its field")
    func useSelectionHidden() async {
        let r = DFindRig(sourceText: "cat dog cat dog")
        r.source.selectedValue = "dog"
        let focus = r.controller.focusRequest
        r.controller.useSelectionForFind()
        await r.controller.settle()
        #expect(r.controller.isVisible && r.controller.query == "dog" && r.controller.matchCount == 2,
                "clause 7.1: expected the bar showing with query \"dog\" (2 matches), got \(r.controller.isVisible) \(r.controller.query.debugDescription) \(r.controller.matchCount)")
        #expect(r.controller.focusRequest > focus, "clause 7.1: a bar that appears takes focus in its search field")
    }

    // clear-clause: find-replace#7.1
    @Test("find-replace#7.1: the selected text comes from the target pane")
    func useSelectionRendered() async {
        let r = DFindRig(sourceText: "cat", renderedText: "cat dog")
        r.source.selectedValue = "cat"
        r.rendered.selectedValue = "dog"
        r.controller.target = .rendered
        r.controller.useSelectionForFind()
        await r.controller.settle()
        #expect(r.controller.query == "dog", "clause 7.1: expected the rendered pane's selection, got \(r.controller.query.debugDescription)")
    }

    // clear-clause: find-replace#7.2
    @Test("find-replace#7.2: with nothing selected the command beeps and changes nothing")
    func useSelectionNone() async {
        let r = DFindRig(sourceText: "cat dog")
        await r.search("cat")
        r.source.selectedValue = ""
        r.controller.useSelectionForFind()
        await r.controller.settle()
        #expect(r.beeps.count == 1 && r.controller.query == "cat" && r.controller.matchDescription == "1 of 1",
                "clause 7.2: expected 1 beep and the query kept, got \(r.beeps.count) \(r.controller.query.debugDescription)")
        let hidden = DFindRig()
        hidden.controller.useSelectionForFind()
        await hidden.controller.settle()
        #expect(hidden.beeps.count == 1 && !hidden.controller.isVisible, "clause 7.2: a hidden bar must stay hidden, got visible \(hidden.controller.isVisible)")
    }

    // clear-clause: find-replace#7.3
    @Test("find-replace#7.3: a selection equal to the held query shows a hidden bar without searching")
    func useSelectionSameQuery() async {
        let r = DFindRig(sourceText: "dog cat dog")
        await r.search("dog")
        r.controller.close()
        await r.controller.settle()
        r.source.selectedValue = "dog"
        let calls = r.source.findCalls.count
        r.controller.useSelectionForFind()
        await r.controller.settle()
        #expect(r.controller.isVisible && r.controller.query == "dog", "clause 7.3: expected the bar showing with query \"dog\"")
        #expect(r.source.highlightedCount == 0, "clause 7.3: expected no highlights, got \(r.source.highlightedCount)")
        #expect(r.source.findCalls.count == calls, "clause 7.3: expected no search, find calls \(calls) -> \(r.source.findCalls.count)")
    }
}
