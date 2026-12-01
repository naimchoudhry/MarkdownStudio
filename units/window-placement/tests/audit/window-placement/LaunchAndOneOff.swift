import AppKit
import Testing
import WindowPlacementContract
import WindowPlacement

// Requirement 3: Restored windows

// clear-clause: window-placement#3.1
@Test("window-placement#3.1: launch settle delay is 1.5 seconds")
func settleDelay() {
    #expect(WindowPlacementUnit.launchSettleDelay == .seconds(1.5), "clause 3.1: expected 1.5 s, got \(WindowPlacementUnit.launchSettleDelay)")
}

// clear-clause: window-placement#3.1
@Test("window-placement#3.1: before launchDidSettle every new window is left as is, whatever the choice")
func restoredWindowsLeftAsIs() {
    for placement in OpenPlacement.allCases {
        withTempDefaults { defaults in
            let rig = makeRig(defaults, placement: placement, settled: false)
            for _ in 0..<3 {
                let actual = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true)
                #expect(actual == .leaveAsIs, "clause 3.1: placement \(placement) before settle: expected .leaveAsIs, got \(actual)")
            }
        }
    }
}

// clear-clause: window-placement#3.1
@Test("window-placement#3.1: after launchDidSettle windows follow the choice again")
func settledFollowsChoice() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .tab, settled: false)
        _ = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true)
        rig.controller.launchDidSettle()
        let actual = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true)
        #expect(actual == .tab, "clause 3.1: expected .tab after settling, got \(actual)")
    }
}

// clear-clause: window-placement#3.1
@Test("window-placement#3.1: place(_:) while launching shows no sheet and doesn't re-tab a restored window")
func placeWhileLaunching() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .ask, settled: false)
        let window = makeWindow()
        rig.controller.place(window)
        #expect(window.attachedSheet == nil, "clause 3.1: expected no sheet on a restored window")
        #expect((window.tabbedWindows ?? []).isEmpty, "clause 3.1: expected the restored window left alone")
    }
}

// clear-clause: window-placement#3.1
@Test("window-placement#3.1: relaunch with three restored tabs and Ask Each Time shows three tabs and no sheet", .disabled("BACKLOG: needs a UI scenario test"))
func relaunchKeepsTabs() {
    // Scenario: quit with three tabs open, Ask Each Time; relaunch -> same three tabs, no sheet.
}

// Requirement 4: Open in New Tab / Open in New Window

// clear-clause: window-placement#4.1
@Test("window-placement#4.1: menu item titles and key")
func openMenuText() {
    #expect(WindowPlacementText.openInNewTabMenuItem == "Open in New Tab…", "clause 4.1: got \(WindowPlacementText.openInNewTabMenuItem)")
    #expect(WindowPlacementText.openInNewWindowMenuItem == "Open in New Window…", "clause 4.1: got \(WindowPlacementText.openInNewWindowMenuItem)")
    #expect(WindowPlacementText.openInNewTabKey == "o", "clause 4.1: got \(WindowPlacementText.openInNewTabKey)")
    #expect(WindowPlacementText.openDocumentsInMenu == "Open Documents In", "clause 4.1: got \(WindowPlacementText.openDocumentsInMenu)")
}

// clear-clause: window-placement#4.1
@Test("window-placement#4.1: Open in New Tab with two files opens both as tabs, without asking, whatever the choice")
func openInNewTab() async {
    for placement in OpenPlacement.allCases {
        await withTempDefaultsAsync { defaults in
            let rig = makeRig(defaults, placement: placement)
            rig.environment.filesToChoose = [url("b.md"), url("c.md")]
            await rig.controller.openDocuments(in: .tab)
            #expect(rig.environment.chooseCalls.count == 1, "clause 4.1: expected one open panel, got \(rig.environment.chooseCalls.count)")
            #expect(rig.environment.chooseCalls.first == rig.types, "clause 4.1: expected the readable types \(rig.types), got \(String(describing: rig.environment.chooseCalls.first))")
            #expect(rig.environment.openedURLs == [url("b.md"), url("c.md")], "clause 4.1: expected b.md then c.md opened, got \(rig.environment.openedURLs)")
            #expect(rig.environment.arrangements == [.tab, .tab], "clause 4.1: placement \(placement): expected [tab, tab], got \(rig.environment.arrangements)")
            #expect(defaults.string(forKey: "OpenDocumentsIn") == placement.rawValue,
                    "clause 4.1: placement \(placement): the stored choice must not change, got \(String(describing: defaults.string(forKey: "OpenDocumentsIn")))")
        }
    }
}

// clear-clause: window-placement#4.1
@Test("window-placement#4.1: Open in New Window opens each file in its own window, whatever the choice")
func openInNewWindow() async {
    for placement in OpenPlacement.allCases {
        await withTempDefaultsAsync { defaults in
            let rig = makeRig(defaults, placement: placement)
            rig.environment.filesToChoose = [url("b.md"), url("c.md")]
            await rig.controller.openDocuments(in: .window)
            #expect(rig.environment.arrangements == [.window, .window], "clause 4.1: placement \(placement): expected [window, window], got \(rig.environment.arrangements)")
        }
    }
}

// clear-clause: window-placement#4.1
@Test("window-placement#4.1: cancelling the panel opens nothing and remembers nothing")
func openCancelled() async {
    await withTempDefaultsAsync { defaults in
        let rig = makeRig(defaults, placement: .ask)
        rig.environment.filesToChoose = []
        await rig.controller.openDocuments(in: .tab)
        #expect(rig.environment.openedURLs.isEmpty, "clause 4.1: expected nothing opened, got \(rig.environment.openedURLs)")
        #expect(rig.environment.newDocumentCount == 0, "clause 4.1: expected no new document")
        let next = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true)
        #expect(next == .ask, "clause 4.1: expected the next window to follow the choice (.ask), got \(next)")
        #expect(defaults.string(forKey: "OpenDocumentsIn") == "ask", "clause 4.1: stored choice must be unchanged")
    }
}

// clear-clause: window-placement#4.1
@Test("window-placement#4.1: File menu items show the open panel and open into the front window", .disabled("BACKLOG: needs a UI scenario test"))
func openMenuScenario() {
    // Scenario: Ask Each Time, a.md open; File > Open in New Tab… (⌥⌘O), choose b.md and c.md ->
    // two new tabs in the front window, no sheet. Open in New Window… -> each file in its own window.
}

// clear-clause: window-placement#4.2
@Test("window-placement#4.2: one-off choices are used oldest first, one per window, before the stored choice")
func oneOffQueue() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .ask)
        rig.controller.newDocument(in: .tab)
        rig.controller.newDocument(in: .window)
        let results = (0..<3).map { _ in rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true) }
        #expect(results == [.tab, .window, .ask], "clause 4.2: expected [tab, window, ask], got \(results)")
    }
}

// clear-clause: window-placement#4.2
@Test("window-placement#4.2: a one-off choice is consumed by a window that is left as is")
func oneOffConsumedWhenLeftAsIs() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .ask)
        rig.controller.newDocument(in: .tab)
        let first = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: false)
        let second = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true)
        #expect(first == .leaveAsIs, "clause 4.2: expected .leaveAsIs for the first window, got \(first)")
        #expect(second == .ask, "clause 4.2: expected the queue empty and the choice .ask, got \(second)")
    }
}

// clear-clause: window-placement#4.2, window-placement#3.1
@Test("window-placement#4.2: a one-off choice is consumed by a window left as is while launching")
func oneOffConsumedWhileLaunching() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .ask, settled: false)
        rig.controller.newDocument(in: .window)
        let first = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true)
        rig.controller.launchDidSettle()
        let second = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true)
        #expect(first == .leaveAsIs, "clause 4.2/3.1: expected .leaveAsIs while launching, got \(first)")
        #expect(second == .ask, "clause 4.2: expected the one-off choice used up, got \(second)")
    }
}

// clear-clause: window-placement#4.2
@Test("window-placement#4.2: one one-off choice never places two windows (property)")
func oneOffNeverTwice() {
    var rng = SeededGenerator()
    let seed = rng.seed
    for _ in 0..<120 {
        let count = Int.random(in: 0...5, using: &rng)
        let choices = (0..<count).map { _ in Bool.random(using: &rng) ? OpenPlacement.tab : .window }
        let stored = [OpenPlacement.ask, .tab, .window, .system].randomElement(using: &rng)!
        withTempDefaults { defaults in
            let rig = makeRig(defaults, placement: stored)
            for choice in choices { rig.controller.newDocument(in: choice) }
            let results = (0..<(count + 2)).map { _ in rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true) }
            let expectedFromQueue: [WindowArrangement] = choices.map { $0 == .tab ? .tab : .window }
            let fallback: WindowArrangement = switch stored { case .ask: .ask; case .tab: .tab; case .window: .window; case .system: .leaveAsIs }
            let expected = expectedFromQueue + [fallback, fallback]
            #expect(results == expected, "clause 4.2: queue \(choices), stored \(stored): expected \(expected), got \(results) (CLEAR_SEED=\(seed))")
        }
    }
}

// clear-clause: window-placement#4.3
@Test("window-placement#4.3: a file that opens no new window drops its one-off choice")
func droppedWhenNoWindow() async {
    await withTempDefaultsAsync { defaults in
        let rig = makeRig(defaults, placement: .ask)
        rig.environment.filesToChoose = [url("a.md")]
        rig.environment.opensNewWindow[url("a.md")] = false
        await rig.controller.openDocuments(in: .window)
        #expect(rig.environment.openedURLs == [url("a.md")], "clause 4.3: expected a.md tried, got \(rig.environment.openedURLs)")
        let later = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true)
        #expect(later == .ask, "clause 4.3: a later window expected to follow the choice (.ask), got \(later)")
    }
}

// clear-clause: window-placement#4.3
@Test("window-placement#4.3: a dropped choice doesn't shift the choices of the files that did open")
func droppedKeepsLaterFiles() async {
    await withTempDefaultsAsync { defaults in
        let rig = makeRig(defaults, placement: .ask)
        rig.environment.filesToChoose = [url("a.md"), url("b.md")]
        rig.environment.opensNewWindow[url("a.md")] = false
        await rig.controller.openDocuments(in: .window)
        #expect(rig.environment.arrangements == [.window], "clause 4.3: expected b.md's window arranged .window, got \(rig.environment.arrangements)")
        let later = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true)
        #expect(later == .ask, "clause 4.3: expected nothing left in the queue (.ask), got \(later)")
    }
}

// Requirement 5: The tab bar's + button

// clear-clause: window-placement#5.1
@Test("window-placement#5.1: the + button sheet's text")
func newTabSheetText() {
    #expect(WindowPlacementText.newTabMessage == "New Tab", "clause 5.1: got \(WindowPlacementText.newTabMessage)")
    #expect(WindowPlacementText.newTabInformative == "Create a new document, or open existing documents in new tabs?", "clause 5.1: got \(WindowPlacementText.newTabInformative)")
    #expect(WindowPlacementText.newTabNewDocumentButton == "New Document", "clause 5.1: got \(WindowPlacementText.newTabNewDocumentButton)")
    #expect(WindowPlacementText.newTabOpenButton == "Open…", "clause 5.1: got \(WindowPlacementText.newTabOpenButton)")
    #expect(WindowPlacementText.newTabCancelButton == "Cancel", "clause 5.1: got \(WindowPlacementText.newTabCancelButton)")
}

// clear-clause: window-placement#5.1
@Test("window-placement#5.1: clicking + shows the New Tab sheet and creates no document yet", .disabled("BACKLOG: needs a UI scenario test"))
func plusButtonSheet() {
    // Scenario: click the + at the end of a document window's tab bar -> a sheet "New Tab" with buttons
    // New Document, Open…, Cancel on that window; no untitled document exists yet.
}

// clear-clause: window-placement#5.2
@Test("window-placement#5.2: New Document creates one untitled document as a tab, whatever the choice")
func plusNewDocument() async {
    for placement in OpenPlacement.allCases {
        await withTempDefaultsAsync { defaults in
            let rig = makeRig(defaults, placement: placement)
            await rig.controller.answerNewTab(.newDocument)
            #expect(rig.environment.newDocumentCount == 1, "clause 5.2: expected one new document, got \(rig.environment.newDocumentCount)")
            #expect(rig.environment.chooseCalls.isEmpty, "clause 5.2: expected no open panel")
            let next = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true)
            #expect(next == .tab, "clause 5.2: placement \(placement): expected the new document's window .tab, got \(next)")
        }
    }
}

// clear-clause: window-placement#5.2
@Test("window-placement#5.2: newDocument(in: .tab) creates one document with a one-off tab choice")
func newDocumentInTab() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .window)
        rig.controller.newDocument(in: .tab)
        #expect(rig.environment.newDocumentCount == 1, "clause 5.2: expected one new document, got \(rig.environment.newDocumentCount)")
        let next = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true)
        #expect(next == .tab, "clause 5.2: expected .tab, got \(next)")
    }
}

// clear-clause: window-placement#5.3
@Test("window-placement#5.3: Open… acts as Open in New Tab")
func plusOpen() async {
    await withTempDefaultsAsync { defaults in
        let rig = makeRig(defaults, placement: .window)
        rig.environment.filesToChoose = [url("b.md"), url("c.md")]
        await rig.controller.answerNewTab(.open)
        #expect(rig.environment.chooseCalls == [rig.types], "clause 5.3: expected one panel with the readable types, got \(rig.environment.chooseCalls)")
        #expect(rig.environment.openedURLs == [url("b.md"), url("c.md")], "clause 5.3: got \(rig.environment.openedURLs)")
        #expect(rig.environment.arrangements == [.tab, .tab], "clause 5.3: expected [tab, tab], got \(rig.environment.arrangements)")
        #expect(rig.environment.newDocumentCount == 0, "clause 5.3: expected no new document")
    }
}

// clear-clause: window-placement#5.3
@Test("window-placement#5.3: Cancel does nothing at all")
func plusCancel() async {
    await withTempDefaultsAsync { defaults in
        let rig = makeRig(defaults, placement: .ask)
        rig.environment.filesToChoose = [url("b.md")]
        await rig.controller.answerNewTab(.cancel)
        #expect(rig.environment.chooseCalls.isEmpty, "clause 5.3: expected no panel, got \(rig.environment.chooseCalls.count)")
        #expect(rig.environment.openedURLs.isEmpty, "clause 5.3: expected nothing opened")
        #expect(rig.environment.newDocumentCount == 0, "clause 5.3: expected no document")
        let next = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true)
        #expect(next == .ask, "clause 5.3: expected no one-off choice left (.ask), got \(next)")
    }
}
