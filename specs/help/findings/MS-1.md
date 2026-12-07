# Findings: MS-1 · 2026-12-07
Auditor: Claude Sonnet 5.5 in Claude Code, fresh session

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| units/help/src/VersionHistory.swift:1 | Tag: help#4.1, #4.3, #4.4 (4.2 dropped) | help#4.4 |
| units/help/src/VersionHistory.swift:30-35 | Release list gains a "## 2.1 — December 2026" section, newest first, with a bullet list | help#4.4 (a section may open with a paragraph before its list; the 2.1 section opens with bullets) |
| units/help/src/HelpUnit.swift:1 | Tag cites 4.4 in place of 4.2 | help#4.4 |
| units/help/src/GuideContent.swift:122,129,601-615,1091 | Guide prose: a line in editing notes, a sentence on syncing, a "## Front matter" topic in Syntax Overview, a note under horizontal rules | help#2.5 (structure fixed; prose is content, per the spec's introduction). No new section or chapter |
| units/help/tests/audit/help/Search.swift:248-282 | Tests moved from 4.2 to 4.4 with 2.1 (10) | help#4.4 |
| specs/help/requirements.md | 4.2 marked SUPERSEDED by 4.4; 4.4 added | process |
| MarkdownStudio.xcodeproj/project.pbxproj:210,220,239,249 | MARKETING_VERSION 2.0 to 2.1, CURRENT_PROJECT_VERSION 9 to 10, in both configurations | help#4.3 and #4.4 Examples (2.1 (10)); release process, no clause of its own |
| README.md | "What's new" 2.1 entry; the Markdown-support sentence and "How it works" mention front matter | none (documentation); content matches markdown-conversion#15 and rendered-editing#1.9 |

## Flags
- FLAG (outside radius) `MarkdownStudio.xcodeproj/project.pbxproj:210,220,239,249` and `README.md:22-25,63,72`: the help spec lists `units: [help]`; the Xcode project and README are outside every unit. The help delta (`specs/help/deltas/MS-1-supersede.md`) names only `help`'s `VersionHistory.swift` and the tags in its radius and doesn't mention the version numbers or the README. The version numbers are what make `versionHistoryMarkdown(currentVersion: "2.1 (10)")` true for the running app (help#4.3), so the bump is expected, but it isn't in a delta's radius. Suggest: list the project's version numbers and the README in the delta's expected radius.
- No tombstone: no test or tag cites help#4.2 any more (the `clause 4.2` hits are in find-replace and linked-scrolling, other specs). `HelpUnit.swift` and `VersionHistory.swift` tags cite only live clauses.
- No flag for the new guide text: help's introduction makes the guide's prose content, and 2.5's chapters and sections are unchanged (no new section id; "Front matter" is a heading inside "syntax").

## Open
- `VersionHistory.swift:30-35` holds a 2.1 entry whose claims ("Replace and Replace All leave it alone", "kept exactly") come from rendered-editing#1.9 and markdown-conversion#15.3; help has no clause tying release text to other specs, so they are not checked by any evidence. Fine as content; noting it.
- The delta's own Gate 1 question stands: Examples that name the newest release force a supersede for every release.
- The 2.0 section's "more than 1,400 automatic tests" text is untouched; the 2.1 build adds tests, but the README/Guide don't state a count for 2.1. No action.
