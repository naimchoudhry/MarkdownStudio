---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 2
emergency: false
---
**Why:** adopting existing behaviour. These clauses describe how release 1.7 opens and saves files
(`MarkdownDocument.swift`), works out a file's format (`DocumentFormat.swift`), and reverts a tab's document
(`DocumentRevert.swift`, `RevertCommands` in `AppCommands.swift`), plus the document types in
`Support/Info.plist`, so the rebuilt app keeps reading and writing users' files exactly as before.

**Expected radius:** document-files (contract and implementation). Consumers of the contract: app/ (the
`DocumentGroup`, the File menu item, the status bar's accessory), document-window (the app maps `DocumentFormat`
to `WindowContentKind`), window-placement (open panel types, injected by app/), source-pane and syntax-colouring
(syntax language name), find-replace and linked-scrolling (the source pane's name, `DocumentFormat.name`).

**Open questions:**

1. **The UTF-8 byte order mark is lost (1.5).** `String(data:encoding: .utf8)` drops a leading BOM, and saving
   writes the text without it, so a file with a BOM loses it on the first save. This contradicts "files are
   saved back exactly as they were" (README, guide). Keep (1.5 as written) or preserve the BOM?
2. **Binary check only looks at the first 8 KB (1.2).** A file whose first NUL byte is later opens, with U+0000
   characters in the text, and can be saved back. Intended?
3. **Saving an opened non-Markdown file "as it was" (2.2)** relies on the document system writing back to the
   file's own type although `writableContentTypes` is only Markdown and Plain Text. What Save As… and
   Duplicate offer for, say, a `.swift` file wasn't checked; the clause only covers saving in place.
4. **`.env` naming (4.5).** A file named exactly `.env` is "Shell Script" (by name), but `prod.env` is
   "Environment" (by extension). Both colour as shell. Probably harmless, but inconsistent.
5. **Revert to Last Opened's File menu item is never disabled (5.4):** it beeps when there's nothing to revert,
   by design (menus don't observe the revert state). Recorded as is.
6. **Revert to Last Saved on a document saved automatically** is usually only a little way back (the guide says
   so). No change proposed.
7. **What "opened in this tab" means for a restored window:** the text recorded is the text when the window first
   appears, including windows restored at launch. Recorded as is.
