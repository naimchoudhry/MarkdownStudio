---
clear: 1.2
spec: outline-folding
tier: 3
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [markdown-editing, rendered-pane]
evidence: tests/audit/outline-folding/
run: "cd units && swift test --filter 'MarkdownEditingAudit|RenderedPaneAudit'"
setup: none
---

# Outline folding

In the rendered pane of a Markdown document, every title starts a section that can be folded away, by hand or
by choosing an outline level that shows only titles. Folding only changes what is shown: the Markdown is never
changed, and nothing about folding is saved.

The examples use this document, written D below, and list its top-level blocks in order, with hidden blocks in
parentheses, `[folded]` for a folded title (`md-collapsed`) and `[titles]` for a title showing only its sub-titles
(`md-headings-only`):

```
intro

# A

text a

## A1

text a1

### A1x

x

# B

text b
```

Fully open, D shows: `intro | A | text a | A1 | text a1 | A1x | x | B | text b`.

Subjects: THE Markdown_Editor (the editor page's folding), THE Rendered_Pane, THE Outline_Menu (the toolbar's
Outline menu), THE View_Outline_Menu (View ▸ Outline).

### Requirement 1: Sections and folding by hand

- [1.1] THE Markdown_Editor SHALL treat each top-level heading (Title 1–6 directly in the document, not inside a
  list or quote) as the start of a section running to the next top-level heading of the same or a higher level
  (a smaller number), and SHALL mark it foldable (`md-foldable`). Blocks before the first heading belong to no
  section and are never hidden.
  - Must not: fold headings inside lists or quotes, or hide blocks that come before the first heading.
  - Example: in D, A's section is `text a | A1 | text a1 | A1x | x`; `intro` is in no section.
  - Example: `"# A\n\n- x\n  # not top\n\n> # quoted"`: only "A" is foldable.

- [1.2] THE Markdown_Editor SHALL show a fold arrow in the margin left of each foldable heading: pointing down and
  visible only while the pointer is over an open heading; pointing right and always visible for a folded heading or
  one showing only its titles. A folded heading's text is shown in the muted colour.
  - Must not: show an arrow for headings that can't fold, or hide the arrow of a folded heading.
  - Example: after folding A, its arrow points right and "A" is grey.

- [1.3] WHEN the user clicks a heading's fold arrow (a press left of the heading's text), THE Markdown_Editor SHALL
  fold the section if it was fully open; otherwise it SHALL open it fully, including every sub-section within it.
  The click SHALL NOT move the insertion point.
  - Must not: change the Markdown, the selection or the insertion point; leave sub-sections folded when opening a section.
  - Example: D, clicking A1's arrow → `intro | A | text a | A1[folded] | (text a1) | (A1x) | (x) | B | text b`.
  - Example: D at Title 1 Only (2.3), clicking A's arrow → `intro | A | text a | A1 | text a1 | A1x | x | B[folded] | (text b)`.

- [1.4] WHEN the user folds or opens a section by hand, THE Markdown_Editor SHALL report the outline state as -1
  (folded by hand), so the toolbar's Outline button is highlighted (2.6).
  - Must not: keep reporting the previous outline level after folding by hand.
  - Example: D, clicking A1's arrow → the posted state has `"outline":-1`.

### Requirement 2: Outline levels

- [2.1] THE Outline_Menu SHALL sit at the right edge of the formatting toolbar for Markdown documents (icon only,
  with the help "Show only titles up to a chosen level, or collapse and expand all sections") and hold: "Show
  Everything", a divider, "Title 1 Only", "Titles 1–2" … "Titles 1–6", a divider, "Collapse All Sections" and
  "Expand All Sections", with a check mark on the level being shown.
  - Must not: show the Outline menu for HTML pages (2.9), or check more than one level.
  - Example: after choosing Titles 1–3, the menu shows "Titles 1–3" checked.

- [2.2] THE View_Outline_Menu SHALL hold the items of `RenderedPaneMenus.outline`: Show Everything ⌃⌘0, Title 1
  Only ⌃⌘1, Titles 1–2 … 1–6 ⌃⌘2 … ⌃⌘6, Collapse All Sections and Expand All Sections, always enabled, acting on
  the front document window's rendered pane.
  - Must not: disable the items while the source pane has focus.
  - Example: pressing ⌃⌘2 in a Markdown window shows Titles 1–2, whichever pane has focus.

- [2.3] WHEN the user chooses Title 1 Only or Titles 1–N, THE Markdown_Editor SHALL show only the top-level headings
  of level N or less and blocks outside any section: headings above level N show only their sub-titles, and
  headings of level N and below are folded.
  - Must not: show body text inside sections, or headings deeper than level N.
  - Example: D at Titles 1–2 → `intro | A[titles] | (text a) | A1[folded] | (text a1) | (A1x) | (x) | B[titles] | (text b)`.
  - Example: D at Title 1 Only → `intro | A[folded] | (text a) | (A1) | (text a1) | (A1x) | (x) | B[folded] | (text b)`.

- [2.4] WHEN the user chooses Show Everything or Expand All Sections, THE Markdown_Editor SHALL open every section.
  - Must not: leave any section folded.
  - Example: D at Titles 1–2, then Show Everything → every block shown, nothing folded.

- [2.5] WHEN the user chooses Collapse All Sections, THE Markdown_Editor SHALL fold every heading, leaving visible
  only headings outside any other section and blocks outside any section.
  - Must not: show any heading that lies inside another heading's section.
  - Example: D → `intro | A[folded] | (text a) | (A1) | (text a1) | (A1x) | (x) | B[folded] | (text b)`.

- [2.6] THE Markdown_Editor SHALL report the outline being shown in its formatting state: 0 for everything, 1–6
  for an outline level, -1 after Collapse All Sections or folding by hand; and THE Outline_Menu's button SHALL be
  highlighted (accent tint) whenever it isn't 0.
  - Must not: highlight the Outline button while everything is shown.
  - Example: Titles 1–3 → `"outline":3`; Collapse All Sections → `"outline":-1`; Expand All → `"outline":0`.

- [2.7] WHEN the outline level changes, THE Markdown_Editor SHALL keep the section at the top of the view in place,
  scrolling its heading to the top if it would otherwise move above the view.
  - Must not: jump to the top of the document when the level changes.
  - Example: reading text under "B" far down D-like long document, choosing Title 1 Only leaves "B" at the top.

- [2.8] WHEN an outline command runs, THE Rendered_Pane SHALL NOT take keyboard focus, change the selection or
  change the Markdown, and it SHALL work while the pane is read-only. The exceptions, WHEN the command hides part
  of the rendered pane's selection:
  - WHEN the start of the selection is hidden, THE Markdown_Editor SHALL move the selection to an insertion point
    at the end of the nearest visible heading above it (the heading of the folded section that hid it), or, WHEN
    no heading above it is visible, to an insertion point at the start of the document.
  - WHEN the selection starts in visible text and only its end is hidden, THE Markdown_Editor SHALL collapse it to
    an insertion point at its start.
  - Must not: write Markdown, add an undo step or move focus to the rendered pane.
  - Must not: leave the rendered pane's selection inside hidden text, or drop it.
  - Example: typing in the source pane and pressing ⌃⌘1 keeps the insertion point in the source pane.
  - Example: D, the caret in "text a1" in the rendered pane, Title 1 Only → the caret is at the end of "A"; Show
    Everything → it stays at the end of "A".
  - Example: `"intro\n\n### C\n\ntext c\n\n# A\n\ntext a"` (the first heading is a Title 3), the caret in
    "text c", Title 1 Only → C and "text c" are hidden and no heading above them is visible, so the caret is at
    the start of the document, before the "i" of "intro".
  - Example: D, a selection from after "in" in "intro" to the middle of "text a", Title 1 Only → an insertion point
    after "in" in "intro" (the start of the selection, still visible).
  - Example: D, a selection from the middle of "A1" to the middle of "text a1", Titles 1–2 → an insertion point
    where the selection started in "A1".
  - Decided: 2026-12-01. WebKit can't keep a selection in hidden text, so the caret moves somewhere visible: the
    heading of the folded section that hid it (delta REV-1).
  - Decided: 2026-12-02. With no visible heading above the hidden selection, the caret goes to the start of the
    document; a selection whose start stays visible collapses to its start (delta REV-2).

- [2.9] WHILE the document is an HTML page, THE Outline_Menu SHALL not be shown and View ▸ Outline commands SHALL do
  nothing.
  - Must not: change the HTML page or its source.
  - Example: ⌃⌘1 in an HTML document's window changes nothing.

### Requirement 3: Folding over edits

- [3.1] WHEN the document is shown again after a change (rendered-editing#1.3), THE Markdown_Editor SHALL keep each
  heading's fold state, matching headings by level, text and how many headings of the same level and text come
  before; a heading whose text changed SHALL open.
  - Must not: open every section, or fold a different heading, when the document is shown again.
  - Example: D after Collapse All, then adding a paragraph at the end in the source pane → A and B stay folded.
  - Example: D after Collapse All, then renaming "# A" to "# A renamed" in the source pane → A opens (A1 stays
    folded): `intro | A renamed | text a | A1[folded] | (text a1) | (A1x) | (x) | B[folded] | (text b)`.

- [3.2] WHILE the user edits in the rendered pane, THE Markdown_Editor SHALL keep fold states and re-apply them as
  headings are added, removed or retyped; a new heading starts open.
  - Must not: reset fold states while the user types.
  - Example: D with A1 folded, typing in "text a" keeps A1 folded.
  - Example: D with A1 folded, turning "intro" into a Title 2 makes a new, open section.

- [3.3] THE Markdown_Editor SHALL NOT save fold state in the document or between openings of a window.
  - Must not: write fold state into the document's text.
  - Example: closing and reopening D shows everything.

### Requirement 4: Revealing and hidden content

- [4.1] WHEN another feature asks to reveal a block (find's current match: find-replace), THE Markdown_Editor SHALL
  open every heading that hides it, and report the outline state -1.
  - Must not: open sections that don't hide the block.
  - Example: D at Title 1 Only, revealing "x" → `intro | A | text a | A1 | text a1 | A1x | x | B[folded] | (text b)`.

- [4.2] WHILE a section is folded, THE Markdown_Editor SHALL keep its blocks in the document, so a selection across
  a folded section that is deleted deletes the hidden blocks too (undoable).
  - Must not: skip hidden blocks when deleting a selection that spans them.
  - Example: D with A1 folded, selecting from "text a" to "B" and pressing Delete removes A1, text a1, A1x and x.
