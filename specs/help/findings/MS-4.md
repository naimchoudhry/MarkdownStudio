# Findings: MS-4 · 2026-12-16
Auditor: Claude Sonnet 5.5 in Claude Code, fresh session

Scope: `git diff HEAD` on `develop` plus the untracked `specs/help/deltas/MS-4-supersede.md`.

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| specs/help/requirements.md | 1.1 marked SUPERSEDED by 1.4 and 4.5 by 4.6; 1.4, 2.6 and 4.6 added; intro names the shortcut 2.6 keeps out; front matter `clear: 0.4` to `0.5` | the delta (the front matter is PROC-16, named there) |
| units/help/contract/HelpContract.swift:83 | `HelpMenuItem.keyEquivalent` removed; the type's comment says no item has a shortcut | help#1.4 |
| units/help/src/HelpUnit.swift:22-23 | No Help menu item gets a keyboard shortcut, so ⌘? no longer opens the guide | help#1.4 |
| units/help/src/HelpUnit.swift:1-9 | Tags: 1.1 replaced by 1.4, 4.5 by 4.6 | help#1.4, 4.6 |
| units/help/src/GuideContent.swift:3 | Tag for 2.6 added | help#2.6 |
| units/help/src/GuideContent.swift:51 | Welcome tip says to choose Help ▸ Markdown Studio Guide, where it said to press ⌘? | help#2.6 |
| units/help/src/GuideContent.swift:498 | "Open this guide, ⌘?" row removed from the Keyboard Shortcuts section | help#2.6 |
| units/help/src/VersionHistory.swift:3 | Tag cites 4.6 in place of 4.5 | help#4.6 |
| units/help/src/VersionHistory.swift:32-35 | Release list gains a "## 2.1.3 — December 2026" section at the top, with one bullet | help#4.6 |
| app/AppCommands.swift:10-12 | Tags only: 1.1 replaced by 1.4; the file still replaces the standard Help menu at line 148 | help#1.4 |
| units/help/tests/audit/help/GuideStructure.swift | 1.1's tests replaced by tests of 1.4 (titles, the menu as AppKit makes it, no key equivalent, one NOT RUN app scenario); three tests of 2.6 added | help#1.4, 2.6 |
| units/help/tests/audit/help/Search.swift | The three page tests moved from 4.5 to 4.6 with 2.1.3 (12) | help#4.6 |
| MarkdownStudio.xcodeproj/project.pbxproj:210,220,239,249 | MARKETING_VERSION 2.1.2 to 2.1.3, CURRENT_PROJECT_VERSION 11 to 12, both configurations | help#4.3 and 4.6's Examples; listed in the delta |
| README.md:22-24, 162 | "What's new" gains 2.1.3; the guide's row leaves the shortcuts table | none (documentation); listed in the delta |

## How the evidence was tried
A copy of the `help` unit outside the checkout, with a package holding only its three targets: 43 tests pass unchanged.

| Change made to the copy | Result |
|---|---|
| ⌘? put back on the guide's menu item | fails (both `makeHelpMenuItems` tests of 1.4) |
| "⌘?" put back in the Welcome section | fails |
| Row "\| Show the guide \| ⌥⌘/ \|" added to Keyboard Shortcuts | **passes** |
| "Press F1 to open this guide." added to Welcome | **passes** |
| "… to find a topic. Its shortcut is ⌥⌘/." added to Welcome | **passes** |

## Flags
- FLAG (evidence weaker than clause) `units/help/tests/audit/help/GuideStructure.swift:286-296, 321`: help#2.6 says the guide gives no keyboard shortcut for opening itself, but all three of its tests pass when the guide gives one in the three ways above. `keysForOpeningTheGuide` looks at one sentence or table row at a time, needs it to say "Markdown Studio Guide" or both "guide" and "open", and knows only keys written with ⌘, ⌥, ⌃ or their names. The row in the Keyboard Shortcuts table is the likeliest way back, as that is where the removed one was. The "Must not: name ⌘?" line and the clause's Example are well covered, and the guide as it stands gives no such shortcut. Suggest: also fail on any row of the Keyboard Shortcuts tables whose action names the guide, whatever its verb; count function keys and a shortcut in the sentence after.

No other flags: every changed behaviour has a clause, each tag line holds one live clause, no test or tag cites help#1.1 or 4.5 (two comments in `GuideStructure.swift` name 1.1 as the violated clause, as the delta asks), and the files outside `units/help/` are `app/` and those the delta's expected radius lists.

## Open
- No automated test would fail if `CommandGroup(replacing: .help)` in `app/AppCommands.swift` changed, so that the standard "Markdown Studio Help" item came back. Only 1.4's NOT RUN app scenario covers it, which the delta's Product checks line names; 1.4 stays unproven until it is carried out.
