# Findings: clear-rewrite-backward-1 (develop...HEAD) · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| units/help/src/HelpUnit.swift:6-27; app/AppCommands.swift:126-135 | Help menu replaced: guide, syntax, shortcuts, divider, Version History, ⌘? on guide | help#1.1 |
| HelpUnit.swift:20-22 | Guide items select welcome/syntax/shortcuts and open the single guide window | help#1.2 |
| HelpUnit.swift:23-25 | Version History opens its single window | help#1.3 |
| app/MarkdownStudioApp.swift:29-37 | Guide (id, title, 960x700) and Version History windows | help#2.1, #4.1 |
| GuideView.swift:19-30 | Sidebar of chapters and sections with symbol and title, width 200/240 | help#2.2 |
| GuideView.swift:31-35,44-47 | Selected section rendered read-only, title as window title, fallback to first section | help#2.3 |
| GuideView.swift:6-9; app/AppServices.swift:92 | One shared selection, starts at welcome | help#2.4 |
| GuideContent.swift:17-24,27-1137 | Two chapters, 25 sections with ids, titles, symbols; each starts with "# " | help#2.5 |
| GuideView.swift:29 | Search field with prompt "Search the Guide" | help#3.1 |
| GuideView.swift:50-59 | Trim, match title or text ignoring case, keep order, drop empty chapters | help#3.2 |
| GuideView.swift:32 | Detail ignores the search | help#3.3 |
| VersionHistory.swift:6-15 | Version History page read-only, min 480x400 | help#4.1 |
| VersionHistory.swift:25-26,29-103 | Page text and release headings newest first | help#4.2 |
| VersionHistory.swift:19-23; app/AppServices.swift:93-95 | Running version from bundle with "?" | help#4.3 |
| app/AppServices.swift:99-103 | Read-only render at app zoom for guide and history | help#2.3, #4.1 |

## Flags
- FLAG (no clause) `units/help/src/GuideView.swift:51`: the query is trimmed with `CharacterSet.whitespaces`, which removes every Unicode space separator (no-break space, em space, …), not only "spaces and tabs" as help#3.2 says. The tests only try space and tab. Suggest: trim exactly space and tab, or widen the clause.
- FLAG (evidence weaker than clause) `units/help/tests/audit/help/GuideStructure.swift:46`: help#1.3 has only a disabled BACKLOG test, so no enabled evidence.
- FLAG (evidence weaker than clause) `GuideStructure.swift:17,39,64,86,122,141`, `Search.swift:29,154,174`: for 1.1, 1.2, 2.1, 2.2, 2.3, 2.4, 3.1, 3.3, 4.1 the enabled tests cover content, constants and the filter; menu order and divider, the single window, sidebar widths, read-only rendering at zoom and appearance and the search field are in disabled tests.

## Open
- 3.2: `localizedCaseInsensitiveContains` is locale-sensitive (for example Turkish dotless i); the clause says only "ignoring case" and "not accents".
- 2.5: the guide's prose describes shortcuts and behaviour of other specs (for example the Revert section and the shortcuts table); the clauses fix structure, not wording, so nothing here is checked against those specs.
