# Findings: MS-5 · 2026-12-23
Auditor: claude-sonnet-5-5 in Claude Code, fresh session (backward phase)

Scope: `git diff HEAD` on `develop` (HEAD 0b6263d) plus the untracked files `git status --short` lists. This file covers
`document-files`; the help side is in `specs/help/findings/MS-5.md`.

How I checked: read the clauses, both deltas and every changed file; compared `ScriptInterpreter.swift` with 4.7
sentence by sentence; ran the audit target (`DocumentFilesAudit`, 166 tests, all pass) in a copy of the unit under
`/private/tmp/claude-501/ms5-audit/` (nothing built or run in the checkout); put 42 changes into the copy's sources, one
at a time, and ran the audit target against each (list under "Evidence" below). I did not build or run the app, so
`app/DocumentWindowView.swift` was read, not run.

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| units/document-files/src/ScriptInterpreter.swift:7-9 | `format(ofScript:)` gives the table's format for the interpreter the text's first line names, else nil | document-files#4.7 |
| units/document-files/src/ScriptInterpreter.swift:17 | A first line names an interpreter only when the text's first two Unicode scalars are `#` `!` | document-files#4.7 |
| units/document-files/src/ScriptInterpreter.swift:18 | The first line ends at the first line feed or carriage return (scalars, so CR LF is two) | document-files#4.7 |
| units/document-files/src/ScriptInterpreter.swift:19-25, 38 | Words are parted by space and tab only, any number of them | document-files#4.7 |
| units/document-files/src/ScriptInterpreter.swift:27, 40-42 | The interpreter is the first word's last path component (what follows its last `/`, so empty after a trailing `/`) | document-files#4.7 |
| units/document-files/src/ScriptInterpreter.swift:28-33 | When that component is exactly `env`, the interpreter is the first later word that neither starts with `-` nor holds `=`; none left gives nil | document-files#4.7 |
| units/document-files/src/ScriptInterpreter.swift:34 | Digits `0`-`9` and dots at the end of the name are dropped (by Character, which gives the same result as by scalar for every name that can match the table: a Prepend scalar before a digit stops the strip, and the name then fails the table either way) | document-files#4.7 |
| units/document-files/src/ScriptInterpreter.swift:44-56 | The table: python, sh bash zsh dash ksh, fish, node, ruby, swift, with the names, syntax languages and kind `.text` the clause's table gives; matched case-sensitively | document-files#4.7 |
| units/document-files/src/DocumentFormats.swift:15-27 | nil URL is Markdown; then whole name, then extension (both lowercased); then, only when `pathExtension` is empty, the interpreter step; else Plain Text | document-files#4.2, 4.7 |
| units/document-files/src/DocumentFilesUnit.swift:36-38 | `format(for:text:)` forwards to `DocumentFormats` | document-files#4.7 (4.2 for nil) |
| units/document-files/contract/DocumentFilesContract.swift:120-121, 230-232 | Signature `format(for:text:)`; comments say what 4.7 says | document-files#4.7 |
| app/DocumentWindowView.swift:67-70 | `format` is worked out from `fileURL` and `document.text` each time the body runs, so it follows every edit and every rename | document-files#4.8, 4.6 |
| app/DocumentWindowView.swift:114-118 | A change of `format` (Equatable) re-runs `layout.configure(formatName:kind:)` and keeps the find target on the source pane for formats without a rendered pane | document-files#4.8; document-window#1.6 |
| app/DocumentWindowView.swift:78, 103, 171, 179 | Find bar, scroll-link control, source header and `syntaxLanguage` of the source pane read the new `format`; the pane takes a language change in place (`units/source-pane/src/SourceEditor.swift:157-160`, unchanged) | document-files#4.8; source-pane#1.8 |
| MarkdownStudio.xcodeproj/project.pbxproj | `MARKETING_VERSION` 2.1.3 to 2.1.4 and `CURRENT_PROJECT_VERSION` 12 to 13, both configurations; no new file reference (the units are SwiftPM targets) | delta MS-5 radius (release 2.1.4 (13)) |
| README.md:22-24, 84 | 2.1.4 in What's new; a sentence added to "Text and code files too" | delta MS-5 radius; true of 4.7 (see the help findings for the version-history wording) |
| specs/document-files/requirements.md | 4.1 marked SUPERSEDED by 4.7; 4.2's Example names the new call; 4.7 and 4.8 added; front matter `clear: 1.2` to `0.5` | the delta (front matter named there, PROC-16) |
| units/document-files/tests/audit/** | Tests and oracles for 4.2-4.8 follow the new call; new files for 4.7 and 4.8 | the delta's radius |

## Flags
- FLAG (evidence weaker than clause) `units/document-files/tests/audit/document-files/Interpreters.swift:261` (`interpreterEnvForms`), `InterpreterOracle.swift:77`: 4.7 skips every word after `env` that "holds `=`", wherever the `=` is. No test has an `env` option word whose first scalar is `=` (`#!/usr/bin/env =x python3` should be Python). I changed `option.contains("=")` to `option.contains("=") && option.first != "="` in my copy (`ScriptInterpreter.swift:30`) and all 166 tests still passed. Words with `=` inside or at the end (`A=b`, `x=`, `python=3`) are covered. Suggest: add `=x`, `=`, and `=/usr/bin/x` to the env option cases, and `=` to `ShebangGenerator.envOptions` (`ShebangGenerator.swift:13`).
- No other flags. In detail:
  - FLAG (no clause): none found. Every behaviour in `ScriptInterpreter.swift`, `DocumentFormats.swift` and `DocumentWindowView.swift:67-70` maps to 4.7 or 4.8. The code has no retry, cache, option, fallback or logging; there is no memory between calls, and the first line is the only text read.
  - FLAG (untagged): none. `ScriptInterpreter.swift` tags 4.7 only; `DocumentFormats.swift` 4.2, 4.3, 4.4, 4.5 and 4.7; `DocumentWindowView.swift` 4.6 and 4.8 (one clause per line). See Open for `DocumentFilesUnit.swift:8`.
  - FLAG (outside radius): none. The 23 changed paths all lie inside the radius each delta lists (the unit's files, `app/DocumentWindowView.swift`, the project's version, `README.md`, the help unit under its own delta, the tests and specs).
  - FLAG (tombstone): none. No test, tag or comment cites 4.1 (searched `units/` and `app/` for `#4.1`, `clause 4.1`, and `format(for:` with no `text:`); the old 4.1 tests were retitled 4.7.

## Evidence: which broken copies the tests caught
Each row is one change to the sources in the copy, with the whole `DocumentFilesAudit` target run against it. 42 copies:
- Caught (39 of 42): line end at LF only; at CR only; leading blank lines allowed; space before `#!` allowed; BOM skipped; `#!` read as Characters (`hasPrefix`) so a mark after `!` hides it; interpreter step for any extension; interpreter step before the by-name table; by-name table matched with case; untitled document reads the text; interpreter used on the last word; any word of the line (CLEARView's reading); first path component instead of last; trailing-slash word taking the previous component; `env` matched by prefix; `env` matched ignoring case; digits stripped before the `env` check; `env` with no word after it falling back to a table name; `env` options not skipped for `-`; `env` words with `=` not skipped; every word after `env` skipped but a table name; Unicode digits stripped; dots not stripped; only dots stripped; digits stripped from the whole name; name matched ignoring case; fish as Shell Script; perl added; ksh dropped; dash dropped; Python renamed; node renamed; swift's language changed; shell's kind made markdown; non-breaking space made a separator; only the first 1,000 scalars read; first result remembered per URL (memory between calls); no-extension judged by "no dot in the name" and by "no dot after the first character".
- Not caught (3 of 42): the `=`-first-scalar change above, which is a real gap. The other two do the same as the original code, so no test could catch them: swapping the extension step and the interpreter step (the extension table has no empty key, so the order can't matter), and a per-URL memo I wrote that never stored anything.
- Not tried: the app. `app/DocumentWindowView.swift` is not in the units package and I did not build the app. Nothing automated would notice `text:` being passed as `""` or a stale string at `DocumentWindowView.swift:69`, or `.onChange(of: format)` being removed; 4.8's window behaviour rests on the two NOT RUN hand checks (`FormatFollowsText.swift:195`, `:203`), which are declared `clear-needs: app`.

## Open
- `specs/document-window/requirements.md:51-52` (1.6) says the window shows the new format's panes, header and name "because its name changed (document-files#4.6)". 4.8 now asks the window to follow a change of the text as well, and the delta adds no document-window clause. Is 1.6 meant to cover text changes, or does 4.8 stand alone for the window (as the code does it, through the same `onChange(of: format)`)?
- `units/document-files/src/DocumentFilesUnit.swift:8` tags 4.8, but the file only forwards `format(for:text:)`; the window's following of the text is in `app/DocumentWindowView.swift`. Same style as the old 4.1 tag on this file. Keep, or drop the 4.8 tag here?
- 4.8's `Must not` says the text, selection and undo history are kept, with a reference to source-pane#1.8. The code relies on `SourceEditor.swift:157-160` taking a language change in place; I read that and did not run it. Only the hand check covers it.
- `DocumentWindowView.swift:70, 78, 103, 115, 171-179` read `format`, so `format(for:text:)` runs about ten times per body, and for a name with no extension that the tables don't know each run reads the first line. No clause bounds the time and the tests read a 2,000,000-scalar first line without trouble; I measured nothing in the app.
- A name with no extension that is in the by-name table (`Makefile`, `Dockerfile`, `Gemfile`, `Podfile`) keeps its table format even when its first line is `#!`. 4.7 says so and the tests cover it (`Makefile` with a Python line); the Guide says "A file with an extension always goes by its extension" and does not mention these names. Noting it, not a defect of the code.
