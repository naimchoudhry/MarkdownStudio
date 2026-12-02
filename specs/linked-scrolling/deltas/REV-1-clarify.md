---
kind: clarify
ticket: REV-1
clauses: { clarify: ["7.2"] }
tier: 3
emergency: false
---

**Why:** decision D1 from the rebuild review. Scrolling to line 0 could mean the very top of the pane or line 0's
top edge, 16 pt down below the inset. The spec owner chose the very top. Fractions within a line still measure
from the line's top edge, as before.

**Expected radius:** source-pane (`scroll(toLine:)` in the source pane; source-pane#3.4 gets the same decision).
