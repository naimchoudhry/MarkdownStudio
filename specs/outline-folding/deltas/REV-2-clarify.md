---
kind: clarify
ticket: REV-2
clauses: { clarify: ["2.8"] }
tier: 3
emergency: false
---

**Why:** the two open questions left by the REV-1 evidence for 2.8, decided by the spec owner on 2026-12-02.

- **No visible heading above a hidden selection:** when an outline level hides the rendered pane's selection and
  no heading above it is visible (for example the first heading is a Title 3 and Title 1 Only hides it), the
  selection moves to an insertion point at the start of the document. Before, the clause gave no target and the
  code left the selection in hidden text.
- **Selection only partly hidden:** a selection that starts in visible text and ends in hidden text collapses to
  an insertion point at its start, which is still visible. Before, the code left it as it was.

The clause is restated as two exceptions (start hidden; only end hidden) with Examples for both new cases.

**Expected radius:** markdown-editing (the editor page's folding script, `keepSelectionVisible`). No contract
change.

**Open question:** "the start of the document" is itself hidden when the document's first block is hidden (it
starts with a heading deeper than the outline level, such as `### C` under Title 1 Only, with no text before
it). The clause gives no visible target then; the Example uses a document with text before the first heading.
