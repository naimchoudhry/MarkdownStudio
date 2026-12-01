import Foundation
import Testing
import HelpContract
import Help

// Requirement 1: The Help menu

// clear-clause: help#1.1
@Test("help#1.1: Help menu items, in order, with ⌘? only on the guide")
func menuItems() {
    #expect(HelpMenuItem.allCases.map(\.title) == ["Markdown Studio Guide", "Markdown Syntax Reference", "Keyboard Shortcuts", "Version History"],
            "clause 1.1: got \(HelpMenuItem.allCases.map(\.title))")
    #expect(HelpMenuItem.allCases.map(\.keyEquivalent) == ["?", nil, nil, nil], "clause 1.1: got \(HelpMenuItem.allCases.map(\.keyEquivalent))")
}

// clear-clause: help#1.1
@Test("help#1.1: the Help menu replaces the standard one, with a divider before Version History", .disabled("BACKLOG: needs a UI scenario test"))
func menuStructure() {
    // Scenario: open the Help menu -> Markdown Studio Guide (⌘?), Markdown Syntax Reference, Keyboard Shortcuts,
    // a divider, Version History; no standard "Markdown Studio Help" item.
}

// clear-clause: help#1.2
@Test("help#1.2: the guide items select the welcome, syntax and shortcuts sections; Version History selects none")
func menuSections() {
    #expect(HelpMenuItem.guide.sectionID == "welcome", "clause 1.2: got \(String(describing: HelpMenuItem.guide.sectionID))")
    #expect(HelpMenuItem.syntaxReference.sectionID == "syntax", "clause 1.2: got \(String(describing: HelpMenuItem.syntaxReference.sectionID))")
    #expect(HelpMenuItem.keyboardShortcuts.sectionID == "shortcuts", "clause 1.2: got \(String(describing: HelpMenuItem.keyboardShortcuts.sectionID))")
    #expect(HelpMenuItem.versionHistory.sectionID == nil, "clause 1.2: expected nil for Version History")
    #expect(GuideSectionID.welcome == "welcome" && GuideSectionID.syntax == "syntax" && GuideSectionID.shortcuts == "shortcuts" && GuideSectionID.findReplace == "find-replace",
            "clause 1.2: section id constants differ")
    for item in HelpMenuItem.allCases {
        guard let id = item.sectionID else { continue }
        #expect(HelpUnit.guideSection(id: id) != nil, "clause 1.2: \(item) names section \(id), which doesn't exist in the guide")
    }
}

// clear-clause: help#1.2
@Test("help#1.2: choosing a guide item selects its section and opens or fronts the one guide window", .disabled("BACKLOG: needs a UI scenario test"))
func menuOpensGuide() {
    // Scenario: guide open at "Links", choose Keyboard Shortcuts -> the same window, now showing Keyboard Shortcuts;
    // never a second guide window. makeHelpMenuItems(openWindow:) is called with "guide".
}

// clear-clause: help#1.3
@Test("help#1.3: Version History is chosen from the menu, once, in a single window", .disabled("BACKLOG: needs a UI scenario test"))
func menuOpensVersionHistory() {
    // Scenario: choose Version History twice -> one Version History window, brought to the front;
    // makeHelpMenuItems(openWindow:) is called with "version-history".
}

// Requirement 2: The guide window

// clear-clause: help#2.1
@Test("help#2.1: guide window id, title and size")
func guideWindowConstants() {
    #expect(HelpWindows.guideWindowID == "guide", "clause 2.1: got \(HelpWindows.guideWindowID)")
    #expect(HelpWindows.guideWindowTitle == "Markdown Studio Guide", "clause 2.1: got \(HelpWindows.guideWindowTitle)")
    #expect(HelpWindows.guideDefaultWidth == 960, "clause 2.1: got \(HelpWindows.guideDefaultWidth)")
    #expect(HelpWindows.guideDefaultHeight == 700, "clause 2.1: got \(HelpWindows.guideDefaultHeight)")
}

// clear-clause: help#2.1
@Test("help#2.1: a single guide window with a sidebar at least 200 points wide, ideally 240", .disabled("BACKLOG: needs a UI scenario test"))
func guideWindowScenario() {
    // Scenario: the guide opens at 960 x 700 with a sidebar (min 200, ideal 240) and the section beside it;
    // opening it again never creates a second window.
}

// clear-clause: help#2.2
@Test("help#2.2: chapters are titled, in order, and the first group starts with Welcome")
func sidebarModel() {
    let chapters = HelpUnit.guideChapters
    #expect(chapters.map(\.title) == ["Using Markdown Studio", "Markdown Syntax"], "clause 2.2: got \(chapters.map(\.title))")
    #expect(chapters.first?.sections.first?.title == "Welcome", "clause 2.2: got \(String(describing: chapters.first?.sections.first?.title))")
    #expect(chapters.first?.sections.first?.symbol == "hand.wave", "clause 2.2: got \(String(describing: chapters.first?.sections.first?.symbol))")
    for chapter in chapters {
        #expect(!chapter.title.isEmpty, "clause 2.2: chapter \(chapter.id) has no title")
        for section in chapter.sections {
            #expect(!section.title.isEmpty && !section.symbol.isEmpty, "clause 2.2: section \(section.id) needs a title and a symbol")
        }
    }
}

// clear-clause: help#2.2
@Test("help#2.2: the sidebar lists chapters with their sections, symbol and title", .disabled("BACKLOG: needs a UI scenario test"))
func sidebarView() {
    // Scenario: the sidebar's first group is "Using Markdown Studio", starting with "Welcome" and a hand-wave symbol.
}

// clear-clause: help#2.3
@Test("help#2.3: the displayed section is the selected one, else the first section of the first chapter")
func displayedSection() {
    #expect(HelpUnit.displayedGuideSection(for: "tables").title == "Tables", "clause 2.3: got \(HelpUnit.displayedGuideSection(for: "tables").title)")
    #expect(HelpUnit.displayedGuideSection(for: nil).id == "welcome", "clause 2.3: got \(HelpUnit.displayedGuideSection(for: nil).id)")
    #expect(HelpUnit.displayedGuideSection(for: "no-such-id").id == "welcome", "clause 2.3: got \(HelpUnit.displayedGuideSection(for: "no-such-id").id)")
    let first = HelpUnit.guideChapters.first!.sections.first!
    #expect(HelpUnit.displayedGuideSection(for: "no-such-id") == first, "clause 2.3: expected the first section of the first chapter")
    for chapter in HelpUnit.guideChapters {
        for section in chapter.sections {
            #expect(HelpUnit.displayedGuideSection(for: section.id) == section, "clause 2.3: selecting \(section.id) expected that section")
        }
    }
}

// clear-clause: help#2.3
@Test("help#2.3: any unknown selection falls back to the first section (property)")
func displayedSectionProperty() {
    var rng = SeededGenerator()
    let seed = rng.seed
    let known = Set(HelpUnit.guideChapters.flatMap(\.sections).map(\.id))
    let alphabet = Array("abcdefghijklmnopqrstuvwxyz-0123456789 ÉÅ")
    for _ in 0..<150 {
        let id = String((0..<Int.random(in: 0...12, using: &rng)).map { _ in alphabet.randomElement(using: &rng)! })
        guard !known.contains(id) else { continue }
        let actual = HelpUnit.displayedGuideSection(for: id).id
        #expect(actual == "welcome", "clause 2.3: selection \(id.debugDescription) expected welcome, got \(actual) (CLEAR_SEED=\(seed))")
    }
}

// clear-clause: help#2.3
@Test("help#2.3: the guide is rendered read-only at the app's zoom and appearance, titled with the section", .disabled("BACKLOG: needs a UI scenario test"))
func guideRendering() {
    // Scenario: select Tables -> window title "Tables", the section's Markdown rendered read-only, text can't
    // be edited; pinch and View > Zoom and dark mode apply to it.
}

// clear-clause: help#2.4
@Test("help#2.4: navigation starts at welcome and holds one selection")
func navigation() {
    let navigation = HelpUnit.makeGuideNavigation()
    #expect(navigation.selection == "welcome", "clause 2.4: expected welcome, got \(String(describing: navigation.selection))")
    navigation.selection = "links"
    #expect(navigation.selection == "links", "clause 2.4: expected links, got \(String(describing: navigation.selection))")
    navigation.selection = nil
    #expect(navigation.selection == nil, "clause 2.4: expected nil, got \(String(describing: navigation.selection))")
    #expect(HelpUnit.makeGuideNavigation().selection == "welcome", "clause 2.4: a new navigation expected to start at welcome")
}

// clear-clause: help#2.4
@Test("help#2.4: the Help menu and the guide window share one selection", .disabled("BACKLOG: needs a UI scenario test"))
func sharedSelection() {
    // Scenario: choose Keyboard Shortcuts from the Help menu -> the guide window (already open or not) shows it;
    // clicking another section in the sidebar and then Markdown Studio Guide in the menu returns to Welcome.
}

private let expectedGuide: [(id: String, title: String, sections: [(String, String, String)])] = [
    ("app", "Using Markdown Studio", [
        ("welcome", "Welcome", "hand.wave"),
        ("documents", "Working with Documents", "doc.text"),
        ("panes", "The Two Panes", "rectangle.split.2x1"),
        ("text-files", "Text & Code Files", "curlybraces"),
        ("html-pages", "HTML Pages", "chevron.left.forwardslash.chevron.right"),
        ("toolbar", "Formatting Toolbar", "textformat"),
        ("outline", "Collapsing Sections", "list.bullet.indent"),
        ("find-replace", "Find & Replace", "magnifyingglass"),
        ("scrolling", "Linked Scrolling", "arrow.up.and.down.circle"),
        ("copy-paste", "Copy & Paste", "doc.on.clipboard"),
        ("shortcuts", "Keyboard Shortcuts", "keyboard"),
        ("tips", "Tips & Limitations", "lightbulb"),
    ]),
    ("markdown", "Markdown Syntax", [
        ("syntax", "Syntax Overview", "list.bullet.rectangle"),
        ("headings", "Headings", "textformat.size"),
        ("paragraphs", "Paragraphs & Line Breaks", "paragraphsign"),
        ("emphasis", "Bold, Italic & Strikethrough", "bold.italic.underline"),
        ("lists", "Lists & Checklists", "list.bullet"),
        ("links", "Links", "link"),
        ("images", "Images", "photo"),
        ("code", "Code", "chevron.left.forwardslash.chevron.right"),
        ("quotes", "Block Quotes", "text.quote"),
        ("tables", "Tables", "tablecells"),
        ("rules", "Horizontal Rules", "minus"),
        ("html", "HTML", "curlybraces"),
        ("escaping", "Escaping Characters", "textformat.abc"),
    ]),
]

// clear-clause: help#2.5
@Test("help#2.5: two chapters with exactly the listed sections, ids, titles and symbols, in order")
func guideStructure() {
    let chapters = HelpUnit.guideChapters
    #expect(chapters.map(\.id) == ["app", "markdown"], "clause 2.5: expected chapter ids [app, markdown], got \(chapters.map(\.id))")
    #expect(chapters.map { $0.sections.count } == [12, 13], "clause 2.5: expected 12 and 13 sections, got \(chapters.map { $0.sections.count })")
    for (chapter, expected) in zip(chapters, expectedGuide) {
        #expect(chapter.title == expected.title, "clause 2.5: chapter \(expected.id) expected title \(expected.title), got \(chapter.title)")
        let actual = chapter.sections.map { "\($0.id)|\($0.title)|\($0.symbol)" }
        let wanted = expected.sections.map { "\($0.0)|\($0.1)|\($0.2)" }
        #expect(actual == wanted, "clause 2.5: chapter \(expected.id) expected \(wanted), got \(actual)")
    }
}

// clear-clause: help#2.5
@Test("help#2.5: no section id is repeated and every section's Markdown starts with a heading")
func guideInvariants() {
    let sections = HelpUnit.guideChapters.flatMap(\.sections)
    let ids = sections.map(\.id)
    #expect(Set(ids).count == ids.count, "clause 2.5: repeated section ids in \(ids)")
    for section in sections {
        #expect(section.markdown.hasPrefix("# "), "clause 2.5: section \(section.id) must start with a \"# \" heading, starts with \(section.markdown.prefix(20).debugDescription)")
    }
}

// clear-clause: help#2.5
@Test("help#2.5: guideSection(id:) finds a section or returns nil")
func guideSectionLookup() {
    #expect(HelpUnit.guideSection(id: "shortcuts")?.title == "Keyboard Shortcuts", "clause 2.5: got \(String(describing: HelpUnit.guideSection(id: "shortcuts")?.title))")
    #expect(HelpUnit.guideSection(id: "nope") == nil, "clause 2.5: expected nil for an unknown id")
    #expect(HelpUnit.guideSection(id: nil) == nil, "clause 2.5: expected nil for no id")
    for section in HelpUnit.guideChapters.flatMap(\.sections) {
        #expect(HelpUnit.guideSection(id: section.id) == section, "clause 2.5: lookup of \(section.id) expected that section")
    }
}
