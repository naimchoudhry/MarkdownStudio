# Findings: clear-rewrite-backward-1 (develop...HEAD) · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| units/document-files/src/MarkdownDocument.swift:53-60 | Decode bytes as UTF-8 text, nothing converted or trimmed | document-files#1.1 |
| MarkdownDocument.swift:56 | Refuse when a NUL is in the first 8,192 bytes (`.binary`) | document-files#1.2 |
| MarkdownDocument.swift:59 | Refuse invalid UTF-8 (`.notUTF8`), no other encoding tried | document-files#1.3 |
| MarkdownDocument.swift:54 | Refuse nil file contents (`.noFileContents`) | document-files#1.4 |
| MarkdownDocument.swift:58 | Drop a leading UTF-8 BOM | document-files#1.5 |
| MarkdownDocument.swift:40 | Report read failures as the stated CocoaError | document-files#1.2, #1.3, #1.4 |
| MarkdownDocument.swift:63 | Encode text as plain UTF-8, no BOM, no newline changes | document-files#2.1 |
| MarkdownDocument.swift:18 | New-document save types: Markdown then Plain Text | document-files#2.3 |
| MarkdownDocument.swift:14 | Readable types in the stated order | document-files#3.1 |
| MarkdownDocument.swift:7 | Markdown UTType imported, conforming to plain text | document-files#3.3 |
| Support/Info.plist (not in diff) | Four document types, ranks and roles; imported Markdown type | document-files#3.2, #3.3 |
| DocumentFormats.swift:10-20 | Format by whole name, then extension, else Plain Text; contents never read | document-files#4.1 |
| DocumentFormats.swift:11 | Untitled = Markdown | document-files#4.2 |
| DocumentFormats.swift:31,43,44 | Markdown/HTML get their kinds, XHTML/XML/SVG stay `.text` | document-files#4.3 |
| DocumentFormats.swift:26-69 | Extension table | document-files#4.4 |
| DocumentFormats.swift:72-88 | Whole-name table, whole-name match only | document-files#4.5 |
| app/DocumentWindowView.swift:39 | Format recomputed from the current file URL, window follows | document-files#4.6 |
| DocumentRevert.swift:18-20 | Record the opened text once per tab | document-files#5.1 |
| DocumentRevert.swift:28-31 | Revert to Last Opened available only when recorded and text differs | document-files#5.2 |
| DocumentRevert.swift:37-42; app/DocumentRevertHostAdapter.swift:25-33 | Confirm sheet (message, text, Revert/Cancel), replace text via binding (one undoable change), outcomes | document-files#5.3 |
| app/AppCommands.swift:93-111 | File menu item after Save items, beep when unavailable or no document | document-files#5.4 |
| DocumentRevert.swift:33,45-48; adapter:35-40 | Revert to Last Saved only with file and unsaved changes; runs standard revert | document-files#6.1 |
| DocumentRevert.swift:34,51-54; adapter:42 | Browse All Versions only with a file | document-files#6.2 |
| DocumentRevert.swift:23-26; app/DocumentWindowView.swift:177-180 | Revert menu shown in the status bar only while text differs | document-files#7.1 |
| DocumentRevert.swift:58-81 | Menu label, symbol, help, item order, enabled states | document-files#7.2 |

## Flags
- FLAG (untagged) `units/document-files/src/MarkdownDocument.swift:1`: tag cites document-files#2.2 (save back under the same name and type), but no code in the file does anything for it; it holds only because the unit adds nothing. Suggest: drop the tag or name the code that realises it.
- FLAG (untagged) `units/document-files/src/DocumentFormats.swift:1`: tag cites document-files#4.6, but the file only works out a format from a URL (4.1-4.5); the following of the name is in app/DocumentWindowView.swift:39.
- FLAG (untagged) `Support/Info.plist`: implements document-files#3.2 and #3.3 and has no clear-implements tag (the file is unchanged by this diff). Suggest: record the link somewhere the plist can carry it, or accept the audit test as the link.
- FLAG (no clause) `app/DocumentRevertHostAdapter.swift:31`: when the tab has no window the confirmation falls back to an application-modal alert (`runModal()`). 5.3 asks only for a sheet on the tab's window. Suggest: add a clause or remove the fallback.
- FLAG (evidence weaker than clause) `units/document-files/tests/audit/document-files/Saving.swift:79`: document-files#2.2 has only a `.disabled("BACKLOG")` test, so no enabled evidence. 
- FLAG (evidence weaker than clause) `units/document-files/tests/audit/document-files/Revert.swift:222,309,349`, `Types.swift:82,107`, `Formats.swift:274`: for 5.4, 7.1, 7.2, 3.2, 3.3 and 4.6 the enabled tests cover the model, constants and plist declarations only; the menu position, the beep, the status-bar placement and the window following the new format are in disabled BACKLOG tests. A broken menu position or a window that keeps its old panes would still pass.

## Open
- 1.5: dropping the BOM means a file with a BOM is saved back without it (2.1 says nothing added, nothing removed). The spec already lists this under adopt.md open questions; no action here.
- 3.2: is "Other File" with `public.unix-executable` (not in 3.1's readable list) meant to be readable from the open panel too?
