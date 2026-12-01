import Testing
import Foundation
import FilePathDisplayContract
import FilePathDisplay

// MARK: - 1.1 The display path

// clear-clause: file-path-display#1.1
@Test("file-path-display#1.1: home /Users/sam, /Users/sam/Notes/a.md is ~/Notes/a.md")
func displayPathInsideHome() {
    let actual = Unit.displayPath(of: fileURL("/Users/sam/Notes/a.md"), homeDirectory: "/Users/sam")
    #expect(actual == "~/Notes/a.md", "clause 1.1: expected ~/Notes/a.md, got \(actual)")
}

// clear-clause: file-path-display#1.1
@Test("file-path-display#1.1: a folder that merely starts with the home folder's name is not abbreviated")
func displayPathSimilarFolder() {
    let actual = Unit.displayPath(of: fileURL("/Users/samantha/a.md"), homeDirectory: "/Users/sam")
    #expect(actual == "/Users/samantha/a.md", "clause 1.1: expected /Users/samantha/a.md, got \(actual)")
    let sibling = Unit.displayPath(of: fileURL("/Users/sam2/Notes/a.md"), homeDirectory: "/Users/sam")
    #expect(sibling == "/Users/sam2/Notes/a.md", "clause 1.1: expected /Users/sam2/Notes/a.md, got \(sibling)")
    let dash = Unit.displayPath(of: fileURL("/Users/sam-old/a.md"), homeDirectory: "/Users/sam")
    #expect(dash == "/Users/sam-old/a.md", "clause 1.1: expected /Users/sam-old/a.md, got \(dash)")
}

// clear-clause: file-path-display#1.1
@Test("file-path-display#1.1: a file outside the home folder keeps its whole path")
func displayPathOutsideHome() {
    #expect(Unit.displayPath(of: fileURL("/Volumes/Disk/a.md"), homeDirectory: "/Users/sam") == "/Volumes/Disk/a.md", "clause 1.1: expected /Volumes/Disk/a.md, got \(Unit.displayPath(of: fileURL("/Volumes/Disk/a.md"), homeDirectory: "/Users/sam"))")
    // The home folder's name appearing later in the path is not the home folder.
    let inner = Unit.displayPath(of: fileURL("/Volumes/Disk/Users/sam/a.md"), homeDirectory: "/Users/sam")
    #expect(inner == "/Volumes/Disk/Users/sam/a.md", "clause 1.1: expected the whole path, got \(inner)")
}

// clear-clause: file-path-display#1.1
@Test("file-path-display#1.1: the sandbox container's path is not abbreviated; only the real home given is")
func displayPathIgnoresSandboxHome() {
    let container = NSHomeDirectory()
    let realHome = "/Users/zz-audit-real-home"
    let inContainer = container + "/Documents/a.md"
    #expect(Unit.displayPath(of: fileURL(inContainer), homeDirectory: realHome) == inContainer, "clause 1.1: the process's own home \(container) must not be abbreviated when the real home is \(realHome); got \(Unit.displayPath(of: fileURL(inContainer), homeDirectory: realHome))")
    let containerPath = "/Users/sam/Library/Containers/com.example.app/Data/Documents/a.md"
    #expect(Unit.displayPath(of: fileURL(containerPath), homeDirectory: "/Users/sam") == "~/Library/Containers/com.example.app/Data/Documents/a.md", "clause 1.1: a path inside the real home keeps everything after ~")
}

// clear-clause: file-path-display#1.1
@Test("file-path-display#1.1: property: inside the home folder the path starts ~, outside it is unchanged")
func displayPathProperty() {
    var rng = AuditSeed.generator(salt: 11)
    for iteration in 0 ..< 300 {
        let home = PathGenerator.homes.randomElement(using: &rng)!
        let path = PathGenerator.path(&rng, home: home)
        let url = fileURL(path)
        let expected = PathOracle.displayPath(url.path, home: home)
        let actual = Unit.displayPath(of: url, homeDirectory: home)
        #expect(actual == expected, "clause 1.1: iteration \(iteration): home \(home), path \(url.path): expected \(expected), got \(actual). \(AuditSeed.note)")
        if !url.path.hasPrefix(home + "/") {
            #expect(actual == url.path, "clause 1.1: iteration \(iteration): outside the home folder expected unchanged \(url.path), got \(actual). \(AuditSeed.note)")
        } else {
            #expect(actual.hasPrefix("~/") && actual.count < url.path.count, "clause 1.1: iteration \(iteration): inside the home folder expected a ~/ path, got \(actual). \(AuditSeed.note)")
        }
    }
}

// MARK: - 2.1 Fitting the title

// clear-clause: file-path-display#2.1
@Test("file-path-display#2.1: ~/Projects/Notes/todo.md at width 30 is the whole path")
func fitWholePath() {
    let actual = fit("/Users/sam/Projects/Notes/todo.md", width: 30)
    #expect(actual == "~/Projects/Notes/todo.md", "clause 2.1: expected the whole path, got \(actual)")
}

// clear-clause: file-path-display#2.1
@Test("file-path-display#2.1: the same path at width 20 is …/Notes/todo.md, at 12 …/todo.md, at 5 todo.md")
func fitShortenedExamples() {
    #expect(fit("/Users/sam/Projects/Notes/todo.md", width: 20) == "…/Notes/todo.md", "clause 2.1: width 20 expected …/Notes/todo.md, got \(fit("/Users/sam/Projects/Notes/todo.md", width: 20))")
    #expect(fit("/Users/sam/Projects/Notes/todo.md", width: 12) == "…/todo.md", "clause 2.1: width 12 expected …/todo.md, got \(fit("/Users/sam/Projects/Notes/todo.md", width: 12))")
    #expect(fit("/Users/sam/Projects/Notes/todo.md", width: 5) == "todo.md", "clause 2.1: width 5 expected todo.md, got \(fit("/Users/sam/Projects/Notes/todo.md", width: 5))")
}

// clear-clause: file-path-display#2.1
@Test("file-path-display#2.1: /Volumes/Disk/a.md at width 10 is …/a.md")
func fitVolumesExample() {
    let actual = fit("/Volumes/Disk/a.md", width: 10)
    #expect(actual == "…/a.md", "clause 2.1: expected …/a.md, got \(actual)")
}

// clear-clause: file-path-display#2.1
@Test("file-path-display#2.1: boundaries: a title exactly as wide as the room fits, one less does not")
func fitBoundaries() {
    let path = "/Users/sam/Projects/Notes/todo.md"   // whole: 24, …/Notes/todo.md: 15, …/todo.md: 9, todo.md: 7
    let cases: [(Double, String)] = [
        (1000, "~/Projects/Notes/todo.md"), (24, "~/Projects/Notes/todo.md"), (23, "…/Notes/todo.md"), (16, "…/Notes/todo.md"),
        (15, "…/Notes/todo.md"), (14, "…/todo.md"), (10, "…/todo.md"), (9, "…/todo.md"), (8, "todo.md"), (7, "todo.md"),
        (6, "todo.md"), (1, "todo.md"), (0, "todo.md"), (-5, "todo.md"),
    ]
    for (width, expected) in cases {
        let actual = fit(path, width: width)
        #expect(actual == expected, "clause 2.1: width \(width) expected \(expected), got \(actual)")
    }
    #expect(fit("/Volumes/Disk/a.md", width: 18) == "/Volumes/Disk/a.md", "clause 2.1: width 18 expected the whole path")
    #expect(fit("/Volumes/Disk/a.md", width: 17) == "…/Disk/a.md", "clause 2.1: width 17 expected …/Disk/a.md, got \(fit("/Volumes/Disk/a.md", width: 17))")
    #expect(fit("/Volumes/Disk/a.md", width: 11) == "…/Disk/a.md", "clause 2.1: width 11 expected …/Disk/a.md, got \(fit("/Volumes/Disk/a.md", width: 11))")
    #expect(fit("/Volumes/Disk/a.md", width: 6) == "…/a.md", "clause 2.1: width 6 expected …/a.md, got \(fit("/Volumes/Disk/a.md", width: 6))")
    #expect(fit("/Volumes/Disk/a.md", width: 5) == "a.md", "clause 2.1: width 5 expected a.md, got \(fit("/Volumes/Disk/a.md", width: 5))")
}

// clear-clause: file-path-display#2.1
@Test("file-path-display#2.1: a file at the top level, or directly in home, still gives its name when nothing fits")
func fitShallowPaths() {
    #expect(fit("/a.md", width: 100) == "/a.md", "clause 2.1: expected the whole path, got \(fit("/a.md", width: 100))")
    #expect(fit("/a.md", width: 0) == "a.md", "clause 2.1: expected a.md, got \(fit("/a.md", width: 0))")
    #expect(fit("/Users/sam/a.md", width: 100) == "~/a.md", "clause 2.1: expected ~/a.md, got \(fit("/Users/sam/a.md", width: 100))")
    #expect(fit("/Users/sam/a.md", width: 3) == "a.md", "clause 2.1: expected a.md, got \(fit("/Users/sam/a.md", width: 3))")
}

// clear-clause: file-path-display#2.1
@Test("file-path-display#2.1: a folder name is never cut in part and the file name is never dropped")
func fitNeverCutsNames() {
    var rng = AuditSeed.generator(salt: 21)
    for iteration in 0 ..< 300 {
        let home = PathGenerator.homes.randomElement(using: &rng)!
        let path = PathGenerator.path(&rng, home: home)
        let url = fileURL(path)
        let width = Double(Int.random(in: -2 ... 80, using: &rng))
        let actual = Unit.fittingTitle(for: url, width: width, homeDirectory: home, measure: characterMeasure)
        let whole = Unit.displayPath(of: url, homeDirectory: home)
        #expect(actual.hasSuffix(url.lastPathComponent), "clause 2.1: iteration \(iteration): \(actual.debugDescription) lost the file name of \(url.path). \(AuditSeed.note)")
        if actual != whole && actual != url.lastPathComponent {
            #expect(actual.hasPrefix("…/"), "clause 2.1: iteration \(iteration): a shortened title starts with …/, got \(actual). \(AuditSeed.note)")
            let tail = String(actual.dropFirst(2))
            #expect(whole.hasSuffix("/" + tail), "clause 2.1: iteration \(iteration): \(tail) must be whole trailing names of \(whole). \(AuditSeed.note)")
        }
    }
}

// clear-clause: file-path-display#2.1
@Test("file-path-display#2.1: property: the title is the longest form that fits, measured with the measure given")
func fitProperty() {
    var rng = AuditSeed.generator(salt: 22)
    for iteration in 0 ..< 400 {
        let home = PathGenerator.homes.randomElement(using: &rng)!
        let url = fileURL(PathGenerator.path(&rng, home: home))
        let useWeighted = Bool.random(using: &rng)
        let measure = useWeighted ? weightedMeasure : characterMeasure
        let width = Double(Int.random(in: -1 ... 120, using: &rng))
        let expected = PathOracle.fittingTitle(url.path, width: width, home: home, measure: measure)
        let actual = Unit.fittingTitle(for: url, width: width, homeDirectory: home, measure: measure)
        #expect(actual == expected, "clause 2.1: iteration \(iteration): \(url.path), width \(width), \(useWeighted ? "weighted" : "character") measure: expected \(expected), got \(actual). \(AuditSeed.note)")
        if actual != url.lastPathComponent {
            #expect(measure(actual) <= width, "clause 2.1: iteration \(iteration): \(actual) is wider than \(width). \(AuditSeed.note)")
        }
    }
}

// clear-clause: file-path-display#2.1
@Test("file-path-display#2.1: fuzz: odd names (very long, accents, emoji, dots, spaces) never crash")
func fitFuzz() {
    var rng = AuditSeed.generator(salt: 23)
    let alphabet = Array("abc XYZ.é日🎉-_~")
    for iteration in 0 ..< 300 {
        var parts: [String] = []
        for _ in 0 ..< Int.random(in: 1 ... 8, using: &rng) {
            parts.append(String((0 ..< Int.random(in: 1 ... 40, using: &rng)).map { _ in alphabet.randomElement(using: &rng)! }))
        }
        let url = URL(fileURLWithPath: "/" + parts.joined(separator: "/"))
        let width = Double.random(in: -10 ... 300, using: &rng)
        let title = Unit.fittingTitle(for: url, width: width, homeDirectory: "/Users/sam", measure: characterMeasure)
        #expect(title.hasSuffix(url.lastPathComponent), "clause 2.1: iteration \(iteration): \(title.debugDescription) lost the file name of \(url.path). \(AuditSeed.note)")
        _ = Unit.statusBarText(for: url, homeDirectory: "/Users/sam")
    }
}

// MARK: - 2.2 Tabs

// clear-clause: file-path-display#2.2
@Test("file-path-display#2.2: tabTitleWidth(900, 3) is 236 and (900, 1) is 836")
func tabTitleWidthExamples() {
    #expect(Unit.tabTitleWidth(tabBarWidth: 900, tabCount: 3) == 236, "clause 2.2: expected 236, got \(Unit.tabTitleWidth(tabBarWidth: 900, tabCount: 3))")
    #expect(Unit.tabTitleWidth(tabBarWidth: 900, tabCount: 1) == 836, "clause 2.2: expected 836, got \(Unit.tabTitleWidth(tabBarWidth: 900, tabCount: 1))")
    #expect(FilePathTabLayout.tabTitleInset == 64, "clause 2.2: inset expected 64, got \(FilePathTabLayout.tabTitleInset)")
}

// clear-clause: file-path-display#2.2
@Test("file-path-display#2.2: a tab's room is an equal share of the tab bar less 64, not the window's width")
func tabTitleWidthIsShare() {
    for (bar, count, expected) in [(900.0, 2, 386.0), (1000.0, 4, 186.0), (640.0, 5, 64.0), (1200.0, 1, 1136.0), (1000.0, 8, 61.0)] {
        let actual = Unit.tabTitleWidth(tabBarWidth: bar, tabCount: count)
        #expect(actual == expected, "clause 2.2: bar \(bar), \(count) tabs expected \(expected), got \(actual)")
    }
    // Adding a tab shrinks every tab's room.
    #expect(Unit.tabTitleWidth(tabBarWidth: 900, tabCount: 2) < Unit.tabTitleWidth(tabBarWidth: 900, tabCount: 1), "clause 2.2: a second tab must shorten the first tab's room")
}

// clear-clause: file-path-display#2.2
@Test("file-path-display#2.2: property: tabTitleWidth is bar / count - 64")
func tabTitleWidthProperty() {
    var rng = AuditSeed.generator(salt: 24)
    for iteration in 0 ..< 200 {
        let bar = Double(Int.random(in: 300 ... 4000, using: &rng))
        let count = Int.random(in: 1 ... 12, using: &rng)
        let expected = bar / Double(count) - 64
        let actual = Unit.tabTitleWidth(tabBarWidth: bar, tabCount: count)
        #expect(abs(actual - expected) < 1e-9, "clause 2.2: iteration \(iteration): bar \(bar), \(count) tabs expected \(expected), got \(actual). \(AuditSeed.note)")
    }
}

// clear-clause: file-path-display#2.2
@Test("file-path-display#2.2: the tab's title is fitted by the same rule in the system font", .disabled("BACKLOG: needs a UI scenario test"))
func tabTitleFitted() {
    // Scenario: two tabs in a 900-point tab bar; each tab's title is the longest form of the path that fits 386 points in the
    // system font. The width is tabTitleWidth (tested above), the rule is fittingTitle (2.1), but applying them to the tab's
    // title needs the running window.
}

// MARK: - 2.3 Window title width

// clear-clause: file-path-display#2.3
@Test("file-path-display#2.3: a narrow window shows …/todo.md where a wide one shows ~/Projects/Notes/todo.md")
func narrowAndWideTitle() {
    #expect(fit("/Users/sam/Projects/Notes/todo.md", width: 9) == "…/todo.md", "clause 2.3: narrow expected …/todo.md, got \(fit("/Users/sam/Projects/Notes/todo.md", width: 9))")
    #expect(fit("/Users/sam/Projects/Notes/todo.md", width: 400) == "~/Projects/Notes/todo.md", "clause 2.3: wide expected the whole path, got \(fit("/Users/sam/Projects/Notes/todo.md", width: 400))")
}

// clear-clause: file-path-display#2.3
@Test("file-path-display#2.3: the title is fitted in the title bar's font to the title area less 70 points (at least 80), or 40% of the window", .disabled("BACKLOG: needs a UI scenario test"))
func windowTitleWidth() {
    // The room calculation (title area width less the document icon and menu, 70 points, at least 80; else 40% of the
    // window's width) happens inside the title updater, which the contract exposes only as an AnyView (contract gap: no
    // function for the title's room). Scenario: a window whose title area is 300 points wide fits the title to 230 points;
    // a title area of 120 fits to 80; with no title area, 40% of a 1000-point window is 400.
}

// MARK: - 2.4 to 2.6 Title behaviour in windows

// clear-clause: file-path-display#2.4
@Test("file-path-display#2.4: the title and tab are fitted again on resize, tab count, file or setting changes, and put back after a save", .disabled("BACKLOG: needs a UI scenario test"))
func refitOnChanges() {
    // Scenario: resize the window narrower; the title shortens. A second tab joins; the first tab's title shortens to
    // half the tab bar. Save, rename or move the file; the title shows the new path. Turn Show File Path off and on.
    // ⌘S: the title still shows the path, not just the file name (the document system's title reset is undone).
}

// clear-clause: file-path-display#2.5
@Test("file-path-display#2.5: with Show File Path off the window and tab are titled with the file name alone", .disabled("BACKLOG: needs a UI scenario test"))
func titleWithPathOff() {
    // makeTitleUpdater(fileURL:showsPath:) returns an AnyView and writes to an NSWindow, so the title it sets is not
    // observable through the contract. Scenario: ~/Projects/Notes/todo.md with the setting off shows "todo.md" in the
    // title and the tab, with no folder at any width.
}

// clear-clause: file-path-display#2.6
@Test("file-path-display#2.6: a document with no file keeps the document system's title (Untitled, Untitled 2)", .disabled("BACKLOG: needs a UI scenario test"))
func untitledKeepsSystemTitle() {
    // Scenario: File ▸ New shows "Untitled", a second one "Untitled 2"; never "Not saved yet" or a path, with the
    // setting on or off, until the document is saved.
}
