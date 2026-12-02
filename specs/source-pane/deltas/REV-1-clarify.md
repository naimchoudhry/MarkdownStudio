---
kind: clarify
ticket: REV-1
clauses: { clarify: ["1.6", "1.7", "3.4"] }
tier: 2
emergency: false
---

**Why:** decisions D1, D3 and D4 from the rebuild review.

- **1.6 (D4):** the clause gave the 12 pt inset alone, but release 1.7 draws the text 17 pt from the edges
  (inset 12 plus AppKit's 5 pt line padding). Keep 1.7's look: the clause now says 17 pt, and the contract names
  the padding (`SourcePaneLayout.linePadding`).
- **1.7 (D3):** "about 14% brightness" is the displayed sRGB value, not a device gray value. The code drew device
  gray 0.14, which measures about 0.187 on screen; the dark paper gets darker to meet the clause.
- **3.4 (D1):** scrolling to line 0 goes to the very top (offset 0), showing the top inset, as linked-scrolling#7.2.

**Expected radius:** source-pane only (contract constant added, no API change). The app composes the pane but
doesn't read these values.
