import Testing
import Foundation
import FilePathDisplayContract
import FilePathDisplay

// MARK: - 4.1 Status bar text

// clear-clause: file-path-display#4.1
@Test("file-path-display#4.1: /Users/sam/Notes/a.md with home /Users/sam is ~/Notes/a.md")
func statusBarTextExample() {
    let actual = Unit.statusBarText(for: fileURL("/Users/sam/Notes/a.md"), homeDirectory: "/Users/sam")
    #expect(actual == "~/Notes/a.md", "clause 4.1: expected ~/Notes/a.md, got \(actual)")
}

// clear-clause: file-path-display#4.1
@Test("file-path-display#4.1: a document with no file reads \"Not saved yet\"")
func statusBarTextNotSaved() {
    #expect(FilePathDisplayText.notSavedYet == "Not saved yet", "clause 4.1: constant, got \(FilePathDisplayText.notSavedYet)")
    let actual = Unit.statusBarText(for: nil, homeDirectory: "/Users/sam")
    #expect(actual == "Not saved yet", "clause 4.1: expected Not saved yet, got \(actual)")
}

// clear-clause: file-path-display#4.1
@Test("file-path-display#4.1: the whole display path is shown, never shortened from the front")
func statusBarTextNotShortened() {
    let long = "/Users/sam/" + (0 ..< 20).map { "folder-number-\($0)" }.joined(separator: "/") + "/a-rather-long-file-name.markdown"
    let actual = Unit.statusBarText(for: fileURL(long), homeDirectory: "/Users/sam")
    #expect(actual == "~" + long.dropFirst("/Users/sam".count), "clause 4.1: expected the whole path, got \(actual)")
    #expect(!actual.hasPrefix(FilePathDisplayText.ellipsisPrefix), "clause 4.1: must not start with …/, got \(actual)")
    #expect(FilePathDisplayText.ellipsisPrefix == "…/", "clause 2.1: prefix constant, got \(FilePathDisplayText.ellipsisPrefix)")
    #expect(FilePathDisplayText.statusBarSymbol == "folder", "clause 4.1: symbol, got \(FilePathDisplayText.statusBarSymbol)")
}

// clear-clause: file-path-display#4.1
@Test("file-path-display#4.1: property: the status bar text is the display path of a file, \"Not saved yet\" for none")
func statusBarTextProperty() {
    var rng = AuditSeed.generator(salt: 41)
    for iteration in 0 ..< 200 {
        let home = PathGenerator.homes.randomElement(using: &rng)!
        let url = fileURL(PathGenerator.path(&rng, home: home))
        let text = Unit.statusBarText(for: url, homeDirectory: home)
        let expected = PathOracle.displayPath(url.path, home: home)
        #expect(text == expected, "clause 4.1: iteration \(iteration): expected \(expected), got \(text). \(AuditSeed.note)")
        #expect(text == Unit.displayPath(of: url, homeDirectory: home), "clause 4.1: iteration \(iteration): must equal the display path. \(AuditSeed.note)")
        #expect(Unit.statusBarText(for: nil, homeDirectory: home) == "Not saved yet", "clause 4.1: iteration \(iteration): nil expected Not saved yet. \(AuditSeed.note)")
    }
}

// clear-clause: file-path-display#4.1
@Test("file-path-display#4.1: the status bar is 28 points high, with a folder symbol and selectable text, cut in the middle, with the whole text as its help tag", .disabled("BACKLOG: needs a UI scenario test"))
func statusBarLayout() {
    // makeStatusBar(fileURL:accessory:) returns an AnyView. Scenario: a long path in a narrow window is cut in the middle
    // ("~/Pro…/todo.md"), the help tag shows the whole path, the text can be selected and copied, a folder symbol leads,
    // and the bar runs along the bottom of each document window while shown.
}

// MARK: - 4.2 Accessory

// clear-clause: file-path-display#4.2
@Test("file-path-display#4.2: the accessory (the Revert menu) is at the status bar's right end, the path on the left", .disabled("BACKLOG: needs a UI scenario test"))
func statusBarAccessory() {
    // Scenario: a changed document shows "~/Notes/a.md" on the left and the Revert menu on the right; with a very long
    // path the accessory stays visible and the path is shortened, never the other way round.
}

// MARK: - 4.3 Show Status Bar

// clear-clause: file-path-display#4.3
@Test("file-path-display#4.3: the item is \"Show Status Bar\" with key /, stored as \"ShowStatusBar\", on unless turned off")
func showStatusBarSetting() {
    #expect(FilePathDisplayText.showStatusBarMenuItem == "Show Status Bar", "clause 4.3: title, got \(FilePathDisplayText.showStatusBarMenuItem)")
    #expect(FilePathDisplayText.showStatusBarKey == "/", "clause 4.3: key, got \(FilePathDisplayText.showStatusBarKey)")
    withSuite { defaults in
        let settings = Unit.makeSettings(defaults: defaults)
        #expect(settings.showsStatusBar, "clause 4.3: missing expected on")
        settings.showsStatusBar = false
        #expect(!settings.showsStatusBar, "clause 4.3: expected off")
        #expect(defaults.object(forKey: "ShowStatusBar") as? Bool == false, "clause 4.3: expected Bool false stored, got \(String(describing: defaults.object(forKey: "ShowStatusBar")))")
        let relaunched = Unit.makeSettings(defaults: defaults)
        #expect(!relaunched.showsStatusBar, "clause 4.3: expected still hidden after relaunch")
        relaunched.showsStatusBar = true
        #expect(Unit.makeSettings(defaults: defaults).showsStatusBar, "clause 4.3: expected shown again after relaunch")
        #expect(defaults.object(forKey: "ShowStatusBar") as? Bool == true, "clause 4.3: expected Bool true stored")
    }
}

// clear-clause: file-path-display#4.3
@Test("file-path-display#4.3: ⌘/ with two windows open hides the status bar in both", .disabled("BACKLOG: needs a UI scenario test"))
func showStatusBarEveryWindow() {
    // makeMenuItems(settings:) returns an AnyView. Scenario: two windows; ⌘/ hides both status bars, not just the front
    // window's; relaunch: still hidden; the item is checked while the bar is shown.
}

// MARK: - 4.4 Following the file

// clear-clause: file-path-display#4.4
@Test("file-path-display#4.4: an untitled document saved as ~/a.md changes from \"Not saved yet\" to ~/a.md; a rename shows the new path")
func statusBarTextFollowsFile() {
    let home = "/Users/sam"
    #expect(Unit.statusBarText(for: nil, homeDirectory: home) == "Not saved yet", "clause 4.4: untitled expected Not saved yet")
    let saved = Unit.statusBarText(for: fileURL("/Users/sam/a.md"), homeDirectory: home)
    #expect(saved == "~/a.md", "clause 4.4: expected ~/a.md after saving, got \(saved)")
    let moved = Unit.statusBarText(for: fileURL("/Users/sam/Archive/b.md"), homeDirectory: home)
    #expect(moved == "~/Archive/b.md", "clause 4.4: expected ~/Archive/b.md after a move and rename, got \(moved)")
    #expect(Unit.statusBarText(for: fileURL("/Users/sam/a.md"), homeDirectory: home) == "~/a.md", "clause 4.4: the old path must not stick")
}

// clear-clause: file-path-display#4.4
@Test("file-path-display#4.4: a status bar already on screen shows the new path when the file is saved, renamed or moved", .disabled("BACKLOG: needs a UI scenario test"))
func statusBarUpdatesLive() {
    // makeStatusBar(fileURL:accessory:) returns an AnyView. Scenario: save an untitled document as ~/a.md; "Not saved yet"
    // becomes "~/a.md" in the visible status bar; rename it in Finder; the bar shows the new name.
}
