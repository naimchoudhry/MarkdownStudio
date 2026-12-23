# Findings: MS-5 · 2026-12-23
Auditor: claude-sonnet-5-5 in Claude Code, fresh session (backward phase)

Scope: `git diff HEAD` on `develop` (HEAD 0b6263d) plus the untracked `specs/help/deltas/MS-5-supersede.md`, for the help
unit and for what the Guide, Version History and `README.md` say of document-files#4.7 and 4.8. The code side is in
`specs/document-files/findings/MS-5.md`.

How I checked: read the changed files and the clauses; compared each sentence the three texts say about scripts with
document-files#4.7 and 4.8 and with `ScriptInterpreter.swift`; searched the repository for other statements about files
without an extension; did not run the help audit target and did not break help code (the changes are text and tags).

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| units/help/src/VersionHistory.swift:1-3 | Tags: 4.6 replaced by 4.7 | help#4.7 |
| units/help/src/VersionHistory.swift:32-35 | New first section "## 2.1.4 — December 2026" with two bullets | help#4.7 (heading, order and date); the bullets' wording has no clause, as with every release |
| units/help/src/HelpUnit.swift:9 | Tag: 4.6 replaced by 4.7 | help#4.7 |
| units/help/src/GuideContent.swift:181 | "Colouring" intro says a script without an extension is recognised from its first line | no clause (help#2.5 fixes the sections and ids, not the wording); true of document-files#4.7 |
| units/help/src/GuideContent.swift:196 | New paragraph: the `#!` line, the interpreters, "colours follow that line as you edit it", "a file with an extension always goes by its extension" | no clause (wording); true of document-files#4.7 and 4.8 |
| units/help/src/GuideContent.swift:198 | The sentence about files without colouring drops "or an executable script" and narrows the Open With tip to files without an extension | no clause (wording) |
| units/help/tests/audit/help/Search.swift:248-290 | Three tests move from 4.6 to 4.7, version 2.1.4 (13), release list gains 2.1.4 | help#4.7 |
| specs/help/requirements.md | 4.6 marked SUPERSEDED by 4.7 (MS-5); 4.7 added with the 2.1.4 Examples | the delta |

## Flags
- FLAG (no clause; text says more than the clauses give) `units/help/src/VersionHistory.swift:35`: the bullet says "a new script is coloured as soon as its first line says what runs it". Under document-files#4.2 a new document has no file and stays Markdown, and 4.8 (its Decided line) says "once the document has a name: an untitled one stays Markdown". A new script made with File ▸ New is therefore not coloured when its first line is typed; it is after it is saved under a name with no extension. `GuideContent.swift:196` ("as you edit it") and `README.md:23` are true as they stand (both speak of a file that already has a name). Suggest: say "once the file has been saved" in the bullet, or leave the sentence out.
- No other flags. In detail:
  - FLAG (untagged): none. `VersionHistory.swift` and `HelpUnit.swift` cite 4.7 and no 4.6; `GuideContent.swift` keeps 2.3, 2.5 and 2.6.
  - FLAG (outside radius): none; the help unit's three source files and its `Search.swift` are all the delta names.
  - FLAG (tombstone): none; searched `units/help` for `help#4.6` and `clause 4.6`.
  - What the three texts say, against the clauses and the code: `README.md:23` (`deploy`, `run-tests`, a `#!` line, Python/shell/JavaScript (Node)/Ruby/Swift, "Before, it opened as plain text") is true of 4.7; `README.md:84` is true; `VersionHistory.swift:34` is true; `GuideContent.swift:196` lists `sh bash zsh dash ksh fish` as shell, `node` as JavaScript, Ruby and Swift, as the table does. `README.md:54` ("an executable script ... as plain text") sits under the 1.5 release and was true then, so is not stale.

## Open
- `units/help/src/GuideContent.swift:198`: "Open files without an extension from Finder with **Open With ▸ Markdown Studio**" now names only files without an extension; before, "Open them" covered the plain-text, log and CSV files in the same sentence too. The Open With tip is also at `GuideContent.swift:63`, so nothing is lost; is the narrower wording meant?
- `specs/help/deltas/MS-5-supersede.md` says tier 3, "Product checks: none". The Guide paragraph says the colours follow the line "as you edit it", which only the app can show (document-files#4.8, hand check). Left to that delta's checks; noting it for whoever signs.
- `GuideContent.swift:196` says "A file with an extension always goes by its extension" and does not say that `Makefile`, `Dockerfile`, `Gemfile` and `Podfile` go by their whole names even with a `#!` first line (4.7). Not untrue; incomplete.
