---
kind: clarify
ticket: REV-1
clauses: { clarify: ["2.8"] }
tier: 3
emergency: false
---

**Why:** decision D2 from the rebuild review. "Must not change the selection" can't hold when an outline level
folds the section holding the rendered pane's caret: WebKit can't keep a selection in hidden text and drops it.
The spec owner chose to move the caret somewhere visible: an insertion point at the end of the heading of the
folded section that hid it.

**Expected radius:** markdown-editing (the editor page's folding script). No contract change.
