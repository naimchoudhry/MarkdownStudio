---
clear: 0.5
spec: document-files
tier: 2
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [document-files]
evidence: tests/audit/document-files/
run: "cd units && swift test --filter 'DocumentFilesAudit'"
setup: none
---

# Document files

How Markdown Studio opens and saves text files, which files it opens, what format each file is, and how a tab
reverts its document. Entry point: `DocumentFilesUnit` (`DocumentFilesEntryPoint`). Stored state (encoding,
content types, Info.plist document types) is in `units/document-files/contract/DocumentFilesContract.swift`.

### Requirement 1: Reading files

- [1.1] WHEN a file is opened, THE Document_Files SHALL decode its bytes as UTF-8 and give the document exactly
  that text, every character kept.
  - Must not: convert line endings, trim whitespace, normalise Unicode, or add or remove a final newline.
  - Example: bytes `61 0D 0A 62` → text "a\r\nb" (CR LF kept).
  - Example: bytes of "cafe\u{301} 🎉\n" (decomposed é) → the same scalars, still decomposed, final newline kept.
  - Example: an empty file (0 bytes) → "" and the document opens.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.2] WHEN a file's first 8,192 bytes (`DocumentTextEncoding.binaryProbeLength`) contain a NUL byte, THE
  Document_Files SHALL refuse to open it as binary (`DocumentReadFailure.binary`, reported to the user as
  `CocoaError.fileReadInapplicableStringEncoding`).
  - Must not: open a binary file with replacement characters, or one that could be saved back as garbage.
  - Example: a PNG header `89 50 4E 47 0D 0A 1A 0A 00 00 00 0D` → `.binary`.
  - Example: UTF-16LE "ab" (`61 00 62 00`) → `.binary`.
  - Example: 8,192 bytes of `61` followed by `00` → not refused by this rule (the NUL is past the probe); it
    decodes as valid UTF-8 to 8,192 "a" and one U+0000.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.3] WHEN a file's bytes are not valid UTF-8, THE Document_Files SHALL refuse to open it
  (`DocumentReadFailure.notUTF8`, reported as `CocoaError.fileReadInapplicableStringEncoding`).
  - Must not: guess another encoding (Latin-1, Mac Roman, UTF-16) and open the file.
  - Example: Latin-1 "café" (`63 61 66 E9`) → `.notUTF8`.
  - Example: a lone continuation byte `80` → `.notUTF8`.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.4] WHEN the item opened has no regular-file contents (such as a folder or a package), THE Document_Files
  SHALL refuse it (`DocumentReadFailure.noFileContents`, reported as `CocoaError.fileReadCorruptFile`).
  - Must not: open an empty document in its place.
  - Example: `decodeText(nil)` → throws `.noFileContents`.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.5] WHEN a file starts with the UTF-8 byte order mark (`EF BB BF`), THE Document_Files SHALL leave the mark
  out of the document's text and remember that the file had it (`DecodedDocumentText.hasByteOrderMark` from
  `decodeFile`), so that saving writes it back (2.4). Only the one leading mark is the byte order mark; anything
  after it is text (1.1).
  - Must not: refuse the file; show the mark in the document's text.
  - Example: bytes `EF BB BF 61` → text "a", `hasByteOrderMark` true; `decodeText` gives "a" too.
  - Example: bytes `61` → text "a", `hasByteOrderMark` false.
  - Example: bytes `EF BB BF` → text "", `hasByteOrderMark` true, and the document opens.
  - Example: bytes `EF BB BF EF BB BF 61` → text "\u{FEFF}a" (the second mark is a character of the text),
    `hasByteOrderMark` true.
  - Decided: 2026-12-01. Adopted from release 1.7.
  - Decided: 2026-12-02. The mark is kept: the text never shows it, but the document remembers it so that the file
    is saved back as it was (2.4); release 1.7 lost it on the first save (delta REV-2).

### Requirement 2: Saving files

- [2.1] WHEN a document is saved, THE Document_Files SHALL write its text as UTF-8 bytes, exactly, with nothing
  added but the byte order mark that 2.4 puts back.
  - Must not: add a byte order mark to a document that 2.4 doesn't cover, change line endings, or add a final
    newline.
  - Example: "a\r\nb" → bytes `61 0D 0A 62`.
  - Example: "" → 0 bytes.
  - Example: for any text that doesn't start with U+FEFF, `decodeText(encodeText(text)) == text`.
  - Example: `encodeText("a\r\nb", byteOrderMark: false)` → `61 0D 0A 62`, the same bytes as `encodeText("a\r\nb")`.
  - Decided: 2026-12-01. Adopted from release 1.7.
  - Decided: 2026-12-02. The only thing ever added is the byte order mark of a file that had one (2.4)
    (delta REV-2).
- [2.2] WHEN a document opened from a file is saved, THE Document_Files SHALL save it back to the same file name
  and type.
  - Must not: change its extension (to `.md` or `.txt`) or its contents' type.
  - Example: `script.swift`, edited and saved → still `script.swift`, still Swift source.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.3] WHEN a new (untitled) document is saved for the first time, THE Document_Files SHALL offer Markdown
  (`net.daringfireball.markdown`, the default, extension `.md`) and Plain Text (`public.plain-text`), in that
  order (`DocumentContentTypes.writableIdentifiers`).
  - Must not: offer any other type for a new document.
  - Example: a new document saved with the name "Notes" and the default type → `Notes.md`.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.4] WHEN a document read from a file that started with the UTF-8 byte order mark (1.5) is saved, THE
  Document_Files SHALL write the mark (`EF BB BF`, `DocumentTextEncoding.byteOrderMark`) and then the text's UTF-8
  bytes (`encodeText(_:byteOrderMark:)` with true); a document read from a file without the mark, and a new
  document, SHALL be saved without one.
  - Must not: drop the mark on save, write it twice, or give the mark to a file that didn't have it.
  - Example: a file `EF BB BF 61` opened, "b" typed at the end, saved → bytes `EF BB BF 61 62`.
  - Example: a file `61` opened, saved → bytes `61`. A new document "x" saved → bytes `78`.
  - Example: `encodeText("a", byteOrderMark: true)` → `EF BB BF 61`; `encodeText("", byteOrderMark: true)` →
    `EF BB BF`.
  - Example: for any bytes `d` that `decodeFile` accepts, with result `r`,
    `encodeText(r.text, byteOrderMark: r.hasByteOrderMark) == d`.
  - Decided: 2026-12-02. A file is saved back with or without its byte order mark, as it was opened, so files are
    saved back exactly as they were (delta REV-2).

### Requirement 3: Files the app opens

- [3.1] THE Document_Files SHALL accept, in the open panel and from Finder, the content types
  `DocumentContentTypes.readableIdentifiers`, in this order: `net.daringfireball.markdown`, `public.plain-text`,
  `public.text`, `public.source-code`, `public.script`, `public.shell-script`, `public.json`, `public.xml`,
  `public.yaml`, `com.apple.property-list`, `public.data`.
  - Must not: refuse a text file because its type isn't recognised; requirement 1 decides whether it opens.
  - Example: `readableContentTypes.map(\.identifier)` equals the list above.
  - Example: `~/.zshrc` (no recognised type, `public.data`) can be chosen and opens as a shell script.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [3.2] THE app's Info.plist SHALL declare the document types `DocumentTypeDeclaration.infoPlist`, all with role
  Editor: "Markdown Document" (`net.daringfireball.markdown`, rank Default), "Plain Text Document"
  (`public.plain-text`, Alternate), "Source Code and Text File" (`public.text`, `public.source-code`,
  `public.script`, `public.shell-script`, `public.json`, `public.xml`, `public.yaml`, `com.apple.property-list`,
  Alternate) and "Other File" (`public.data`, `public.unix-executable`, Alternate).
  - Must not: claim to be the default app for anything but Markdown.
  - Example: Finder's Open With for `README` (no extension) or an executable script lists Markdown Studio.
  - Example: double-clicking a `.md` file opens Markdown Studio when no other app is the user's choice.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [3.3] THE app SHALL import (not export) the Markdown type `net.daringfireball.markdown`, described as
  "Markdown Document", conforming to `public.plain-text`, with extensions md, markdown, mdown and mkd and the MIME
  type text/markdown.
  - Must not: declare the type as owned by the app.
  - Example: `notes.mkd` is a Markdown document.
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 4: File formats

- [4.1] SUPERSEDED by 4.7 on 2026-12-23 (delta MS-5)
- [4.2] WHEN a document has no file (untitled), THE Document_Files SHALL give it the Markdown format.
  - Must not: treat an untitled document as plain text.
  - Example: `format(for: nil, text:)` → `DocumentFormat.markdown`, whatever the text, "#!/bin/sh" among them.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [4.3] THE Document_Files SHALL give Markdown files the kind `.markdown` and HTML files (`.html`, `.htm`) the kind
  `.html`, both with a rendered pane, and every other format the kind `.text`, a single source pane.
  - Must not: give XHTML, XML or SVG files a rendered pane.
  - Example: `page.htm` → name "HTML", syntax "html", kind `.html`, `hasRenderedPane` true.
  - Example: `page.xhtml` → name "XHTML", syntax "html", kind `.text`.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [4.4] THE Document_Files SHALL map extensions to formats (name, syntax language) as follows; all are kind
  `.text` except as 4.3 says.

  | Extensions | Name | Syntax language |
  | --- | --- | --- |
  | md markdown mdown mkd | Markdown | none |
  | txt text | Plain Text | none |
  | log | Log | none |
  | csv | CSV | none |
  | tsv | TSV | none |
  | swift | Swift | swift |
  | py pyw | Python | python |
  | js mjs cjs jsx | JavaScript | javascript |
  | ts tsx mts cts | TypeScript | typescript |
  | json jsonc json5 geojson | JSON | json |
  | sh bash zsh command | Shell Script | shell |
  | fish | Fish Script | shell |
  | html htm | HTML | html |
  | xhtml | XHTML | html |
  | xml xsd xsl svg | XML | xml |
  | plist entitlements | Property List | plist |
  | css | CSS | css |
  | scss | SCSS | scss |
  | less | Less | less |
  | c | C | c |
  | h | C Header | c |
  | cpp cc cxx c++ | C++ | cpp |
  | hpp hh hxx | C++ Header | cpp |
  | m | Objective-C | objc |
  | mm | Objective-C++ | objc |
  | java | Java | java |
  | kt kts | Kotlin | kotlin |
  | cs | C# | csharp |
  | go | Go | go |
  | rs | Rust | rust |
  | rb rake gemspec | Ruby | ruby |
  | sql | SQL | sql |
  | yaml yml | YAML | yaml |
  | diff patch | Diff | diff |
  | toml | TOML | none |
  | ini cfg conf | Config | none |
  | env | Environment | shell |

  - Must not: map any extension not in the table to anything but Plain Text.
  - Example: `main.CPP` → C++, "cpp".
  - Example: `data.geojson` → JSON, "json".
  - Example: `notes.rtf` → Plain Text, none.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [4.5] THE Document_Files SHALL map whole file names (ignoring case) to formats as follows, before extensions.

  | File names | Name | Syntax language |
  | --- | --- | --- |
  | .zshrc .zprofile .zshenv .zlogin .zlogout .bashrc .bash_profile .bash_login .bash_logout .profile .aliases .env | Shell Script | shell |
  | makefile | Makefile | shell |
  | dockerfile | Dockerfile | shell |
  | gemfile podfile | Ruby | ruby |
  | package.swift | Swift | swift |
  | .gitignore .gitattributes .gitconfig .editorconfig .npmrc | Config | none |

  - Must not: apply a whole-name rule to a name that only ends with it.
  - Example: `/home/.env` → Shell Script, "shell"; `/home/prod.env` → Environment, "shell" (by extension).
  - Example: `Makefile` → Makefile, "shell"; `Makefile.bak` → Plain Text.
  - Example: `.GITIGNORE` → Config, none.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [4.6] WHEN a document is saved under, renamed to or moved to another name, THE Document_Files SHALL work out its
  format again from the new name, and the window SHALL follow it (see document-window#1.6).
  - Must not: keep the old format after the name changes.
  - Example: an untitled document (Markdown, two panes) saved as `notes.txt` → Plain Text, one pane.
  - Decided: 2026-12-01. Adopted from release 1.7.

- [4.7] THE Document_Files SHALL work out a document's format (`format(for:text:)`) from its file name: first its
  whole name in the by-name table (4.5), then its extension in the by-extension table (4.4), both ignoring case. For
  a name in neither that has no extension (`pathExtension` is empty), it SHALL be the format of the interpreter that
  the text's first line names, if that is in the table below; and in every other case Plain Text. The text is read as
  Unicode scalars, and its first line ends at the first line feed or carriage return. It names an interpreter only when
  its first two scalars are `#!`: the first of the words after them (words are parted by spaces and tabs), or, when
  that word's last path component (what follows its last `/`) is exactly `env`, the first word after it that neither
  starts with `-` nor holds `=`. The interpreter is that word's last path component, without any digits (`0` to `9`)
  and dots at its end, and is matched with its case.

  | Interpreter | Name | Syntax language |
  | --- | --- | --- |
  | python | Python | python |
  | sh bash zsh dash ksh | Shell Script | shell |
  | fish | Fish Script | shell |
  | node | JavaScript | javascript |
  | ruby | Ruby | ruby |
  | swift | Swift | swift |

  - Must not: let the text change the format of an untitled document (4.2) or of a name that has an extension or is in
    the by-name table; look past the first line; give a rendered pane because of the text; or change the text or the
    file because of its format.
  - Example: `/p/Package.swift` → Swift (by name); `/p/NOTES.MD` → Markdown; `/p/archive.tar.gz` → Plain Text
    (extension "gz"); each with any text.
  - Example: `/p/README` with "Read me\n" or "" → Plain Text.
  - Example: `/p/clear` with "#!/usr/bin/env python3\nimport os\n" → Python, "python", kind `.text`.
  - Example: `/p/run`, by its first line: `#!/bin/zsh -f`, `#! /bin/sh` or `#!/bin/sh python` → Shell Script;
    `#!/usr/bin/env -S LANG=C python3.12 -u` or `#!python3` → Python; `#!/usr/bin/env node` → JavaScript;
    `#!/usr/bin/perl`, `#!/usr/bin/env`, `#!/bin/BASH`, `#!` or ` #!/bin/sh` (a space first) → Plain Text; so do
    `#!/bin/sh/` (nothing follows the last `/`) and `#!/usr/bin/env2 python` (not `env`).
  - Example: `/p/run` with "#!/bin/sh\r\necho hi\r\n" → Shell Script; with "\n#!/bin/sh\n" → Plain Text.
  - Example: with the text "#!/usr/bin/env python3\n": `/p/run.txt` and `/p/run.prod` → Plain Text; `/p/run.sh` →
    Shell Script; `/p/Makefile` → Makefile; no file → Markdown; `/p/.run` (no extension) → Python.
  - Decided: 2026-12-23. The owner asked for `clear/bin/clear`, a Python script with no extension, to be coloured as
    Python. 4.1 had the format come from the name alone.
- [4.8] WHEN the text changes in a document whose name leaves its format to the first line (4.7: no extension, and not
  in the by-name table), THE Document_Files SHALL work out its format again from the text as it is, and the window
  SHALL follow it: the source pane's header names the new format, and the text is coloured in its language.
  - Must not: wait for a save or for the file to be opened again, or lose the undo history (source-pane#1.8).
  - Example: `/p/run` with "#!/bin/sh\n" → Shell Script; its first line edited to `#!/usr/bin/env python3` → Python; its
    first line deleted → Plain Text, and Undo → Python again.
  - Example: in the running app, opening `clear/bin/clear` from Markdown Studio's own folder shows the header "Python"
    and the script in Python's colours; deleting the first line shows "Plain Text" and no colours, and Undo brings both
    back. (Checked by hand in the running app.)
  - Decided: 2026-12-23. The format follows the text as it follows the name (4.6), so a new script is coloured as soon
    as its first line is typed, once the document has a name: an untitled one stays Markdown (4.2).

### Requirement 5: Revert to Last Opened

- [5.1] WHEN a document's tab first shows the document, THE Document_Revert SHALL record the document's text as
  that tab's "last opened" text; later calls SHALL NOT change it. Each tab (window) keeps its own.
  - Must not: update the recorded text on save, or share it between tabs.
  - Example: `documentDidOpen(with: "a")`, then `documentDidOpen(with: "b")` → `openedText` is "a".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [5.2] THE Document_Revert SHALL make Revert to Last Opened available only while a text has been recorded and
  the document's current text differs from it.
  - Must not: offer it before a text is recorded, or when the text is back to what was opened.
  - Example: opened "a", current "ab" → `canRevertToLastOpened` true.
  - Example: opened "a", current "ab" then edited back to "a" → false.
  - Example: nothing recorded → false.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [5.3] WHEN Revert to Last Opened is chosen while available, THE Document_Revert SHALL first ask for
  confirmation on the tab's window, with the message "Revert to the version you opened?", the text "All changes
  made since this document was opened in this tab are removed. You can undo this with Edit ▸ Undo." and the
  buttons Revert and Cancel; on Revert it SHALL replace the document's text with the recorded text as one change
  that Edit ▸ Undo undoes, and on Cancel leave the text unchanged.
  - Must not: change the text without confirmation, or make the revert impossible to undo.
  - Example: opened "a", current "abc", confirmed → text "a", outcome `.reverted`; Undo → "abc".
  - Example: opened "a", current "abc", cancelled → text "abc", outcome `.cancelled`.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [5.4] THE File menu SHALL have "Revert to Last Opened…" (⌥⌘Z) after the Save items, acting on the front tab's
  document (see document-window#5.1); WHEN it's chosen and Revert to Last Opened isn't available (or there is no
  document window in front), THE app SHALL beep and change nothing.
  - Must not: depend on the status bar being shown.
  - Example: front tab unchanged since opening, ⌥⌘Z → a beep, outcome `.unavailable`, no sheet.
  - Example: status bar hidden, front tab changed, ⌥⌘Z → the confirmation of 5.3.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [5.5] WHEN Revert to Last Opened asks for confirmation (5.3) and the tab has no window, THE app SHALL ask with an
  application-modal alert instead of a sheet, with the same message, text and buttons, and act on the answer as
  5.3 says.
  - Must not: revert without asking, or treat the missing window as Cancel without asking.
  - Example: opened "a", current "abc", the tab's window gone (the host has no window), Revert to Last Opened → an
    application-modal alert "Revert to the version you opened?" with Revert and Cancel; Revert → text "a",
    outcome `.reverted`; Cancel → text "abc", outcome `.cancelled`.
  - Decided: 2026-12-02. Adopted from the rebuild (backward-check flag): with no window to hold a sheet, the
    confirmation is still shown, as an app-modal alert (delta REV-2).

### Requirement 6: Revert to Last Saved and Browse All Versions

- [6.1] THE Document_Revert SHALL make Revert to Last Saved available only while the document has a file and has
  changes since it was last saved; choosing it SHALL run the standard File ▸ Revert To Saved, which asks for
  confirmation itself.
  - Must not: offer it for an untitled document, or for a saved document with no unsaved changes.
  - Example: saved file with unsaved changes → available; chosen → the system's Revert To Saved confirmation.
  - Example: untitled document with text → not available.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [6.2] THE Document_Revert SHALL make Browse All Versions… available while the document has a file; choosing it
  SHALL open the standard version browser for the document.
  - Must not: offer it for an untitled document.
  - Example: `notes.md`, unchanged since saving → available.
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 7: The status bar's Revert menu

- [7.1] WHILE a tab's document text differs from the text it opened with (5.1), THE status bar SHALL show a Revert
  menu at its right end; otherwise it SHALL NOT show it.
  - Must not: show the menu when a document has just opened, or keep showing it once the text is back to what
    was opened.
  - Example: open "a" → no menu; type "b" → menu; delete "b" → no menu.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [7.2] THE Revert menu SHALL be labelled "Revert" with the clock symbol (`clock.arrow.circlepath`), with the help
  tag "Revert this document to how it was when opened or last saved, or browse earlier versions", and hold, in
  order: Revert to Last Opened, Revert to Last Saved, a divider, Browse All Versions…; each item enabled by 5.2,
  6.1 and 6.2, worked out again whenever the text changes.
  - Must not: leave an item enabled after it stops being available.
  - Example: an untitled document changed since it opened → Revert to Last Opened enabled; Revert to Last Saved
    and Browse All Versions… disabled.
  - Decided: 2026-12-01. Adopted from release 1.7.
