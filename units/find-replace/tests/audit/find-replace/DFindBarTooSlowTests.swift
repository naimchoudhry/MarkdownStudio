// find-replace#4.7, 6.7: the find bar shows the pane's "Search took too long" (find controller, fake panes).
import Foundation
import Testing
import FindReplace
import FindReplaceContract

@Suite("find-replace find bar, search took too long")
struct DFindBarTooSlowTests {
    private let message = "Search took too long"

    // clear-clause: find-replace#4.7
    @Test("find-replace#4.7: the pane's tooSlow error shows with no matches and nothing from the previous query")
    func searchTooSlowShown() async {
        let rig = DFindRig(sourceText: "cat cat x")
        await rig.search("cat")
        #expect(rig.controller.matchDescription == "1 of 2" && rig.source.highlightedCount == 2, "clause 4.7 premise: \"1 of 2\" with 2 highlights, got \(rig.controller.matchDescription.debugDescription) \(rig.source.highlightedCount)")
        rig.source.scripted = FindResult(count: 0, current: -1, error: message)
        rig.controller.usesRegularExpression = true
        rig.controller.query = "^+?é"
        await rig.controller.settle()
        #expect(rig.controller.errorMessage == message, "clause 4.7: expected the error \(message.debugDescription), got \(String(describing: rig.controller.errorMessage))")
        #expect(rig.controller.matchDescription == message, "clause 4.7: expected the description \(message.debugDescription) (not \"No matches\"), got \(rig.controller.matchDescription.debugDescription)")
        #expect(rig.controller.matchCount == 0 && rig.controller.currentIndex == nil && rig.source.highlightedCount == 0,
                "clause 4.7: expected no matches and no highlights, got \(rig.controller.matchCount) \(String(describing: rig.controller.currentIndex)) \(rig.source.highlightedCount)")
    }

    // clear-clause: find-replace#4.7
    @Test("find-replace#4.7: the next search that finishes clears the tooSlow error")
    func tooSlowClears() async {
        let rig = DFindRig(sourceText: "cat dog")
        rig.source.scripted = FindResult(count: 0, current: -1, error: message)
        await rig.search("^+?é")
        #expect(rig.controller.errorMessage == message, "clause 4.7 premise: error shown, got \(String(describing: rig.controller.errorMessage))")
        rig.source.scripted = nil
        rig.controller.query = "cat"
        await rig.controller.settle()
        #expect(rig.controller.errorMessage == nil && rig.controller.matchDescription == "1 of 1",
                "clause 2.3/4.7: expected the error gone and \"1 of 1\", got \(String(describing: rig.controller.errorMessage)) \(rig.controller.matchDescription.debugDescription)")
    }

    // clear-clause: find-replace#6.7
    @Test("find-replace#6.7: Replace All stopped by the pane shows the error, no status and no matches")
    func replaceAllTooSlow() async {
        let rig = DFindRig(sourceText: "cat cat cat")
        await rig.search("cat", replace: true)
        rig.controller.replacement = "dog"
        rig.source.replaceAllResult = FindResult(count: 0, current: -1, error: message)
        rig.controller.replaceAll()
        await rig.controller.settle()
        #expect(rig.controller.errorMessage == message && rig.controller.matchDescription == message,
                "clause 6.7: expected the error \(message.debugDescription), got \(String(describing: rig.controller.errorMessage)) \(rig.controller.matchDescription.debugDescription)")
        #expect(rig.controller.statusMessage == nil, "clause 6.7: expected no \"Replaced N matches\" status, got \(String(describing: rig.controller.statusMessage))")
        #expect(rig.controller.matchCount == 0 && rig.controller.currentIndex == nil, "clause 6.7: expected no matches, got \(rig.controller.matchCount) \(String(describing: rig.controller.currentIndex))")
        #expect(rig.beeps.count == 0, "clause 6.7: a stopped Replace All is not a beep case, got \(rig.beeps.count) beeps")
    }

    // clear-clause: find-replace#6.7
    @Test("find-replace#6.7: Replace stopped by the pane shows the error, no status and no matches")
    func replaceTooSlow() async {
        let rig = DFindRig(sourceText: "cat cat cat")
        await rig.search("cat", replace: true)
        rig.controller.replacement = "dog"
        rig.source.replaceResult = FindResult(count: 0, current: -1, error: message)
        rig.controller.replaceCurrent()
        await rig.controller.settle()
        #expect(rig.controller.errorMessage == message && rig.controller.matchDescription == message,
                "clause 6.7: expected the error \(message.debugDescription), got \(String(describing: rig.controller.errorMessage)) \(rig.controller.matchDescription.debugDescription)")
        #expect(rig.controller.statusMessage == nil, "clause 6.7: expected no status, got \(String(describing: rig.controller.statusMessage))")
        #expect(rig.controller.matchCount == 0 && rig.controller.currentIndex == nil, "clause 6.7: expected no matches, got \(rig.controller.matchCount) \(String(describing: rig.controller.currentIndex))")
    }
}
