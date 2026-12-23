---
clear: 0.5
spec: help
tier: 3
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [help]
evidence: tests/audit/help/
run: "cd units && swift test --filter 'HelpAudit'"
setup: none
---

# Help

The Help menu, the Markdown Studio Guide window with its searchable sidebar, and the Version History window.
Entry point: `HelpUnit` (`HelpEntryPoint`). The guide's prose is content: these clauses fix its structure (chapters,
sections, ids), not its wording, apart from the shortcut 2.6 keeps out of it. Markdown is shown read-only by a
renderer the app passes in (the rendered pane's `makeReadOnlyView`), at the app's zoom.

### Requirement 1: The Help menu

- [1.1] SUPERSEDED by 1.4 on 2026-12-16 (delta MS-4)
- [1.2] WHEN Markdown Studio Guide, Markdown Syntax Reference or Keyboard Shortcuts is chosen, THE Help_Menu SHALL
  select the guide section "welcome", "syntax" or "shortcuts" respectively and open the guide window, or bring it
  to the front if it's open.
  - Must not: open a second guide window.
  - Example: guide open at "Links", choose Keyboard Shortcuts → the same window, now showing Keyboard Shortcuts.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.3] WHEN Version History is chosen, THE Help_Menu SHALL open the Version History window, or bring it to the
  front if it's open.
  - Must not: open a second Version History window.
  - Example: chosen twice → one Version History window.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.4] THE Help menu SHALL replace the standard Help menu with, in order: "Markdown Studio Guide", "Markdown Syntax
  Reference", "Keyboard Shortcuts", a divider, and "Version History", none of them with a keyboard shortcut.
  - Must not: keep the standard "Markdown Studio Help" item, which has no help book behind it.
  - Must not: give an item ⌘?, the keys of macOS's own Show Help menu shortcut: macOS takes them off the item the
    first time the Help menu is opened.
  - Example: `HelpMenuItem.allCases.map(\.title)` → ["Markdown Studio Guide", "Markdown Syntax Reference", "Keyboard
    Shortcuts", "Version History"].
  - Example: a menu made from `makeHelpMenuItems` holds those four items, with a divider before "Version History",
    and no item has a key equivalent.
  - Example: in the running app, the Help menu shows these four items, with no shortcut beside any of them, and no
    "Markdown Studio Help".

### Requirement 2: The guide window

- [2.1] THE Guide window SHALL be a single window titled "Markdown Studio Guide" (id "guide"), opening at 960 × 700
  points, with a sidebar (at least 200 points wide, ideally 240) and the selected section beside it.
  - Must not: open a second guide window.
  - Example: `HelpWindows.guideWindowID` = "guide".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.2] THE Guide sidebar SHALL list each chapter, titled, with its sections under it, each showing its symbol and
  title, in the guide's order (2.5).
  - Must not: list a chapter without its title, or sections out of order.
  - Example: the first group is "Using Markdown Studio", starting with "Welcome" (hand-wave symbol).
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.3] THE Guide SHALL show the selected section's Markdown, rendered read-only at the app's zoom (view-options#1.1,
  pinch included) and in the app's appearance (view-options#4.1), with the section's title as the window's title;
  when no section, or an unknown one, is selected, it SHALL show the first section of the first chapter.
  - Must not: let the guide's text be edited.
  - Example: `displayedGuideSection(for: "tables").title` → "Tables".
  - Example: `displayedGuideSection(for: nil).id` and `(for: "no-such-id").id` → "welcome".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.4] THE Guide SHALL start with the Welcome section selected, and keep one selection for the app, shared by the
  Help menu and the window.
  - Must not: start on another section, or keep separate selections for the menu and the window.
  - Example: `makeGuideNavigation().selection` → "welcome".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.5] THE guide SHALL have two chapters, in this order, with these sections (id, title, symbol), in this order:
  "Using Markdown Studio" (id "app"): welcome "Welcome" `hand.wave`; documents "Working with Documents"
  `doc.text`; panes "The Two Panes" `rectangle.split.2x1`; text-files "Text & Code Files" `curlybraces`;
  html-pages "HTML Pages" `chevron.left.forwardslash.chevron.right`; toolbar "Formatting Toolbar" `textformat`;
  outline "Collapsing Sections" `list.bullet.indent`; find-replace "Find & Replace" `magnifyingglass`; scrolling
  "Linked Scrolling" `arrow.up.and.down.circle`; copy-paste "Copy & Paste" `doc.on.clipboard`; shortcuts
  "Keyboard Shortcuts" `keyboard`; tips "Tips & Limitations" `lightbulb`. "Markdown Syntax" (id "markdown"):
  syntax "Syntax Overview" `list.bullet.rectangle`; headings "Headings" `textformat.size`; paragraphs
  "Paragraphs & Line Breaks" `paragraphsign`; emphasis "Bold, Italic & Strikethrough" `bold.italic.underline`;
  lists "Lists & Checklists" `list.bullet`; links "Links" `link`; images "Images" `photo`; code "Code"
  `chevron.left.forwardslash.chevron.right`; quotes "Block Quotes" `text.quote`; tables "Tables" `tablecells`;
  rules "Horizontal Rules" `minus`; html "HTML" `curlybraces`; escaping "Escaping Characters" `textformat.abc`.
  - Must not: repeat a section id; every section's Markdown starts with a "# " heading.
  - Example: `guideChapters.map(\.id)` → ["app", "markdown"]; 12 and 13 sections.
  - Example: `guideSection(id: "shortcuts")?.title` → "Keyboard Shortcuts"; `guideSection(id: "nope")` → nil.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.6] THE guide SHALL give no keyboard shortcut for opening it, as it has none (1.4).
  - Must not: name ⌘? in any section.
  - Example: no section's Markdown in `guideChapters` holds "⌘?".

### Requirement 3: Searching the guide

- [3.1] THE Guide sidebar SHALL have a search field with the prompt "Search the Guide".
  - Must not: search outside the sidebar.
  - Example: an empty search field shows "Search the Guide" in gray.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [3.2] WHEN the search text, trimmed at either end of white space (the tab and every Unicode space separator:
  space, no-break space U+00A0, em space U+2003, ideographic space U+3000 and the others), is empty, THE
  Guide_Search SHALL list every chapter and section; otherwise it SHALL list only the sections whose title or
  Markdown contains the trimmed text, ignoring case, keeping chapter and section order and leaving out chapters
  with no such section.
  - Must not: match ignoring accents, or reorder sections by relevance.
  - Must not: remove white space from inside the search text.
  - Example (chapters A [s1 "Links" / "Use brackets", s2 "Tables" / "Pipes"], B [s3 "Code" / "Fenced links"]):
    "links" → A [s1], B [s3]; "  PIPES " → A [s2]; "zzz" → []; "" → both chapters, all sections.
  - Example: "cafe" doesn't match "café"; "CAFÉ" does.
  - Example: "\u{00A0}pipes\u{3000}" → A [s2]; "\u{2003}\t" → both chapters, all sections; "use  brackets" (two
    spaces) → [].
  - Decided: 2026-12-01. Adopted from release 1.7.
  - Decided: 2026-12-02. Trimming removes the tab and every Unicode space separator, not only spaces and tabs, as
    the rebuild already does (delta REV-2).
- [3.3] WHILE a search hides the selected section, THE Guide SHALL keep showing it.
  - Must not: change the selection or clear the detail because of a search.
  - Example: showing Tables, search "links" → Tables still shown, though not listed.
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 4: Version History

- [4.1] THE Version History window SHALL be a single window titled "Version History" (id "version-history"),
  opening at 720 × 760 points and at least 480 × 400, showing the Version History page rendered read-only at the
  app's zoom and appearance.
  - Must not: let the page be edited.
  - Example: `HelpWindows.versionHistoryWindowID` = "version-history".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [4.2] SUPERSEDED by 4.4 on 2026-12-07 (delta MS-1)
- [4.3] THE running version SHALL read "<CFBundleShortVersionString> (<CFBundleVersion>)" from the app's bundle,
  with "?" for either that's missing.
  - Must not: show an empty version when a key is missing.
  - Example: {"CFBundleShortVersionString": "1.7", "CFBundleVersion": "12"} → "1.7 (12)".
  - Example: {"CFBundleShortVersionString": "1.7"} → "1.7 (?)"; nil → "? (?)".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [4.4] SUPERSEDED by 4.5 on 2026-12-09 (delta MS-3)
- [4.5] SUPERSEDED by 4.6 on 2026-12-16 (delta MS-4)
- [4.6] SUPERSEDED by 4.7 on 2026-12-23 (delta MS-5)
- [4.7] THE Version History page SHALL be "# Version History", a blank line, "You're using Markdown Studio
  **<version>**.", a blank line, then each release as a "## <version> — <Month Year>" section, newest first.
  - Must not: list releases oldest first.
  - Example: `versionHistoryMarkdown(currentVersion: "2.1.4 (13)")` starts with "# Version History\n\nYou're using
    Markdown Studio **2.1.4 (13)**.\n\n## 2.1.4 — December 2026".
  - Example: the release headings run 2.1.4, 2.1.3, 2.1.2, 2.1, 2.0, 1.7, 1.5, 1.4, 1.3, 1.2, 1.1, 1.0.
