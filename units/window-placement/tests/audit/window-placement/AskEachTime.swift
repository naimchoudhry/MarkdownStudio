import AppKit
import Testing
import WindowPlacementContract
import WindowPlacement

// Requirement 2: Ask Each Time

// clear-clause: window-placement#2.1
@Test("window-placement#2.1: Ask Each Time with another document window arranges as ask")
func askArrangement() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .ask)
        let actual = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true)
        #expect(actual == .ask, "clause 2.1: expected .ask, got \(actual)")
    }
}

// clear-clause: window-placement#2.1
@Test("window-placement#2.1: the sheet's message, informative text and buttons")
func askSheetText() {
    #expect(WindowPlacementText.askMessage(fileName: "b.md") == "Open “b.md” in a new tab or a new window?",
            "clause 2.1: expected Open “b.md” in a new tab or a new window?, got \(WindowPlacementText.askMessage(fileName: "b.md"))")
    #expect(WindowPlacementText.askMessage(fileName: nil) == "Open “this document” in a new tab or a new window?",
            "clause 2.1: expected the this-document wording, got \(WindowPlacementText.askMessage(fileName: nil))")
    #expect(WindowPlacementText.askInformative == "You can change this later in File ▸ Open Documents In.",
            "clause 2.1: got \(WindowPlacementText.askInformative)")
    #expect(WindowPlacementText.askTabButton == "New Tab", "clause 2.1: got \(WindowPlacementText.askTabButton)")
    #expect(WindowPlacementText.askWindowButton == "New Window", "clause 2.1: got \(WindowPlacementText.askWindowButton)")
    #expect(WindowPlacementText.askAlwaysCheckbox == "Always do this", "clause 2.1: got \(WindowPlacementText.askAlwaysCheckbox)")
}

// clear-clause: window-placement#2.1
@Test("window-placement#2.1: once on screen, the sheet appears on the window with an unticked Always do this box; a window that never appears gets none", .disabled("BACKLOG: needs a UI scenario test"))
func askSheetShown() {
    // Scenario: Ask Each Time, a.md open; open b.md -> a sheet "Open “b.md” in a new tab or a new window?"
    // with buttons New Tab / New Window and an unticked "Always do this". File > New shows "this document".
    // A window that never appears on screen within about 3 seconds gets no sheet.
}

// clear-clause: window-placement#2.2
@Test("window-placement#2.2: answering New Tab with Always do this arranges a tab and stores \"tab\"")
func answerTabAlways() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .ask)
        let actual = rig.controller.answerAsk(.newTab, alwaysDoThis: true)
        #expect(actual == .tab, "clause 2.2: expected .tab, got \(actual)")
        let stored = defaults.string(forKey: "OpenDocumentsIn")
        #expect(stored == "tab", "clause 2.2: expected \"tab\" stored, got \(String(describing: stored))")
        #expect(rig.controller.placement == .tab, "clause 2.2: expected placement .tab, got \(rig.controller.placement)")
    }
}

// clear-clause: window-placement#2.2
@Test("window-placement#2.2: answering New Window without Always do this arranges a window and leaves the stored choice alone")
func answerWindowOnce() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .ask)
        let actual = rig.controller.answerAsk(.newWindow, alwaysDoThis: false)
        #expect(actual == .window, "clause 2.2: expected .window, got \(actual)")
        let stored = defaults.string(forKey: "OpenDocumentsIn")
        #expect(stored == "ask", "clause 2.2: expected \"ask\" unchanged, got \(String(describing: stored))")
        #expect(rig.controller.placement == .ask, "clause 2.2: expected placement .ask unchanged, got \(rig.controller.placement)")
    }
    withTempDefaults { defaults in
        let rig = makeRig(defaults)
        _ = rig.controller.answerAsk(.newTab, alwaysDoThis: false)
        #expect(defaults.object(forKey: "OpenDocumentsIn") == nil, "clause 2.2: expected a missing key to stay missing")
    }
}

// clear-clause: window-placement#2.2
@Test("window-placement#2.2: the stored choice changes exactly when Always do this is ticked (property)")
func answerProperty() {
    var rng = SeededGenerator()
    let seed = rng.seed
    for _ in 0..<120 {
        let start = OpenPlacement.allCases.randomElement(using: &rng)!
        let answer: AskAnswer = Bool.random(using: &rng) ? .newTab : .newWindow
        let always = Bool.random(using: &rng)
        withTempDefaults { defaults in
            let rig = makeRig(defaults, placement: start)
            let result = rig.controller.answerAsk(answer, alwaysDoThis: always)
            let expectedArrangement: WindowArrangement = answer == .newTab ? .tab : .window
            let expectedStored: OpenPlacement = always ? (answer == .newTab ? .tab : .window) : start
            #expect(result == expectedArrangement, "clause 2.2: \(answer) expected \(expectedArrangement), got \(result) (CLEAR_SEED=\(seed))")
            #expect(defaults.string(forKey: "OpenDocumentsIn") == expectedStored.rawValue,
                    "clause 2.2: \(answer) always \(always) from \(start): expected stored \(expectedStored.rawValue), got \(String(describing: defaults.string(forKey: "OpenDocumentsIn"))) (CLEAR_SEED=\(seed))")
        }
    }
}
