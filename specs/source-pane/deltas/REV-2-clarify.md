---
kind: clarify
ticket: REV-2
clauses: { clarify: ["1.4"] }
tier: 2
emergency: false
---

**Why:** decision D8 from the rebuild review, decided by the spec owner on 2026-12-02. 1.4 said every change can
be undone but not how much one ⌘Z removes. The spec owner kept release 1.7's behaviour: a typing run
(consecutive typing with no pause, insertion-point move or other command) is undone and redone as one step, not
one keystroke at a time. The clause now says so, with Examples for one run and for two runs split by moving the
insertion point.

**Expected radius:** source-pane only (wording and Examples). No behaviour change: the rebuild and its evidence
already undo a typing run as one step. No contract change.
