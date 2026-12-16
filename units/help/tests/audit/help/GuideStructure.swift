import AppKit
import Foundation
import SwiftUI
import Testing
import HelpContract
import Help

// Requirement 1: The Help menu

private let expectedHelpMenu = ["Markdown Studio Guide", "Markdown Syntax Reference", "Keyboard Shortcuts", "---", "Version History"]

/// A menu whose contents are known, to show that the instrument reads shortcuts and dividers.
private struct ReferenceMenu: View {
    var body: some View {
        Button("Keyed") {}.keyboardShortcut("?")
        Divider()
        Button("Plain") {}
    }
}

/// The items AppKit makes of a SwiftUI menu's content, read without a running app: each title ("---" for a divider),
/// and its key equivalent, "" for none.
private func menuItems(of view: some View) -> [(title: String, key: String)] {
    let menu = NSHostingMenu(rootView: view)
    menu.update()
    return menu.items.map { ($0.isSeparatorItem ? "---" : $0.title, $0.keyEquivalent) }
}

/// The items made from `makeHelpMenuItems`, once the reference menu has read right.
private func helpMenu(selection: String? = "welcome") throws -> [(title: String, key: String)] {
    let reference = menuItems(of: ReferenceMenu()).map { "\($0.title):\($0.key)" }
    try #require(reference == ["Keyed:?", "---:", "Plain:"], "clause 1.4: instrument fault, the reference menu read \(reference)")
    let navigation = HelpUnit.makeGuideNavigation()
    navigation.selection = selection
    return menuItems(of: HelpUnit.makeHelpMenuItems(navigation: navigation, openWindow: { _ in }))
}

// Regression tests: release 2.1.2 violated clause 1.1 (superseded by 1.4), whose ⌘? macOS takes off the guide's item.

// clear-clause: help#1.4
@Test("help#1.4: the Help menu's items are Markdown Studio Guide, Markdown Syntax Reference, Keyboard Shortcuts, Version History")
func helpMenuItemTitles() {
    let titles = HelpMenuItem.allCases.map(\.title)
    let expected = ["Markdown Studio Guide", "Markdown Syntax Reference", "Keyboard Shortcuts", "Version History"]
    #expect(titles == expected, "clause 1.4: expected \(expected), got \(titles)")
}

// clear-clause: help#1.4
// clear-needs: display
@Test("help#1.4: a menu made from makeHelpMenuItems holds the four items, a divider before Version History, and no key equivalent")
func helpMenuMadeFromItems() throws {
    let items = try helpMenu()
    #expect(items.map(\.title) == expectedHelpMenu, "clause 1.4: expected \(expectedHelpMenu), got \(items.map(\.title))")
    let keyed = items.filter { !$0.key.isEmpty }.map { "\($0.title): \($0.key)" }
    #expect(keyed.isEmpty, "clause 1.4: expected no key equivalent, got \(keyed)")
}

// clear-clause: help#1.4
// clear-needs: display
@Test("help#1.4: no Help menu item gets ⌘? or any other shortcut, whichever section the guide shows")
func helpMenuHasNoShortcuts() throws {
    for selection in ["welcome", "syntax", "shortcuts", "links", nil] {
        let items = try helpMenu(selection: selection)
        let guideKey = items.first { $0.title == "Markdown Studio Guide" }?.key
        #expect(guideKey == "", "clause 1.4: with \(selection ?? "no section") selected, expected Markdown Studio Guide with no key equivalent, got \(String(describing: guideKey))")
        let keyed = items.filter { !$0.key.isEmpty }.map { "\($0.title): \($0.key)" }
        #expect(keyed.isEmpty, "clause 1.4: with \(selection ?? "no section") selected, expected no key equivalent, got \(keyed)")
    }
}

// clear-clause: help#1.4
// clear-needs: app
@Test("help#1.4: in the running app, the Help menu shows the four items, no shortcut beside any, and no \"Markdown Studio Help\"", .disabled("NOT RUN: needs app: quit Markdown Studio, open it again and close the guide window if it is open. Press Shift-Command-/ (⌘?) before opening any menu: the guide window must not open. Press Escape. Open the Help menu, close it with Escape and open it again, looking both times below macOS's own Search field: expect exactly Markdown Studio Guide, Markdown Syntax Reference, Keyboard Shortcuts, a divider, Version History, in that order, no shortcut beside any of them, and no Markdown Studio Help item."))
func helpMenuInTheApp() {}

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

/// Every section's title and Markdown, named by its id.
private func guideText() -> [(id: String, text: String)] {
    HelpUnit.guideChapters.flatMap(\.sections).map { ($0.id, $0.title + "\n" + $0.markdown) }
}

/// A line of Markdown as a reader sees it, lowercased: without its marks and <kbd> tags.
private func plainText(_ markdown: String) -> String {
    markdown.replacing(/<\/?[A-Za-z][^>]*>/, with: "").filter { !"`*_\\".contains($0) }.lowercased()
}

/// ⌘? written any way a reader would take for it: as glyphs or words, on its own keys or as Shift-Command-/, with
/// or without Markdown's marks and <kbd> tags around the keys.
private func namesCommandQuestionMark(_ markdown: String) -> Bool {
    let plain = plainText(markdown)
    return plain.contains(/⌘\s*[+\-–]?\s*\?/)
        || plain.contains(/(command|cmd)\s*[+\-–]\s*\?/)
        || plain.contains(/(⇧\s*[+\-–]?\s*⌘|⌘\s*[+\-–]?\s*⇧)\s*[+\-–]?\s*[\/?]/)
        || plain.contains(/shift\s*[+\-–]\s*(command|cmd)\s*[+\-–]\s*[\/?]/)
        || plain.contains(/(command|cmd)\s*[+\-–]\s*shift\s*[+\-–]\s*[\/?]/)
}

/// Whether plain text holds a keyboard shortcut: modifier glyphs or words with a key, or a function key.
private func holdsKey(_ plain: String) -> Bool {
    plain.contains(/[⌘⌥⌃][⌘⌥⌃⇧]*\s*[+\-–]?\s*[^\s⌘⌥⌃⇧|)]/)
        || plain.contains(/(command|cmd|option|control|ctrl|shift)\s*[+\-–]\s*((command|cmd|option|control|ctrl|shift)\s*[+\-–]\s*)*([^\sa-z]|[a-z]\b|return|space|tab|escape)/)
        || plain.contains(/\bf([1-9]|1[0-9]|20)\b/)
}

/// The Markdown as its table rows and its blocks of prose: a paragraph's wrapped lines are joined, and a heading
/// or a list item starts a new block.
private func rowsAndProse(of markdown: String) -> (rows: [String], prose: [String]) {
    var rows: [String] = []
    var prose: [String] = [""]
    for raw in markdown.components(separatedBy: "\n") {
        let line = String(raw.drop { $0 == " " || $0 == "\t" || $0 == ">" })
        if line.hasPrefix("|") {
            rows.append(line)
            prose.append("")
        } else if line.isEmpty {
            prose.append("")
        } else if line.hasPrefix("#") {
            prose.append(line)
            prose.append("")
        } else if let marker = line.prefixMatch(of: /([-*+]|\d+\.)\s+/) {
            prose.append(String(line[marker.range.upperBound...]))
        } else {
            prose[prose.count - 1] += " " + line
        }
    }
    return (rows, prose.filter { !$0.isEmpty })
}

/// Whether a sentence after one that mentions the guide gives the guide's key: it speaks of "its" or "the"
/// shortcut, of opening "it", or of doing the same, or it says nothing but the key. A sentence that says what its
/// key does ("Press ⌘S to save") does none of these.
private func continuesAboutTheGuide(_ sentence: String) -> Bool {
    let plain = sentence.trimmingCharacters(in: .whitespaces).replacing(/^tip:\s*/, with: "")
    if plain.contains(/^(its|the) (keyboard )?(shortcut|keys?)\b/) { return true }
    if plain.contains(/\b(open|opens|show|shows|reach|reaches|bring|brings|summon|summons) (it\b|this guide|the guide)/) { return true }
    if plain.contains(/\b(does the same|get there)\b/) { return true }
    let filler: Set<Substring> = ["or", "just", "press", "type", "hit", "use", "any", "time", "anytime", "at", "is", "key", "keys", "shortcut", "you", "can", "also", "too", "instead", "as", "well", "anywhere"]
    let words = plain
        .replacing(/[⌘⌥⌃⇧][^\s]*(\s+[^\sa-z])?/, with: " ")
        .replacing(/\b(command|cmd|option|control|ctrl|shift)([+\-–][^\s]+)+/, with: " ")
        .replacing(/\bf([1-9]|1[0-9]|20)\b/, with: " ")
        .split { !$0.isLetter }
    return words.allSatisfy(filler.contains)
}

/// The table rows and sentences that give a key for opening the guide:
/// - a table row that names the guide, whatever its action's verb, and holds a key or a one-character cell;
/// - a sentence that holds a key and names Markdown Studio Guide, or speaks of opening the guide;
/// - the sentence after one that mentions the guide, when it holds a key and carries on about the guide.
private func keysForOpeningTheGuide(in markdown: String) -> [String] {
    let (rows, prose) = rowsAndProse(of: markdown)
    var found = rows.filter { row in
        let plain = plainText(row)
        let loneKey = plain.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }
            .contains { $0.count == 1 && !"-–—✓✗".contains($0) }
        return plain.contains(/\bguide\b/) && (holdsKey(plain) || loneKey)
    }
    for block in prose {
        let sentences = plainText(block).replacingOccurrences(of: "! ", with: ". ").components(separatedBy: ". ")
        for (index, sentence) in sentences.enumerated() where holdsKey(sentence) {
            let aboutOpening = sentence.contains("markdown studio guide") || sentence.contains(/\b(for|to) (this|the) guide\b/)
                || (sentence.contains(/\bguide\b/) && sentence.contains(/\b(open|opens|opening|show|shows|reach|bring|brings|display|launch|summon|get)\b/))
            let afterMention = index > 0 && sentences[index - 1].contains(/\bguide\b/) && continuesAboutTheGuide(sentence)
            if aboutOpening || afterMention { found.append(sentence) }
        }
    }
    return found
}

// Regression tests: release 2.1.2's guide named the ⌘? of clause 1.1 (superseded by 1.4), which its menu item lost.

// clear-clause: help#2.6
@Test("help#2.6: no section's Markdown in guideChapters holds \"⌘?\"")
func guideHoldsNoCommandQuestionMark() {
    let sections = HelpUnit.guideChapters.flatMap(\.sections)
    #expect(!sections.isEmpty, "clause 2.6: expected sections to check, got none")
    let holding = sections.filter { $0.markdown.contains("⌘?") }.map(\.id)
    #expect(holding.isEmpty, "clause 2.6: expected no section holding \"⌘?\", got \(holding)")
}

// clear-clause: help#2.6
@Test("help#2.6: no section names ⌘? however it is written")
func guideNamesNoCommandQuestionMark() throws {
    for written in ["⌘?", "`⌘` `?`", "⌘ + ?", "<kbd>⌘</kbd><kbd>?</kbd>", "⇧⌘/", "Command-?", "Shift-Command-/"] {
        try #require(namesCommandQuestionMark("Press \(written) now"), "clause 2.6: instrument fault, \(written) was not recognised")
    }
    try #require(!namesCommandQuestionMark("⌘/ shows the source. ⌘+ and ⌘− zoom. Which command?"), "clause 2.6: instrument fault, other keys were taken for ⌘?")
    let naming = guideText().filter { namesCommandQuestionMark($0.text) }.map(\.id)
    #expect(naming.isEmpty, "clause 2.6: expected no section naming ⌘?, got \(naming)")
}

// clear-clause: help#2.6
@Test("help#2.6: the guide gives no keyboard shortcut for opening it")
func guideGivesNoShortcutForOpeningIt() throws {
    let givingAShortcut = [
        "> **Tip:** Open this guide any time with ⌘?.",
        "| Open this guide | ⌥⌘/ |",
        "Choose Help ▸ **Markdown Studio Guide** (`⌥⌘/`).",
        "| Action | Shortcut |\n|---|---|\n| Show the guide | ⌥⌘/ |",
        "Press F1 to open this guide.",
        "Open Help ▸ Markdown Studio Guide to find a topic. Its shortcut is ⌥⌘/.",
        "Search the guide to find a topic. Its shortcut is ⌥⌘/.",
        "The guide is in the Help menu.\nOr press `⌘⇧H`.",
        "| Guide | <kbd>F1</kbd> |",
        "The guide is in the Help menu. You can also press ⌥⌘/.",
    ]
    for given in givingAShortcut {
        try #require(!keysForOpeningTheGuide(in: given).isEmpty, "clause 2.6: instrument fault, the shortcut was not found in \(given.debugDescription)")
    }
    let ordinary = [
        "Open this guide from Help ▸ Markdown Studio Guide. Press ⌘S to save.",
        "Open this guide from the Help menu. ⌘/ shows the source.",
        "The guide is in the Help menu. The Find shortcut is ⌘F.",
        "The guide is in the Help menu. Press ⌘O to open a file.",
        "Open this guide to read about command-line tools.",
        "| Open this guide | Help ▸ Markdown Studio Guide |\n| Find | ⌘F |",
        "| Open this guide | — |",
        "- Open this guide from the Help menu\n- Press ⌘N for a new document",
    ]
    for text in ordinary {
        let taken = keysForOpeningTheGuide(in: text)
        try #require(taken.isEmpty, "clause 2.6: instrument fault, ordinary text was taken for the guide's shortcut: \(taken)")
    }
    for section in guideText() {
        let given = keysForOpeningTheGuide(in: section.text)
        #expect(given.isEmpty, "clause 2.6: expected no shortcut for opening the guide, section \(section.id) has \(given)")
    }
}
