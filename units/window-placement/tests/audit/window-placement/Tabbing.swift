import AppKit
import Testing
import WindowPlacementContract
import WindowPlacement

// Requirement 6: Tabbing identifier

private let oldKey = DocumentTabbing.showTabBarKeyPrefix + DocumentTabbing.oldSwiftUIIdentifierPrefix + "-x"
private let newKey = "NSWindowTabbingShoudShowTabBarKey-MarkdownStudio.Document"

// clear-clause: window-placement#6.1
@Test("window-placement#6.1: configureTabbing sets the stable tabbing identifier")
func tabbingIdentifier() {
    #expect(DocumentTabbing.identifier == "MarkdownStudio.Document", "clause 6.1: expected MarkdownStudio.Document, got \(DocumentTabbing.identifier)")
    let window = makeWindow()
    window.tabbingIdentifier = "SwiftUI-DocumentGroup-AAA-BBB"
    WindowPlacementUnit.configureTabbing(of: window)
    #expect(window.tabbingIdentifier == "MarkdownStudio.Document",
            "clause 6.1: expected MarkdownStudio.Document, got \(window.tabbingIdentifier)")
}

// clear-clause: window-placement#6.1
@Test("window-placement#6.1: configureTabbing is the same for every window, and repeatable")
func tabbingIdentifierEveryWindow() {
    for _ in 0..<5 {
        let window = makeWindow()
        WindowPlacementUnit.configureTabbing(of: window)
        WindowPlacementUnit.configureTabbing(of: window)
        #expect(window.tabbingIdentifier == "MarkdownStudio.Document", "clause 6.1: got \(window.tabbingIdentifier)")
    }
}

// clear-clause: window-placement#6.2
@Test("window-placement#6.2: constants are AppKit's keys")
func migrationConstants() {
    #expect(DocumentTabbing.migratedKey == "TabBarSettingMigrated", "clause 6.2: got \(DocumentTabbing.migratedKey)")
    #expect(DocumentTabbing.showTabBarKeyPrefix == "NSWindowTabbingShoudShowTabBarKey-", "clause 6.2: got \(DocumentTabbing.showTabBarKeyPrefix)")
    #expect(oldKey == "NSWindowTabbingShoudShowTabBarKey-SwiftUI-DocumentGroup-x", "clause 6.2: got \(oldKey)")
}

// clear-clause: window-placement#6.2
@Test("window-placement#6.2: a shown old tab bar carries over to the new identifier")
func migrateShown() {
    withTempDefaults { defaults in
        defaults.set(true, forKey: oldKey)
        WindowPlacementUnit.migrateTabBarSetting(defaults: defaults)
        #expect(defaults.bool(forKey: newKey), "clause 6.2: expected the new key true")
        #expect(defaults.bool(forKey: "TabBarSettingMigrated"), "clause 6.2: expected migrated true")
        #expect(defaults.bool(forKey: oldKey), "clause 6.2: the old key must not be removed")
    }
}

// clear-clause: window-placement#6.2
@Test("window-placement#6.2: empty defaults set migrated and leave the new key absent")
func migrateEmpty() {
    withTempDefaults { defaults in
        WindowPlacementUnit.migrateTabBarSetting(defaults: defaults)
        #expect(defaults.bool(forKey: "TabBarSettingMigrated"), "clause 6.2: expected migrated true")
        #expect(defaults.object(forKey: newKey) == nil, "clause 6.2: expected the new key absent, got \(String(describing: defaults.object(forKey: newKey)))")
    }
}

// clear-clause: window-placement#6.2
@Test("window-placement#6.2: once migrated, nothing changes")
func migrateOnce() {
    withTempDefaults { defaults in
        defaults.set(true, forKey: "TabBarSettingMigrated")
        defaults.set(true, forKey: oldKey)
        WindowPlacementUnit.migrateTabBarSetting(defaults: defaults)
        #expect(defaults.object(forKey: newKey) == nil, "clause 6.2: expected the new key to stay absent, got \(String(describing: defaults.object(forKey: newKey)))")
        #expect(defaults.bool(forKey: oldKey), "clause 6.2: the old key must stay")
    }
}

// clear-clause: window-placement#6.2
@Test("window-placement#6.2: a hidden (false) old key sets migrated but not the new key")
func migrateHidden() {
    withTempDefaults { defaults in
        defaults.set(false, forKey: oldKey)
        WindowPlacementUnit.migrateTabBarSetting(defaults: defaults)
        #expect(defaults.bool(forKey: "TabBarSettingMigrated"), "clause 6.2: expected migrated true")
        #expect(defaults.object(forKey: newKey) == nil, "clause 6.2: expected the new key absent, got \(String(describing: defaults.object(forKey: newKey)))")
    }
}

// clear-clause: window-placement#6.2
@Test("window-placement#6.2: running the migration twice doesn't redo it, and never hides a shown tab bar or removes a key")
func migrateTwiceKeepsKeys() {
    withTempDefaults { defaults in
        defaults.set(true, forKey: newKey)
        defaults.set(false, forKey: oldKey)
        WindowPlacementUnit.migrateTabBarSetting(defaults: defaults)
        #expect(defaults.bool(forKey: newKey), "clause 6.2: a shown tab bar must stay shown")
        #expect(defaults.object(forKey: oldKey) != nil, "clause 6.2: the old key must not be removed")
        // The user hides the tab bar afterwards (AppKit removes the key); a second run must not bring it back.
        defaults.removeObject(forKey: newKey)
        defaults.set(true, forKey: oldKey)
        WindowPlacementUnit.migrateTabBarSetting(defaults: defaults)
        #expect(defaults.object(forKey: newKey) == nil, "clause 6.2: the migration must not run twice")
    }
}

// clear-clause: window-placement#6.2
@Test("window-placement#6.2: any old key with the prefix that is true carries over; others are untouched (property)")
func migrateProperty() {
    var rng = SeededGenerator()
    let seed = rng.seed
    let suffixes = ["-A", "-B", "-AAA-BBB", "", "-x.y"]
    for _ in 0..<120 {
        var expectedOld: [String: Bool] = [:]
        for suffix in suffixes where Bool.random(using: &rng) {
            expectedOld[DocumentTabbing.showTabBarKeyPrefix + DocumentTabbing.oldSwiftUIIdentifierPrefix + suffix] = Bool.random(using: &rng)
        }
        let unrelatedKey = DocumentTabbing.showTabBarKeyPrefix + "Other"
        let unrelatedTrue = Bool.random(using: &rng)
        let alreadyMigrated = Bool.random(using: &rng)
        withTempDefaults { defaults in
            for (key, value) in expectedOld { defaults.set(value, forKey: key) }
            defaults.set(unrelatedTrue, forKey: unrelatedKey)
            if alreadyMigrated { defaults.set(true, forKey: "TabBarSettingMigrated") }
            WindowPlacementUnit.migrateTabBarSetting(defaults: defaults)
            let anyTrue = expectedOld.values.contains(true)
            let shouldSet = !alreadyMigrated && anyTrue
            #expect(defaults.bool(forKey: newKey) == shouldSet,
                    "clause 6.2: old keys \(expectedOld), migrated before \(alreadyMigrated): expected new key \(shouldSet), got \(defaults.bool(forKey: newKey)) (CLEAR_SEED=\(seed))")
            if !shouldSet {
                #expect(defaults.object(forKey: newKey) == nil, "clause 6.2: expected the new key absent (CLEAR_SEED=\(seed))")
            }
            #expect(defaults.bool(forKey: "TabBarSettingMigrated"), "clause 6.2: expected migrated true (CLEAR_SEED=\(seed))")
            for (key, value) in expectedOld {
                #expect(defaults.object(forKey: key) != nil && defaults.bool(forKey: key) == value, "clause 6.2: old key \(key) must be unchanged (CLEAR_SEED=\(seed))")
            }
            #expect(defaults.bool(forKey: unrelatedKey) == unrelatedTrue, "clause 6.2: unrelated key changed (CLEAR_SEED=\(seed))")
        }
    }
}
