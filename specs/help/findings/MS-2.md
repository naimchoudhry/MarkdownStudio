# Findings: MS-2 · 2026-12-07
Auditor: Claude Sonnet 5.5 in Claude Code, fresh session

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| units/help/src/VersionHistory.swift:35 | One bullet added at the end of the "## 2.1 — December 2026" section: ⌘S, ⌘W or ⌘Q straight after typing in the rendered pane keeps the edit. The tag line (help#4.1, #4.3, #4.4) is unchanged | help#4.4 (section order and heading unchanged; the bullet is content) |
| units/help/src/GuideContent.swift:127 | One sentence added to a bullet under "How syncing works" in the Two Panes guide text. The tag line (help#2.5, #2.3) is unchanged; no section or chapter added or renamed | help#2.5 (structure unchanged; prose is content, per the spec's introduction) |

## Flags
- No flag: no help clause changes, and none of these lines needs one. The section list and ids of 2.5, and 4.4's heading, order and Examples, are unaffected. Tags still cite live clauses; no tombstone.
- FLAG (outside radius, minor): both files are outside the units named in the rendered-editing and html-pages specs. The rendered-editing MS-2 delta declares them in its "Expected radius"; the help spec has no delta of its own for MS-2. Recorded for completeness.

## Open
- Both help texts say the edit "is always saved" / "keeps what you typed", for Markdown and HTML pages alike. The claim rests on rendered-editing#2.5 and html-pages#2.11, whose file-saved tests are disabled BACKLOG tests. Help has no clause tying this text to them.
- The `GuideContent.swift` sentence says "about a tenth of a second" and then that a shortcut doesn't wait. It names Save, Close and Quit but the behaviour covers every ⌘ key. Content only.
