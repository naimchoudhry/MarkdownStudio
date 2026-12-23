---
kind: supersede
ticket: MS-5
clauses: { supersede: ["4.1"], add: ["4.7", "4.8"], clarify: ["4.2"] }
tier: 2
emergency: false
visible: true
---

**Why:** release 2.1.4 (build 13). The owner found on 2026-12-23 that a script with no extension, such as
`clear/bin/clear`, opens as Plain Text, without colours. That is 4.1 as written: the format came from the file's name
alone, and it must not look at the contents. So this is a change of behaviour, and not a bug in the code.

4.7 keeps 4.1's order, whole name and then extension, and adds one step for a name with no extension that the by-name
table doesn't hold: the interpreter that a `#!` first line names. 4.8 has the format follow the text, as 4.6 has it
follow the name. 4.2's Example names the new call, and its rule is as it was. The spec's front matter moves to
`clear: 0.5` (PROC-16).

**What was chosen, for Gate 1:**
- A name with an extension never takes its format from the text, known or not. 4.4 already says that an extension
  outside its table is Plain Text, and CLEARView's rule for its text pages (its viewer-window#5.17) is the same.
- The interpreter is read as the system reads it, the first word after `#!`, or what `env` is asked to run. CLEARView
  looks for "python" in any word of the line, so `#!/bin/sh python` is Python there by one reading; its own Example
  says so. Here it is a shell script, which is what runs.
- The interpreters are those whose language the tokenizer knows. Perl, PHP and the rest stay Plain Text.
- The format follows the text as it is typed, and not only when a file is opened.

**Contract:** `format(for:)` becomes `format(for:text:)`, so that no caller can leave the text out. Its one use outside
the unit is in `app/DocumentWindowView.swift`, and the evidence of 4.2 to 4.6 calls it, so the units package and the app
don't build until the builder and the auditor have followed. It is a contract change, so this isn't a small change:
Gate 1 comes before the build.

The contract's comment on `DocumentFormat`, which had the format come from the name alone, says what 4.7 says.

**After the first Gate 1:** the auditor found no contradiction, and asked five questions about 4.7's and 4.8's words,
which they now answer: the text is read as Unicode scalars, the digits are `0` to `9`, a word's last path component is
what follows its last `/`, `env` is that exact name, and an untitled document stays Markdown (4.2). The rule and every
Example approved then are as they were, and two Examples are new. The contract's comment changed with them, so Gate 1 is
asked for again.

**Expected radius:** `document-files`: `DocumentFormats.swift`, `ScriptInterpreter.swift` (new) and
`DocumentFilesUnit.swift`, with the tags citing 4.1; the auditor's `Formats.swift`, `Types.swift` and
`FormatOracle.swift`, with new files for 4.7 and 4.8. Outside the unit: `app/DocumentWindowView.swift` gives the
document's text, and is tagged 4.8; the version in `MarkdownStudio.xcodeproj`; `README.md`; and the help unit, under
its own delta. The formats that have a rendered pane don't change, so no window gains or loses one.

**Checked against the other clauses:** 4.2 (an untitled document is Markdown), 4.3 (every new result is of kind
`.text`), 4.4 and 4.5 (both tables come first, unchanged), 4.6 (a rename still works the format out again: `run.txt`
renamed `run` becomes Python by its first line), 1.5 (the byte order mark isn't in the text, so it can't hide a `#!`),
source-pane#1.8 (a change of language keeps the text, selection and undo history).

**Product checks:** document-files#4.8 (needs app: that the window's header and colours follow the text, as only the app
puts the format, the document and the pane together). What the format is for each text, before and after an edit, a
test can call.

**Release:** 2.1.4 (13), before the move to CLEAR 0.8 (the owner's choice, 2026-12-23).
