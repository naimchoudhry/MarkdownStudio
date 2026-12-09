---
kind: supersede
ticket: MS-3
clauses: { supersede: ["4.4"], add: ["4.5"] }
tier: 3
emergency: false
visible: true
---

**Why:** release 2.1.2 (build 11), for find-replace's MS-3: a regular-expression search stops after 5 seconds. 4.4's
Examples name the newest release, 2.1 (10), so the new release makes them wrong, and `clear ids` flags any change to a
released clause's text. 4.5 keeps 4.4's rule with Examples for 2.1.2 (11): the page starts with 2.1.2's section, and
the headings run 2.1.2, 2.1, 2.0, 1.7, 1.5, 1.4, 1.3, 1.2, 1.1, 1.0. The spec's front matter moves to `clear: 0.4`
(PROC-9).

**Expected radius:** `help`: `VersionHistory.swift` gains the 2.1.2 section, and the tags citing 4.4 cite 4.5. No
contract change. Outside the units, the release: the app's version in `MarkdownStudio.xcodeproj` becomes 2.1.2 (11),
which help#4.3 reads and 4.5's Examples name, and `README.md` gains 2.1.2 in What's new.

**The backward check** (`findings/MS-3.md`), answered by the drafter: no flags.
- *Open, the release text named fewer panes than the stop covers:* Version History, the guide and the README now name
  the Markdown pane, an HTML page's source, and text and code files.
- *Open, "searched for ever" is true of those panes only:* the text now says the patterns searched for ever "there".
  The rendered pane is left for a later ticket (find-replace's MS-3).

**Open question for Gate 1**, as in MS-1: Examples that name the newest release make every release a supersede. An
Example that names no release ("starts with the running version's section") would let a release add its section
without one.
