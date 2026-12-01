// find-replace#2.3, 2.5, 2.9, 4.x, 5.x, 8.x: searching, moving between matches and choosing the pane (find controller, fake panes).
import Foundation
import Testing
import FindReplace
import FindReplaceContract

@Suite("find-replace find bar searching")
struct DFindBarSearchTests {
    // MARK: 2.3 status text

    // clear-clause: find-replace#2.3
    @Test("find-replace#2.3: the match description for each state")
    func matchDescriptions() async {
        let rig = DFindRig()
        rig.controller.show(replace: false)
        await rig.controller.settle()
        #expect(rig.controller.matchDescription == "", "clause 2.3: empty query expected \"\", got \(rig.controller.matchDescription.debugDescription)")
        let table: [(FindResult, String)] = [
            (FindResult(count: 5, current: 1), "2 of 5"), (FindResult(count: 1, current: 0), "1 of 1"),
            (FindResult(count: 0, current: -1), "No matches"), (FindResult(count: 3, current: -1), "3 matches"),
            (FindResult(count: 1, current: -1), "1 match"),
        ]
        for (i, (result, text)) in table.enumerated() {
            rig.source.scripted = result
            rig.controller.query = "q\(i)"
            await rig.controller.settle()
            #expect(rig.controller.matchDescription == text, "clause 2.3: \(result) expected \(text.debugDescription), got \(rig.controller.matchDescription.debugDescription)")
        }
    }

    // clear-clause: find-replace#2.3
    @Test("find-replace#2.3: an error replaces the count, never \"0 of N\"")
    func errorDescription() async {
        let rig = DFindRig()
        rig.source.scripted = FindResult(count: 3, current: 0, error: "Invalid regular expression")
        await rig.search("(")
        #expect(rig.controller.matchDescription == "Invalid regular expression",
                "clause 2.3: expected the error text, got \(rig.controller.matchDescription.debugDescription)")
        #expect(rig.controller.errorMessage == "Invalid regular expression", "clause 2.3: errorMessage got \(String(describing: rig.controller.errorMessage))")
        rig.source.scripted = FindResult(count: 0, current: -1)
        rig.controller.query = "zzz"
        await rig.controller.settle()
        #expect(rig.controller.matchDescription != "0 of 0" && rig.controller.matchDescription == "No matches",
                "clause 2.3: expected \"No matches\", got \(rig.controller.matchDescription.debugDescription)")
        #expect(rig.controller.errorMessage == nil, "clause 2.3: the error must clear with the next search, got \(String(describing: rig.controller.errorMessage))")
    }

    // clear-clause: find-replace#2.5, find-replace#2.9
    @Test("find-replace#2.5: the match count the Previous/Next and Replace buttons depend on")
    func buttonsModel() async {
        let rig = DFindRig()
        await rig.search("zzz")
        #expect(rig.controller.matchCount == 0 && rig.controller.currentIndex == nil,
                "clause 2.5/2.9: \"No matches\" expected count 0 and no current match, got \(rig.controller.matchCount) \(String(describing: rig.controller.currentIndex))")
        rig.controller.query = "cat"
        await rig.controller.settle()
        #expect(rig.controller.matchCount == 3 && rig.controller.currentIndex == 0,
                "clause 2.5/2.9: \"1 of 3\" expected count 3, index 0, got \(rig.controller.matchCount) \(String(describing: rig.controller.currentIndex))")
    }

    // MARK: 4 searching

    // clear-clause: find-replace#4.1
    @Test("find-replace#4.1: search as you type")
    func searchAsYouType() async {
        let rig = DFindRig(sourceText: "cat car cot")
        rig.controller.show(replace: false)
        var seen: [String] = []
        for q in ["c", "ca", "cat"] {
            rig.controller.query = q
            await rig.controller.settle()
            seen.append(rig.controller.matchDescription)
        }
        #expect(seen == ["1 of 3", "1 of 2", "1 of 1"], "clause 4.1: expected [1 of 3, 1 of 2, 1 of 1], got \(seen)")
        #expect(rig.source.findCalls.count >= 3, "clause 4.1: expected a search per change, got \(rig.source.findCalls.count)")
    }

    // clear-clause: find-replace#4.2
    @Test("find-replace#4.2: Match Case, Regular Expression and the mode search again; Wrap Around does not")
    func optionsSearchAgain() async {
        let rig = DFindRig(sourceText: "Cat cat")
        await rig.search("cat")
        #expect(rig.controller.matchCount == 2, "clause 4.2 premise: 2 matches, got \(rig.controller.matchCount)")
        rig.controller.matchCase = true
        await rig.controller.settle()
        #expect(rig.controller.matchDescription == "1 of 1", "clause 4.2: Match Case expected \"1 of 1\", got \(rig.controller.matchDescription.debugDescription)")
        var calls = rig.source.findCalls.count
        rig.controller.usesRegularExpression = true
        await rig.controller.settle()
        #expect(rig.source.findCalls.count > calls && rig.source.search?.isRegex == true, "clause 4.2: Regular Expression expected a new search")
        calls = rig.source.findCalls.count
        rig.controller.mode = .wholeWord
        await rig.controller.settle()
        #expect(rig.source.findCalls.count > calls && rig.source.search?.mode == .wholeWord, "clause 4.2: mode expected a new search")
        calls = rig.source.findCalls.count
        rig.controller.wrapsAround = false
        await rig.controller.settle()
        #expect(rig.source.findCalls.count == calls, "clause 4.2: Wrap Around must not search again, find calls \(calls) -> \(rig.source.findCalls.count)")
    }

    // clear-clause: find-replace#4.3
    @Test("find-replace#4.3: an empty query runs no search")
    func emptyQueryNoSearch() async {
        let rig = DFindRig()
        await rig.search("cat")
        #expect(rig.source.highlightedCount == 3, "clause 4.3 premise: 3 highlights")
        rig.controller.query = ""
        await rig.controller.settle()
        #expect(rig.source.highlightedCount == 0 && rig.rendered.highlightedCount == 0, "clause 4.3: expected no highlights, got \(rig.source.highlightedCount)")
        #expect(rig.controller.matchCount == 0 && rig.controller.errorMessage == nil && rig.controller.matchDescription == "",
                "clause 4.3: expected count 0, no error and nothing shown, got \(rig.controller.matchCount) \(rig.controller.matchDescription.debugDescription)")
    }

    // clear-clause: find-replace#4.3
    @Test("find-replace#4.3: a hidden bar runs no search")
    func hiddenNoSearch() async {
        let rig = DFindRig()
        rig.controller.query = "cat"
        await rig.controller.settle()
        #expect(rig.source.highlightedCount == 0 && rig.rendered.highlightedCount == 0,
                "clause 4.3: hidden bar expected no highlights, got \(rig.source.highlightedCount)")
        #expect(rig.controller.matchCount == 0, "clause 4.3: hidden bar expected count 0, got \(rig.controller.matchCount)")
        rig.controller.matchCase = true
        await rig.controller.settle()
        #expect(rig.source.highlightedCount == 0, "clause 4.3: changing an option while hidden must not search")
    }

    // clear-clause: find-replace#4.4
    @Test("find-replace#4.4: the controller shows the pane's own choice of current match")
    func currentFromPane() async {
        let rig = DFindRig(sourceText: "cat dog cat dog cat")
        rig.source.insertion = 5
        await rig.search("cat")
        #expect(rig.controller.matchDescription == "2 of 3", "clause 4.4: insertion point 5 expected \"2 of 3\", got \(rig.controller.matchDescription.debugDescription)")
        rig.source.insertion = 19
        rig.controller.query = "cat "
        rig.controller.query = "cat"
        await rig.controller.settle()
        #expect(rig.controller.matchDescription == "1 of 3", "clause 4.4: insertion point 19 expected \"1 of 3\", got \(rig.controller.matchDescription.debugDescription)")
    }

    // clear-clause: find-replace#4.5
    @Test("find-replace#4.5: a stale result that arrives last is not shown")
    func staleResultLastArrival() async {
        for reversed in [true, false] {
            let rig = DFindRig(sourceText: "cat car cot cat")
            rig.controller.show(replace: false)
            await rig.controller.settle()
            rig.source.suspendFinds = true
            rig.controller.query = "c"        // 4 matches
            rig.controller.query = "cat"      // 2 matches
            let release = Task { @MainActor in
                let end = ContinuousClock.now + .seconds(2)
                while ContinuousClock.now < end {
                    rig.source.releaseAll(reversed: reversed)
                    try? await Task.sleep(for: .milliseconds(10))
                }
            }
            await rig.controller.settle()
            release.cancel()
            #expect(rig.controller.matchCount == 2 && rig.controller.matchDescription == "1 of 2",
                    "clause 4.5: after typing c then cat (released \(reversed ? "newest first" : "in order")) expected \"1 of 2\", got \(rig.controller.matchDescription.debugDescription)")
        }
    }

    // clear-clause: find-replace#4.6
    @Test("find-replace#4.6: the pane's error shows with no matches and nothing from the previous query")
    func invalidPatternShown() async {
        let rig = DFindRig(sourceText: "a( cat")
        await rig.search("cat")
        rig.controller.usesRegularExpression = true
        rig.controller.query = "a("
        await rig.controller.settle()
        #expect(rig.controller.errorMessage == "Invalid regular expression", "clause 4.6: got error \(String(describing: rig.controller.errorMessage))")
        #expect(rig.controller.matchCount == 0 && rig.controller.currentIndex == nil && rig.source.highlightedCount == 0,
                "clause 4.6: expected no matches or highlights, got \(rig.controller.matchCount) \(rig.source.highlightedCount)")
        #expect(rig.controller.matchDescription == "Invalid regular expression", "clause 4.6: description got \(rig.controller.matchDescription.debugDescription)")
    }

    // clear-clause: find-replace#4.6
    @Test("find-replace#4.6: the rendered pane's own message is shown as it is")
    func renderedErrorVerbatim() async {
        let rig = DFindRig(renderedText: "a(")
        rig.controller.target = .rendered
        rig.rendered.scripted = FindResult(count: 0, current: -1, error: "Invalid regular expression: missing )")
        rig.controller.usesRegularExpression = true
        await rig.search("a(")
        #expect(rig.controller.errorMessage == "Invalid regular expression: missing )",
                "clause 4.6: expected the page's message, got \(String(describing: rig.controller.errorMessage))")
    }

    // MARK: 5 moving

    private func findNextRig() async -> DFindRig {
        let rig = DFindRig(sourceText: "cat dog cat dog cat")
        await rig.search("cat")
        return rig
    }

    // clear-clause: find-replace#5.1
    @Test("find-replace#5.1: Find Next moves one match and shows it in the pane")
    func findNextMoves() async {
        let rig = await findNextRig()
        rig.controller.findNext()
        await rig.controller.settle()
        #expect(rig.controller.matchDescription == "2 of 3", "clause 5.1: expected \"2 of 3\", got \(rig.controller.matchDescription.debugDescription)")
        #expect(rig.source.selectCalls.last == 1, "clause 5.1: expected the pane asked to select match 1, got \(rig.source.selectCalls)")
        #expect(rig.beeps.count == 0, "clause 5.1: no beep expected")
    }

    // clear-clause: find-replace#5.1
    @Test("find-replace#5.1: with no current match Find Next goes to the first and clears the status")
    func findNextFromNone() async {
        let rig = DFindRig()
        rig.source.scripted = FindResult(count: 3, current: -1)
        await rig.search("cat")
        #expect(rig.controller.matchDescription == "3 matches", "clause 5.1 premise: \"3 matches\", got \(rig.controller.matchDescription.debugDescription)")
        rig.controller.findNext()
        await rig.controller.settle()
        #expect(rig.controller.currentIndex == 0 && rig.source.selectCalls.last == 0,
                "clause 5.1: expected index 0 selected, got \(String(describing: rig.controller.currentIndex)) \(rig.source.selectCalls)")
    }

    // clear-clause: find-replace#5.1, find-replace#6.6
    @Test("find-replace#5.1: Find Next clears the status message")
    func findNextClearsStatus() async {
        let rig = DFindRig(sourceText: "cat dog cat")
        await rig.search("cat", replace: true)
        rig.controller.replacement = "cats"
        rig.controller.replaceAll()
        await rig.controller.settle()
        #expect(rig.controller.statusMessage == "Replaced 2 matches", "clause 6.3 premise: status got \(String(describing: rig.controller.statusMessage))")
        rig.controller.findNext()
        await rig.controller.settle()
        #expect(rig.controller.statusMessage == nil, "clause 5.1/6.6: expected the status cleared after the match moved, got \(String(describing: rig.controller.statusMessage))")
    }

    // clear-clause: find-replace#5.2
    @Test("find-replace#5.2: Find Previous moves back one match; with no current match it goes to the last")
    func findPrevious() async {
        let rig = await findNextRig()
        rig.controller.findNext()
        await rig.controller.settle()
        rig.controller.findPrevious()
        await rig.controller.settle()
        #expect(rig.controller.matchDescription == "1 of 3", "clause 5.2: expected \"1 of 3\", got \(rig.controller.matchDescription.debugDescription)")
        let none = DFindRig()
        none.source.scripted = FindResult(count: 3, current: -1)
        await none.search("cat")
        none.controller.findPrevious()
        await none.controller.settle()
        #expect(none.controller.currentIndex == 2 && none.source.selectCalls.last == 2,
                "clause 5.2: with no current match expected the last (2), got \(String(describing: none.controller.currentIndex)) \(none.source.selectCalls)")
    }

    // clear-clause: find-replace#5.3
    @Test("find-replace#5.3: with Wrap Around on, Find Next and Previous wrap without a beep")
    func wrapOn() async {
        let rig = await findNextRig()
        rig.controller.findNext(); rig.controller.findNext()
        await rig.controller.settle()
        #expect(rig.controller.matchDescription == "3 of 3", "clause 5.3 premise: \"3 of 3\", got \(rig.controller.matchDescription.debugDescription)")
        rig.controller.findNext()
        await rig.controller.settle()
        #expect(rig.controller.matchDescription == "1 of 3", "clause 5.3: Next past the last expected \"1 of 3\", got \(rig.controller.matchDescription.debugDescription)")
        rig.controller.findPrevious()
        await rig.controller.settle()
        #expect(rig.controller.matchDescription == "3 of 3", "clause 5.3: Previous past the first expected \"3 of 3\", got \(rig.controller.matchDescription.debugDescription)")
        #expect(rig.beeps.count == 0, "clause 5.3: no beep expected while wrapping, got \(rig.beeps.count)")
    }

    // clear-clause: find-replace#5.3
    @Test("find-replace#5.3: with Wrap Around off, passing the end beeps and keeps the current match")
    func wrapOff() async {
        let rig = await findNextRig()
        rig.controller.wrapsAround = false
        rig.controller.findNext(); rig.controller.findNext()
        await rig.controller.settle()
        let selects = rig.source.selectCalls
        rig.controller.findNext()
        await rig.controller.settle()
        #expect(rig.beeps.count == 1 && rig.controller.matchDescription == "3 of 3",
                "clause 5.3: expected one beep and \"3 of 3\", got \(rig.beeps.count) \(rig.controller.matchDescription.debugDescription)")
        #expect(rig.source.selectCalls == selects, "clause 5.3: the pane must not be asked to move, calls \(selects) -> \(rig.source.selectCalls)")
        rig.controller.findPrevious(); rig.controller.findPrevious()
        await rig.controller.settle()
        rig.controller.findPrevious()
        await rig.controller.settle()
        #expect(rig.beeps.count == 2 && rig.controller.matchDescription == "1 of 3",
                "clause 5.3: Previous before the first expected a second beep and \"1 of 3\", got \(rig.beeps.count) \(rig.controller.matchDescription.debugDescription)")
    }

    // clear-clause: find-replace#5.4
    @Test("find-replace#5.4: Find Next and Previous with no matches beep and change nothing")
    func noMatchesBeep() async {
        let rig = DFindRig()
        await rig.search("zzz")
        let calls = rig.source.findCalls.count
        rig.controller.findNext()
        rig.controller.findPrevious()
        await rig.controller.settle()
        #expect(rig.beeps.count == 2, "clause 5.4: expected 2 beeps, got \(rig.beeps.count)")
        #expect(rig.controller.matchDescription == "No matches" && rig.source.selectCalls.isEmpty && rig.source.findCalls.count == calls,
                "clause 5.4: expected nothing else to change, got \(rig.controller.matchDescription.debugDescription) \(rig.source.selectCalls)")
    }

    // clear-clause: find-replace#5.5
    @Test("find-replace#5.5: Find Next on a hidden bar shows it without moving past the starting match")
    func findNextWhileHidden() async {
        let rig = DFindRig(sourceText: "cat dog cat dog cat")
        rig.controller.show(replace: true)
        rig.controller.query = "cat"
        await rig.controller.settle()
        rig.controller.close()
        await rig.controller.settle()
        rig.source.insertion = 5
        rig.controller.findNext()
        await rig.controller.settle()
        #expect(rig.controller.isVisible && rig.controller.showsReplace, "clause 5.5: expected the bar to show with the replace row as left")
        #expect(rig.controller.matchDescription == "2 of 3", "clause 5.5: expected \"2 of 3\", got \(rig.controller.matchDescription.debugDescription)")
        #expect(rig.beeps.count == 0, "clause 5.5: no beep expected")
        rig.controller.close()
        await rig.controller.settle()
        rig.source.insertion = 5
        rig.controller.findPrevious()
        await rig.controller.settle()
        #expect(rig.controller.matchDescription == "2 of 3" && rig.beeps.count == 0,
                "clause 5.5: Find Previous on a hidden bar also only shows, got \(rig.controller.matchDescription.debugDescription)")
    }

    // MARK: 8 pane choice

    // clear-clause: find-replace#8.1, find-replace#8.2
    @Test("find-replace#8.1: a pane gaining focus becomes the target and the old pane's search ends")
    func focusChangesTarget() async {
        let rig = DFindRig(sourceText: "cat cat cat", renderedText: "cat cat")
        await rig.search("cat")
        #expect(rig.source.highlightedCount == 3, "clause 8.2 premise: 3 source highlights")
        rig.controller.paneDidBecomeActive(.rendered)
        await rig.controller.settle()
        #expect(rig.controller.target == .rendered, "clause 8.1: expected target rendered, got \(rig.controller.target)")
        #expect(rig.source.highlightedCount == 0, "clause 8.2: expected no highlights left in the source pane, got \(rig.source.highlightedCount)")
        #expect(rig.rendered.highlightedCount == 2 && rig.controller.matchCount == 2,
                "clause 8.2: expected the rendered pane searched (2), got highlights \(rig.rendered.highlightedCount) count \(rig.controller.matchCount)")
    }

    // clear-clause: find-replace#8.2
    @Test("find-replace#8.2: setting the target ends the old search and searches the new pane")
    func targetSetting() async {
        let rig = DFindRig(sourceText: "cat cat cat", renderedText: "cat")
        await rig.search("cat")
        rig.controller.target = .rendered
        await rig.controller.settle()
        #expect(rig.source.highlightedCount == 0 && rig.rendered.highlightedCount == 1 && rig.controller.matchDescription == "1 of 1",
                "clause 8.2: expected the rendered pane's \"1 of 1\", got \(rig.controller.matchDescription.debugDescription), source highlights \(rig.source.highlightedCount)")
        rig.controller.target = .source
        await rig.controller.settle()
        #expect(rig.rendered.highlightedCount == 0 && rig.controller.matchDescription == "1 of 3",
                "clause 8.2: expected back to the source's \"1 of 3\", got \(rig.controller.matchDescription.debugDescription)")
    }

    // clear-clause: find-replace#8.2
    @Test("find-replace#8.2: a target change searches from the new pane's insertion point")
    func targetSearchesFromInsertion() async {
        let rig = DFindRig(sourceText: "cat", renderedText: "cat dog cat dog cat")
        rig.rendered.insertion = 5
        await rig.search("cat")
        rig.controller.target = .rendered
        await rig.controller.settle()
        #expect(rig.controller.matchDescription == "2 of 3", "clause 8.2/4.4: expected \"2 of 3\", got \(rig.controller.matchDescription.debugDescription)")
    }

    // clear-clause: find-replace#8.4
    @Test("find-replace#8.4: hiding the source pane moves the search to the rendered pane and focuses it")
    func sourceHidden() async {
        let rig = DFindRig(sourceText: "cat cat", renderedText: "cat")
        await rig.search("cat")
        rig.controller.sourcePaneDidHide()
        await rig.controller.settle()
        #expect(rig.controller.target == .rendered, "clause 8.4: expected target rendered, got \(rig.controller.target)")
        #expect(rig.rendered.focusCalls >= 1, "clause 8.4: expected the rendered pane focused, got \(rig.rendered.focusCalls)")
        #expect(rig.source.highlightedCount == 0 && rig.controller.matchCount == 1, "clause 8.4: expected the rendered pane's search shown")
    }

    // clear-clause: find-replace#8.5
    @Test("find-replace#8.5: an update from the pane that isn't the target is not shown")
    func updateFromOtherPane() async {
        let rig = DFindRig(sourceText: "cat cat cat", renderedText: "cat")
        await rig.search("cat")
        rig.controller.engine(rig.rendered, didUpdate: FindResult(count: 9, current: 4))
        #expect(rig.controller.matchCount == 3 && rig.controller.matchDescription == "1 of 3",
                "clause 8.5: expected the count unchanged (\"1 of 3\"), got \(rig.controller.matchDescription.debugDescription)")
    }

    // clear-clause: find-replace#8.5, find-replace#12.1
    @Test("find-replace#8.5: an update from the target pane is shown while the bar shows")
    func updateFromTarget() async {
        let rig = DFindRig(sourceText: "cat cat cat")
        await rig.search("cat")
        rig.controller.engine(rig.source, didUpdate: FindResult(count: 4, current: 2))
        #expect(rig.controller.matchDescription == "3 of 4", "clause 8.5: expected \"3 of 4\", got \(rig.controller.matchDescription.debugDescription)")
        rig.controller.close()
        await rig.controller.settle()
        rig.controller.engine(rig.source, didUpdate: FindResult(count: 7, current: 1))
        #expect(rig.controller.matchCount == 0, "clause 8.5: a hidden bar must not show an update, got count \(rig.controller.matchCount)")
    }
}
