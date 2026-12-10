---
kind: clarify
ticket: PROC-2
clauses: {}
emergency: false
approved_by: Naim Choudhry 2026-12-10
---

**Why:** after the spec owner approved the rebuild's review (2026-12-02), the old `MarkdownStudio/` source folder,
kept only so builders could copy from it, is removed. `CLAUDE.md`'s doc paths now point at the help unit
(`units/help/src/`) and the app's composition root (`app/`).

**Expected radius:** process docs only; no clause, contract or evidence changes.
