# Findings: MS-3 · 2026-12-09
Auditor: Claude Sonnet 5.5 in Claude Code, fresh session

Scope: help's delta `MS-3-supersede.md`, `units/help/` and the release files (`README.md`, `MarkdownStudio.xcodeproj/project.pbxproj`). Find-replace's side is in `specs/find-replace/findings/MS-3.md`.

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| specs/help/requirements.md:123-130 | 4.4 marked SUPERSEDED by 4.5; 4.5 added with 2.1.2 (11) Examples; front matter `clear: 0.2` to `0.4` | the delta; the front matter is PROC-9 (named in the delta) |
| units/help/src/HelpUnit.swift:9 | Tag cites 4.5 in place of 4.4 | help#4.5 |
| units/help/src/VersionHistory.swift:3 | Tag cites 4.5 in place of 4.4 | help#4.5 |
| units/help/src/VersionHistory.swift:32-34 | Release list gains a "## 2.1.2 — December 2026" section at the top, with one bullet | help#4.5 |
| units/help/src/GuideContent.swift:412-413 | Syntax guide: a paragraph saying a search that runs 5 seconds is stopped, with the "Search took too long" message and a rewrite tip | help#2.5 (structure fixed; prose is content). No new section or chapter |
| units/help/tests/audit/help/Search.swift:248-287 | Three tests moved from 4.4 to 4.5 with 2.1.2 (11); the order test also checks the dates run newest first | help#4.5 |
| MarkdownStudio.xcodeproj/project.pbxproj:210,220,239,249 | MARKETING_VERSION 2.1 to 2.1.2, CURRENT_PROJECT_VERSION 10 to 11, both configurations | help#4.3 and #4.5's Examples (2.1.2 (11)); the delta lists it |
| README.md:22-23 | "What's new" gains a 2.1.2 entry | none (documentation); matches find-replace#4.7, 9.15 |

## Flags
- No flag, tombstone: no test or tag cites help#4.4 any more; the only 4.4 hits are the SUPERSEDED line in the spec and the earlier rendered-editing MS-2 delta and findings (history). `HelpUnit.swift` and `VersionHistory.swift` tags cite only live clauses.
- No flag, radius: the delta's expected radius lists `VersionHistory.swift`, the tags, the project version numbers and the README, which fixes MS-1's outside-radius flag. Those two files are still outside the units help lists, as before.
- No flag, tags: each tag line holds one clause. `GuideContent.swift` has no tags, as before.
- No flag, no clause: nothing in the help diff adds a menu item, chapter or setting. The guide paragraph and the 2.1.2 bullet are content.
- The date-order check added to `versionPageOrder` (`Search.swift:266-267`) is stronger evidence for 4.5's "Must not: list releases oldest first". No flag.

## Open
- `VersionHistory.swift:34` says the search stops "in the Markdown pane (or an HTML page's source)", the README says "the Markdown pane", and the guide says "the Markdown pane". Per find-replace#4.7 and 9.15 the stop is in the source pane, which also covers text and code files. The release text names fewer panes than the spec covers; the claims are not checked by any evidence (help has no clause tying release text to other specs, as in MS-1). Fine as content; noting it.
- The version history bullet and README say the app "froze until forced to quit" or "could search for ever"; the rendered pane's JavaScript engine is unchecked (find-replace delta's Open), so "a regular-expression search" in the release text is true of the source pane only.
- The delta's Gate 1 question stands, as in MS-1: Examples that name the newest release force a supersede for every release. This is the second one (4.2 to 4.4 to 4.5).
- 2.1's section and the 2.0 section are untouched, including the 2.0 test count text. No action.
