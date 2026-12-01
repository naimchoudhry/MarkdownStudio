import AppKit
import Testing
import WindowPlacementContract
import WindowPlacement

// Requirement 1: Open Documents In

// clear-clause: window-placement#1.1
@Test("window-placement#1.1: choices are Ask Each Time, New Tab, New Window, System Setting in that order, with the stored raw values")
func choicesOrderAndRawValues() {
    let all = OpenPlacement.allCases
    #expect(all.map(\.title) == ["Ask Each Time", "New Tab", "New Window", "System Setting"],
            "clause 1.1: expected titles in order Ask Each Time, New Tab, New Window, System Setting, got \(all.map(\.title))")
    #expect(all.map(\.rawValue) == ["ask", "tab", "window", "system"],
            "clause 1.1: expected raw values [ask, tab, window, system], got \(all.map(\.rawValue))")
    #expect(OpenPlacement.key == "OpenDocumentsIn", "clause 1.1: expected key OpenDocumentsIn, got \(OpenPlacement.key)")
}

// clear-clause: window-placement#1.1
@Test("window-placement#1.1: a missing or unknown stored value means Ask Each Time; release 1.7 values are read")
func storedValueIsRead() {
    withTempDefaults { defaults in
        #expect(makeRig(defaults).controller.placement == .ask, "clause 1.1: missing value expected .ask")
    }
    for placement in OpenPlacement.allCases {
        withTempDefaults { defaults in
            defaults.set(placement.rawValue, forKey: "OpenDocumentsIn")
            let actual = makeRig(defaults).controller.placement
            #expect(actual == placement, "clause 1.1: stored \"\(placement.rawValue)\" expected \(placement), got \(actual)")
        }
    }
    withTempDefaults { defaults in
        defaults.set("sideways", forKey: "OpenDocumentsIn")
        let actual = makeRig(defaults).controller.placement
        #expect(actual == .ask, "clause 1.1: \"sideways\" expected .ask, got \(actual)")
    }
}

// clear-clause: window-placement#1.1
@Test("window-placement#1.1: any stored string other than the four values reads as Ask Each Time (property)")
func unknownStoredValuesReadAsAsk() {
    var rng = SeededGenerator()
    let seed = rng.seed
    let alphabet = Array("abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ 0123456789-_é")
    let known = Set(OpenPlacement.allCases.map(\.rawValue))
    for _ in 0..<150 {
        let length = Int.random(in: 0...10, using: &rng)
        var text = String((0..<length).map { _ in alphabet.randomElement(using: &rng)! })
        if known.contains(text) { text += "x" }
        withTempDefaults { defaults in
            defaults.set(text, forKey: "OpenDocumentsIn")
            let actual = makeRig(defaults).controller.placement
            #expect(actual == .ask, "clause 1.1: stored \"\(text)\" expected .ask, got \(actual) (CLEAR_SEED=\(seed))")
        }
    }
}

// clear-clause: window-placement#1.1
@Test("window-placement#1.1: choosing a placement stores its raw value")
func choosingStores() {
    for placement in OpenPlacement.allCases {
        withTempDefaults { defaults in
            let rig = makeRig(defaults)
            rig.controller.placement = placement
            let stored = defaults.string(forKey: "OpenDocumentsIn")
            #expect(stored == placement.rawValue, "clause 1.1: choosing \(placement) expected \"\(placement.rawValue)\" stored, got \(String(describing: stored))")
            #expect(rig.controller.placement == placement, "clause 1.1: expected placement \(placement), got \(rig.controller.placement)")
        }
    }
}

// clear-clause: window-placement#1.1
@Test("window-placement#1.1: the File menu's Open Documents In submenu, order and check mark", .disabled("BACKLOG: needs a UI scenario test"))
func openDocumentsInSubmenu() {
    // Scenario: open the File menu; "Open Documents In" follows the New and Open items, lists Ask Each Time,
    // New Tab, New Window, System Setting in that order, with the current choice checked.
}

// clear-clause: window-placement#1.2
@Test("window-placement#1.2: with no other document window a new window is left as is, whatever the choice")
func firstWindowLeftAsIs() {
    for placement in OpenPlacement.allCases {
        withTempDefaults { defaults in
            let rig = makeRig(defaults, placement: placement)
            let actual = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: false)
            #expect(actual == .leaveAsIs, "clause 1.2: placement \(placement), no other window: expected .leaveAsIs, got \(actual)")
        }
    }
}

// clear-clause: window-placement#1.2
@Test("window-placement#1.2: place(_:) with no other document window neither asks nor moves the window")
func placeFirstWindowShowsNoSheet() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .ask)
        rig.environment.frontWindow = nil
        let window = makeWindow()
        rig.controller.place(window)
        #expect(window.attachedSheet == nil, "clause 1.2: expected no sheet on the first document window, got \(String(describing: window.attachedSheet))")
        #expect((window.tabbedWindows ?? []).isEmpty, "clause 1.2: expected the window not to be tabbed")
    }
}

// clear-clause: window-placement#1.3
@Test("window-placement#1.3: New Tab with another document window visible arranges as a tab")
func newTabArrangesAsTab() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .tab)
        let actual = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true)
        #expect(actual == .tab, "clause 1.3: expected .tab, got \(actual)")
    }
}

// clear-clause: window-placement#1.3
@Test("window-placement#1.3: place(_:) does not tab onto a window the environment doesn't offer (not a document window, or hidden)")
func placeDoesNotJoinAbsentWindow() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .tab)
        rig.environment.frontWindow = nil
        let window = makeWindow()
        rig.controller.place(window)
        #expect((window.tabbedWindows ?? []).isEmpty, "clause 1.3: expected no tab group when frontDocumentWindow is nil")
    }
}

// clear-clause: window-placement#1.3
@Test("window-placement#1.3: the new window becomes a selected tab beside the front document window", .disabled("BACKLOG: needs a UI scenario test"))
func tabbedBesideFrontWindow() {
    // Scenario: a.md open and in front; open b.md with New Tab chosen -> b.md is a tab beside a.md and selected.
    // If AppKit already tabbed it, it is left as is. A hidden window or the guide window is never joined.
}

// clear-clause: window-placement#1.4
@Test("window-placement#1.4: New Window with another document window visible arranges as a window")
func newWindowArrangesAsWindow() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .window)
        let actual = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: true)
        #expect(actual == .window, "clause 1.4: expected .window, got \(actual)")
    }
}

// clear-clause: window-placement#1.4
@Test("window-placement#1.4: a window AppKit tabbed is moved out into its own window and brought to the front", .disabled("BACKLOG: needs a UI scenario test"))
func movedOutOfTabBar() {
    // Scenario: System Settings prefers tabs, choice New Window; open b.md -> b.md has its own window,
    // is not in a.md's tab bar, and is in front.
}

// clear-clause: window-placement#1.5
@Test("window-placement#1.5: System Setting leaves every new window as is")
func systemSettingLeavesAsIs() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .system)
        for hasOther in [true, false] {
            let actual = rig.controller.arrangement(forNewWindow: makeWindow(), hasOtherDocumentWindow: hasOther)
            #expect(actual == .leaveAsIs, "clause 1.5: placement .system, other window \(hasOther): expected .leaveAsIs, got \(actual)")
        }
    }
}

// clear-clause: window-placement#1.5
@Test("window-placement#1.5: place(_:) under System Setting doesn't re-tab or ask")
func placeUnderSystemSettingDoesNothing() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .system)
        let window = makeWindow()
        rig.controller.place(window)
        #expect(window.attachedSheet == nil, "clause 1.5: expected no sheet")
        #expect((window.tabbedWindows ?? []).isEmpty, "clause 1.5: expected the window left alone")
    }
}

// clear-clause: window-placement#1.6
@Test("window-placement#1.6: a window is decided once; asking again leaves it alone")
func decidedOnce() {
    for placement in [OpenPlacement.ask, .tab, .window] {
        withTempDefaults { defaults in
            let rig = makeRig(defaults, placement: placement)
            let window = makeWindow()
            let first = rig.controller.arrangement(forNewWindow: window, hasOtherDocumentWindow: true)
            let second = rig.controller.arrangement(forNewWindow: window, hasOtherDocumentWindow: true)
            #expect(first != .leaveAsIs, "clause 1.6: placement \(placement): first decision expected an arrangement, got \(first)")
            #expect(second == .leaveAsIs, "clause 1.6: placement \(placement): second decision for the same window expected .leaveAsIs, got \(second)")
        }
    }
}

// clear-clause: window-placement#1.6
@Test("window-placement#1.6: asking again for a window doesn't consume another one-off choice")
func decidedOnceKeepsQueue() {
    withTempDefaults { defaults in
        let rig = makeRig(defaults, placement: .ask)
        rig.controller.newDocument(in: .tab)
        rig.controller.newDocument(in: .window)
        let w1 = makeWindow(), w2 = makeWindow()
        let a = rig.controller.arrangement(forNewWindow: w1, hasOtherDocumentWindow: true)
        _ = rig.controller.arrangement(forNewWindow: w1, hasOtherDocumentWindow: true)
        let b = rig.controller.arrangement(forNewWindow: w2, hasOtherDocumentWindow: true)
        #expect(a == .tab, "clause 1.6: expected first window .tab, got \(a)")
        #expect(b == .window, "clause 1.6: expected second window .window (queue not consumed by repeat), got \(b)")
    }
}

// clear-clause: window-placement#1.6
@Test("window-placement#1.6: place(_:) twice for the same window shows at most one sheet and doesn't re-arrange", .disabled("BACKLOG: needs a UI scenario test"))
func placeTwiceOneSheet() {
    // Scenario: Ask Each Time, a.md open; open b.md; place(b's window) called twice -> one sheet at most;
    // after the user rearranges the window, a later place() doesn't move it.
}
