import Testing
import Foundation
import FilePathDisplayContract
import FilePathDisplay

// MARK: - 3.1 The settings

// clear-clause: file-path-display#3.1
@Test("file-path-display#3.1: the keys and defaults")
func settingsKeysAndDefaults() {
    #expect(FilePathDisplaySettings.showPathKey == "ShowFilePathInTitle", "clause 3.1: key, got \(FilePathDisplaySettings.showPathKey)")
    #expect(FilePathDisplaySettings.showStatusBarKey == "ShowStatusBar", "clause 4.3: key, got \(FilePathDisplaySettings.showStatusBarKey)")
    #expect(FilePathDisplaySettings.showPathDefault == true, "clause 3.1: default expected on")
    #expect(FilePathDisplaySettings.showStatusBarDefault == true, "clause 4.3: default expected on")
}

// clear-clause: file-path-display#3.1
@Test("file-path-display#3.1: \"ShowFilePathInTitle\" missing is on; set false is off")
func showsPathDefaultAndOff() {
    withSuite { defaults in
        let settings = Unit.makeSettings(defaults: defaults)
        #expect(settings.showsPath, "clause 3.1: missing expected on")
        settings.showsPath = false
        #expect(!settings.showsPath, "clause 3.1: expected off after setting false")
        #expect(defaults.object(forKey: "ShowFilePathInTitle") as? Bool == false, "clause 3.1: expected Bool false stored, got \(String(describing: defaults.object(forKey: "ShowFilePathInTitle")))")
    }
}

// clear-clause: file-path-display#3.1
@Test("file-path-display#3.1: the setting is remembered at relaunch, on or off")
func showsPathRemembered() {
    withSuite { defaults in
        Unit.makeSettings(defaults: defaults).showsPath = false
        #expect(!Unit.makeSettings(defaults: defaults).showsPath, "clause 3.1: expected off after relaunch")
        Unit.makeSettings(defaults: defaults).showsPath = true
        #expect(Unit.makeSettings(defaults: defaults).showsPath, "clause 3.1: expected on after relaunch")
        #expect(defaults.object(forKey: "ShowFilePathInTitle") as? Bool == true, "clause 3.1: expected Bool true stored")
    }
    withSuite { defaults in
        defaults.set(false, forKey: "ShowFilePathInTitle")
        #expect(!Unit.makeSettings(defaults: defaults).showsPath, "clause 3.1: a stored false expected off")
        defaults.set(true, forKey: "ShowFilePathInTitle")
        #expect(Unit.makeSettings(defaults: defaults).showsPath, "clause 3.1: a stored true expected on")
    }
}

// clear-clause: file-path-display#3.1
@Test("file-path-display#3.1: the two settings are independent and views are told when they change")
func settingsIndependentAndObservable() {
    withSuite { defaults in
        let settings = Unit.makeSettings(defaults: defaults)
        settings.showsPath = false
        #expect(settings.showsStatusBar, "clause 3.1: turning off the path must not hide the status bar")
        settings.showsPath = true
        settings.showsStatusBar = false
        #expect(settings.showsPath, "clause 4.3: hiding the status bar must not turn off the path")
        #expect(observationFires(read: { _ = settings.showsPath }, change: { settings.showsPath = false }), "clause 3.1: views reading showsPath must be notified")
        #expect(observationFires(read: { _ = settings.showsStatusBar }, change: { settings.showsStatusBar = true }), "clause 4.3: views reading showsStatusBar must be notified")
    }
}

// clear-clause: file-path-display#3.1
@Test("file-path-display#3.1: the setting applies to every window", .disabled("BACKLOG: needs a UI scenario test"))
func settingAppliesToEveryWindow() {
    // Scenario: two windows with files; View ▸ Show File Path in Title off: both show file names only; relaunch: still off.
}

// MARK: - 3.2 Toolbar button

// clear-clause: file-path-display#3.2
@Test("file-path-display#3.2: the button's symbol and help tags")
func showPathButtonTexts() {
    #expect(FilePathDisplayText.showPathButtonSymbol == "arrow.turn.down.right", "clause 3.2: symbol, got \(FilePathDisplayText.showPathButtonSymbol)")
    #expect(FilePathDisplayText.showPathButtonTitle == "Show File Path", "clause 3.2: title, got \(FilePathDisplayText.showPathButtonTitle)")
    #expect(FilePathDisplayText.showPathButtonHelpWhenShown == "Hide the file's folder path in the title and tabs", "clause 3.2: help while on, got \(FilePathDisplayText.showPathButtonHelpWhenShown)")
    #expect(FilePathDisplayText.showPathButtonHelpWhenHidden == "Show the file's folder path in the title and tabs", "clause 3.2: help while off, got \(FilePathDisplayText.showPathButtonHelpWhenHidden)")
}

// clear-clause: file-path-display#3.2
@Test("file-path-display#3.2: the toolbar toggle is highlighted while on and toggles the setting", .disabled("BACKLOG: needs a UI scenario test"))
func showPathButtonBehaviour() {
    // makeShowPathButton(settings:) returns an AnyView. Scenario: clicking it while on turns the setting off, the button
    // unhighlighted, titles show file names, help reads "Show the file's folder path in the title and tabs".
}

// MARK: - 3.3 View menu

// clear-clause: file-path-display#3.3
@Test("file-path-display#3.3: the View menu item is named \"Show File Path in Title\"")
func showPathMenuTitle() {
    #expect(FilePathDisplayText.showPathMenuItem == "Show File Path in Title", "clause 3.3: title, got \(FilePathDisplayText.showPathMenuItem)")
}

// clear-clause: file-path-display#3.3
@Test("file-path-display#3.3: the item is checked while the setting is on, toggles it, and has no shortcut", .disabled("BACKLOG: needs a UI scenario test"))
func showPathMenuBehaviour() {
    // makeMenuItems(settings:) returns an AnyView. Scenario: with the setting on, View ▸ Show File Path in Title turns it
    // off and the item is unchecked; it has no key equivalent.
}
