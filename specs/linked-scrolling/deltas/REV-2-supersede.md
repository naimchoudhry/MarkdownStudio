---
kind: supersede
ticket: REV-2
clauses: { add: ["2.4", "2.5"], clarify: ["1.5", "3.1"], supersede: ["2.3"] }
tier: 3
emergency: false
---

**Why:** the spec owner's review decision of 2026-12-02 (`docs/clear-rewrite-review.md`; adopt.md open question 1).
The guide says the linking choice "is remembered for all documents", but each open window kept the state it read
when it opened.

- **2.3 → 2.4, 2.5:** 2.3 covered both the linked state and the anchor. The linked state is now one for the whole
  app (2.4): turning linking on or off in any window changes every open window at once and windows opened later,
  and persists across launches. The anchor keeps 2.3's per-window rule unchanged (2.5); the decision names only the
  linked setting.
- **3.1:** a window that becomes linked because of another window's change aligns once, to its own anchor, as if it
  had been linked itself.
- **1.5:** ⌥⌘L in a window with no rendered pane now also links or unlinks the open two-pane windows.

Controllers share the setting when made from the same user defaults; the evidence can make two controllers on one
defaults suite and observe both. The contract's API is unchanged; its documentation of `makeController` and
`setLinked` now states the sharing.

**Expected radius:** linked-scrolling (`ScrollSync`: follow changes made by other controllers on the same defaults,
and align when one turns linking on; the toolbar control already observes `isLinked`). app/ (no change expected:
each window already makes its controller from the shared defaults; `DocumentWindowEntry.swift` and the unit's
`src/` cite the tombstoned linked-scrolling#2.3 and must cite 2.4/2.5 instead). Evidence citing 2.3 moves to 2.4
and 2.5. No other unit reads the linked setting.
