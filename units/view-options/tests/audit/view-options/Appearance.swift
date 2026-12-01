import Testing
import Foundation
import ViewOptionsContract
import ViewOptions

private func makeAppearance(_ defaults: UserDefaults, stored: Any? = nil) -> (any AppAppearanceControlling, AppearanceRecorder) {
    if let stored { defaults.set(stored, forKey: AppAppearance.key) }
    let recorder = AppearanceRecorder()
    let controller = Unit.makeAppearance(defaults: defaults) { recorder.apply($0) }
    return (controller, recorder)
}

// MARK: - 4.1 Three choices

// clear-clause: view-options#4.1
@Test("view-options#4.1: the choices are On, System Default and Off")
func appearanceChoices() {
    #expect(AppAppearance.allCases == [.dark, .system, .light], "clause 4.1: expected [dark, system, light], got \(AppAppearance.allCases)")
    #expect(AppAppearance.allCases.map(\.title) == ["On", "System Default", "Off"], "clause 4.1: titles, got \(AppAppearance.allCases.map(\.title))")
}

// clear-clause: view-options#4.1
@Test("view-options#4.1: choosing a value applies it to the whole app at once")
func appearanceAppliedAtOnce() {
    for choice in AppAppearance.allCases {
        withSuite { defaults in
            let (controller, recorder) = makeAppearance(defaults)
            let before = recorder.applied.count
            controller.setAppearance(choice)
            let newCalls = Array(recorder.applied.dropFirst(before))
            #expect(!newCalls.isEmpty, "clause 4.1: choosing \(choice) expected it to be applied at once")
            #expect(newCalls.allSatisfy { $0 == choice }, "clause 4.1: choosing \(choice) expected only \(choice) applied, got \(newCalls)")
            #expect(controller.appearance == choice, "clause 4.1: expected the current choice \(choice), got \(controller.appearance)")
        }
    }
}

// clear-clause: view-options#4.1
@Test("view-options#4.1: a choice is applied to every window, the guide, the open panel and the web pages' color scheme", .disabled("BACKLOG: needs a UI scenario test"))
func appearanceAppliesEverywhere() {
    // The unit hands the choice to the app's `apply` closure (tested above); that this turns every window, the guide,
    // the open panel and prefers-color-scheme dark/light needs the running app. Scenario: choose On in one window;
    // every window, the guide and the open panel turn dark; a rendered page reports prefers-color-scheme: dark.
}

// MARK: - 4.2 Stored value

// clear-clause: view-options#4.2
@Test("view-options#4.2: \"dark\" is On, missing is System Default, \"sepia\" is System Default")
func appearanceStoredExamples() {
    withSuite { defaults in
        let (dark, _) = makeAppearance(defaults, stored: "dark")
        #expect(dark.appearance == .dark, "clause 4.2: \"dark\" expected On, got \(dark.appearance)")
    }
    withSuite { defaults in
        let (missing, _) = makeAppearance(defaults)
        #expect(missing.appearance == .system, "clause 4.2: missing expected System Default, got \(missing.appearance)")
    }
    withSuite { defaults in
        let (sepia, _) = makeAppearance(defaults, stored: "sepia")
        #expect(sepia.appearance == .system, "clause 4.2: \"sepia\" expected System Default, got \(sepia.appearance)")
    }
    withSuite { defaults in
        let (light, _) = makeAppearance(defaults, stored: "light")
        #expect(light.appearance == .light, "clause 4.2: \"light\" expected Off, got \(light.appearance)")
        let (system, _) = makeAppearance(defaults, stored: "system")
        #expect(system.appearance == .system, "clause 4.2: \"system\" expected System Default, got \(system.appearance)")
    }
}

// clear-clause: view-options#4.2
@Test("view-options#4.2: choosing Off stores \"light\"; the raw values are dark, system and light")
func appearanceStoresRawValue() {
    #expect(AppAppearance.key == "AppAppearance", "clause 4.2: key expected AppAppearance, got \(AppAppearance.key)")
    #expect(AppAppearance.allCases.map(\.rawValue) == ["dark", "system", "light"], "clause 4.2: raw values, got \(AppAppearance.allCases.map(\.rawValue))")
    for (choice, raw) in [(AppAppearance.light, "light"), (.dark, "dark"), (.system, "system")] {
        withSuite { defaults in
            let (controller, _) = makeAppearance(defaults)
            controller.setAppearance(choice)
            #expect(defaults.object(forKey: "AppAppearance") as? String == raw, "clause 4.2: choosing \(choice) expected \"\(raw)\" stored, got \(String(describing: defaults.object(forKey: "AppAppearance")))")
            let relaunched = Unit.makeAppearance(defaults: defaults) { _ in }
            #expect(relaunched.appearance == choice, "clause 4.2: expected \(choice) after relaunch, got \(relaunched.appearance)")
        }
    }
}

// clear-clause: view-options#4.2
@Test("view-options#4.2: fuzz: any stored value other than the three raw values is System Default, and nothing crashes")
func appearanceFuzz() {
    var rng = AuditSeed.generator(salt: 42)
    let alphabet = Array("abcdefghijklmnopqrstuvwxyzDARKLIGHTSYSTEM 0123é🎉-_")
    var candidates: [Any] = ["", " ", "Dark", "DARK", "light ", " system", "dark\n", "on", "off", "true", "sepia", "0", 1, 0, 2.5, true, [1], ["dark"], Data([0x64])]
    for _ in 0 ..< 150 { candidates.append(String((0 ..< Int.random(in: 0 ... 10, using: &rng)).map { _ in alphabet.randomElement(using: &rng)! })) }
    for candidate in candidates {
        withSuite { defaults in
            let (controller, _) = makeAppearance(defaults, stored: candidate)
            let expected: AppAppearance = (candidate as? String).flatMap { AppAppearance(rawValue: $0) } ?? .system
            #expect(controller.appearance == expected, "clause 4.2: stored \(candidate) expected \(expected), got \(controller.appearance). \(AuditSeed.note)")
        }
    }
}

// clear-clause: view-options#4.2
@Test("view-options#4.2: views reading the choice are told when it changes")
func appearanceIsObservable() {
    withSuite { defaults in
        let (controller, _) = makeAppearance(defaults)
        #expect(observationFires(read: { _ = controller.appearance }, change: { controller.setAppearance(.dark) }), "clause 4.2: menus showing the current choice must be notified")
    }
}

// MARK: - 4.3 At launch

// clear-clause: view-options#4.3
@Test("view-options#4.3: stored \"dark\" is applied at launch")
func appearanceAppliedAtLaunch() {
    withSuite { defaults in
        let (controller, recorder) = makeAppearance(defaults, stored: "dark")
        controller.applyStoredAppearance()
        #expect(recorder.applied.last == .dark, "clause 4.3: expected dark applied, got \(recorder.applied)")
        #expect(recorder.applied.allSatisfy { $0 == .dark }, "clause 4.3: no other appearance may be applied first (the wrong appearance would flash), got \(recorder.applied)")
        #expect(defaults.object(forKey: "AppAppearance") as? String == "dark", "clause 4.2: applying must not change the stored value")
    }
}

// clear-clause: view-options#4.3
@Test("view-options#4.3: each stored choice, a missing value and an unknown value are applied as the right choice")
func appearanceLaunchAllValues() {
    let cases: [(Any?, AppAppearance)] = [("dark", .dark), ("light", .light), ("system", .system), (nil, .system), ("sepia", .system)]
    for (stored, expected) in cases {
        withSuite { defaults in
            let (controller, recorder) = makeAppearance(defaults, stored: stored)
            controller.applyStoredAppearance()
            #expect(!recorder.applied.isEmpty, "clause 4.3: stored \(String(describing: stored)) expected something applied")
            #expect(recorder.applied.allSatisfy { $0 == expected }, "clause 4.3: stored \(String(describing: stored)) expected \(expected) applied, got \(recorder.applied)")
        }
    }
}

// clear-clause: view-options#4.3
@Test("view-options#4.3: the stored choice is applied before any window or the open panel appears", .disabled("BACKLOG: needs a UI scenario test"))
func appearanceBeforeFirstWindow() {
    // Whether applyStoredAppearance() runs before the first window and the open panel is the app's launch order.
    // Scenario: with "AppAppearance" = dark and System Settings light, launch; the first window and the open panel open dark.
}

// MARK: - 4.4 Toolbar menu

// clear-clause: view-options#4.4
@Test("view-options#4.4: On shows the moon, System Default the half-filled circle, Off the sun")
func appearanceSymbols() {
    #expect(AppAppearance.dark.symbol == "moon.fill", "clause 4.4: On expected moon.fill, got \(AppAppearance.dark.symbol)")
    #expect(AppAppearance.system.symbol == "circle.lefthalf.filled", "clause 4.4: System Default expected circle.lefthalf.filled, got \(AppAppearance.system.symbol)")
    #expect(AppAppearance.light.symbol == "sun.max", "clause 4.4: Off expected sun.max, got \(AppAppearance.light.symbol)")
    #expect(Set(AppAppearance.allCases.map(\.symbol)).count == 3, "clause 4.4: the three symbols must differ")
}

// clear-clause: view-options#4.4
@Test("view-options#4.4: the toolbar's Dark Mode menu shows the current choice's icon, the help tag \"Dark Mode: <choice>\" and a check", .disabled("BACKLOG: needs a UI scenario test"))
func darkModeToolbarMenu() {
    // makeDarkModeMenu(appearance:) returns an AnyView and the help string "Dark Mode: System Default" isn't a
    // contract constant (contract gap). Scenario: System Default shows the half-filled circle with help
    // "Dark Mode: System Default" and a check beside System Default; choosing Off shows the sun, help "Dark Mode: Off".
}

// MARK: - 4.5 View menu

// clear-clause: view-options#4.5
@Test("view-options#4.5: the View menu's Dark Mode choices are On, System Default, Off in that order")
func darkModeViewMenuOrder() {
    #expect(AppAppearance.allCases.map(\.title) == ["On", "System Default", "Off"], "clause 4.5: order, got \(AppAppearance.allCases.map(\.title))")
    #expect(AppAppearance.allCases.map(\.id) == [.dark, .system, .light], "clause 4.5: ids, got \(AppAppearance.allCases.map(\.id))")
}

// clear-clause: view-options#4.5
@Test("view-options#4.5: with only the guide open, View ▸ Dark Mode ▸ Off turns the guide light; the current choice is checked", .disabled("BACKLOG: needs a UI scenario test"))
func darkModeViewMenu() {
    // makeDarkModeMenuItems(appearance:) returns an AnyView. Scenario: close every document window, open the guide,
    // View ▸ Dark Mode ▸ Off: the guide turns light and Off is checked; the menu works without a document window.
}
