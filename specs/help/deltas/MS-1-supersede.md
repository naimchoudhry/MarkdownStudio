---
kind: supersede
ticket: MS-1
clauses: { supersede: ["4.2"], add: ["4.4"] }
tier: 3
emergency: false
---

**Why:** release 2.1 (build 10), front matter (markdown-conversion and rendered-editing MS-1). 4.2's Examples name
the newest release, 2.0 (9), so a new release makes them wrong, and `clear ids` flags any change to a released
clause's text. 4.4 keeps 4.2's rule with Examples for 2.1 (10): the page starts with 2.1's section, and the
headings run 2.1, 2.0, 1.7, 1.5, 1.4, 1.3, 1.2, 1.1, 1.0. The spec's front matter moves to `clear: 0.2` (PROC-3).

**Expected radius:** `help`: `VersionHistory.swift` gains the 2.1 section, the tags citing 4.2 cite 4.4, and the
guide (`GuideContent.swift`) describes front matter in its existing sections. No contract change. Outside the units,
the release itself: the app's version in `MarkdownStudio.xcodeproj` becomes 2.1 (10), which help#4.3 reads and
4.4's Examples name, and `README.md` gains 2.1 in What's new, Features and How it works.

**The backward check** (`findings/MS-1.md`), answered by the drafter:
- *Flag, outside the radius (`project.pbxproj`, `README.md`):* both are the release, not a unit: the version 4.3
  reads, and the README's account of it. The expected radius now lists them.
- *Open, the release notes' claims:* Version History's text is release notes. Help clauses fix its form (4.4); its
  claims are evidenced where they are made, markdown-conversion#15.3 and rendered-editing#1.9.
- *Open, Examples that name the newest release:* stays the Gate 1 question below.

**The second backward review** (`findings/MS-1-2.md`), answered by the drafter:
- *Open, the release notes and the guide now speak of Select All, and of copying:* evidenced by
  rendered-editing#1.9; both now also say the panel's text is copied from the Markdown pane.

**Open question for Gate 1:** Examples that name the newest release make every release a supersede. An Example
that names no release ("starts with the running version's section") would let releases add a section without one.
