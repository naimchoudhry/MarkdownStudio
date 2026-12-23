---
kind: supersede
ticket: MS-5
clauses: { supersede: ["4.6"], add: ["4.7"] }
tier: 3
emergency: false
visible: true
---

**Why:** release 2.1.4 (build 13), for document-files' MS-5: a script with no extension is coloured by its `#!` line.
4.6's Examples name the newest release, 2.1.3 (12), so the new release makes them wrong. 4.7 keeps 4.6's rule with
Examples for 2.1.4 (13).

**Expected radius:** `help`: `VersionHistory.swift` gains the 2.1.4 section, and the tags citing 4.6 cite 4.7; the
guide's Text & Code Files section (`GuideContent.swift`) says that a script with no extension is recognised by its `#!`
line, where it says now that an executable script opens without colouring. No contract change. Outside the unit, the
version in `MarkdownStudio.xcodeproj` becomes 2.1.4 (13), and `README.md` gains 2.1.4 in What's new.

**Product checks:** none.
