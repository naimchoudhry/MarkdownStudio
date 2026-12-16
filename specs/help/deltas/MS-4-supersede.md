---
kind: supersede
ticket: MS-4
clauses: { supersede: ["1.1", "4.5"], add: ["1.4", "2.6", "4.6"] }
tier: 3
emergency: false
visible: true
---

**Why:** release 2.1.3 (build 12). macOS takes ⌘? off the guide's menu item, though the guide and the README give it.
Found on 2026-12-16 on macOS 27.0.1 with 2.1.2 (11): in a fresh copy of the app, under its own bundle ID, Markdown
Studio Guide had ⌘? until the Help menu was first opened, then none, also when the menu was opened again. Opening the
File menu first changed nothing, and the View menu's ⌘+, ⌘− and ⌘/ stayed. The owner's installed copy, open since
12 December, had already lost it. CLEARView has the same fault, as does a bare SwiftUI test app: macOS has its own Show
Help menu shortcut on the same keys (⇧⌘/). This was read from the menu item through accessibility; the keys themselves
weren't pressed.

1.4 is 1.1 without the shortcut, and says that no item of the Help menu has one. 2.6 is new: the guide doesn't name ⌘?,
which its Welcome and Keyboard Shortcuts sections do now. The tests of 1.4 and 2.6 are the fix's regression tests, and
cite 1.1 as the clause that was violated. 4.6 keeps 4.5's rule with Examples for 2.1.3 (12), as 4.5's name 2.1.2 as the
newest release. The spec's front matter moves to `clear: 0.5` (PROC-16).

**Contract:** `HelpMenuItem.keyEquivalent` goes, as no item has a shortcut. Its one use is in `HelpUnit.swift`, and
1.1's evidence reads it, so the units package and the app don't build until the builder and the auditor have followed.
It is a contract change, so this isn't a small change: Gate 1 comes before the build.

**Expected radius:** `help`: the menu's items (`HelpUnit.swift`); the tip that ends the guide's Welcome section, which
can name Help ▸ Markdown Studio Guide instead, and the "Open this guide" row of its Keyboard Shortcuts section
(`GuideContent.swift`, which gains a tag for 2.6); Version History's 2.1.3 section (`VersionHistory.swift`); and the
tags citing 4.5. Outside the unit: the tag citing 1.1 in `app/AppCommands.swift`, the version in
`MarkdownStudio.xcodeproj`, and `README.md` (the shortcuts table's last row, and What's new). The auditor's tests for
1.4, 2.6 and 4.6 follow those of 1.1 and 4.5. No other spec uses the help contract.

**Product checks:** help#1.4 (needs app: that the standard "Markdown Studio Help" item is gone, as only the running app puts the items in its Help menu).

The items, the divider and the missing shortcuts need no person: in a probe on 2026-12-16, AppKit's `NSHostingMenu`
(macOS 14.4) gave a SwiftUI menu's titles, divider and key equivalents without a running app, so a test can read them
from `makeHelpMenuItems`.

**Release:** alone, as 2.1.3 (12), not with the next feature (the owner's choice, 2026-12-16).

**The shortcut:** none, as the owner chose for CLEARView on 2026-12-16 over ⌥⌘/, which kept its place in the test app.
The draft put the same choice to the owner for Markdown Studio, and they approved it at Gate 1 on 2026-12-16.

**The backward check** (`findings/MS-4.md`), answered by the drafter:
- *Flag, evidence weaker than clause (2.6):* fixed in the evidence. The guide gave no shortcut, but its tests would have
  passed a "Show the guide" row with a key, "Press F1 to open this guide", or a key in the sentence after a mention of
  the guide. The auditor's test now fails on each, tried on 2026-12-16 in a copy of the units. It reads prose, so a
  shortcut worded in some other way could still get past it; ⌘? itself is caught anywhere in the guide.
- *Open, no test would see the standard "Markdown Studio Help" item come back:* known at Gate 1, and why 1.4 is a product
  check. A person looks at each release that could have changed it.

Gate 1 is given again for this section and the one before it: the clauses and the contract are as first approved.
