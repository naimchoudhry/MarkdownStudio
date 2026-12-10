---
kind: clarify
ticket: PROC-3
clauses: {}
emergency: false
approved_by: Naim Choudhry 2026-12-10
---

**Why:** on 6 December 2026 the owner renumbered CLEAR so that its version shows it is still an experimental
draft: 1.0 to 1.3 are now 0.0 to 0.3. Markdown Studio follows CLEAR 1.2, which is now 0.2. No rule changed, and
moving to 0.3's rules would be a change of its own.

`clear/rules.md`, `clear/VERSION`, the drafter's front matter template and the reports `clear report` writes now
name CLEAR 0.2. The `clear` command's own version stays 0.1.0, which isn't tied to CLEAR's.

Left as they are: each spec's front matter (`clear: 1.2`), which moves to `clear: 0.2` with that spec's next
delta; PROC-1, the specs' adopt deltas and `docs/clear-rewrite-notes/`; and the reports on `clear-records`, which
say what was true when they were written.

**Expected radius:** process files only; no clause, contract or evidence changes. Every report goes stale, as
`clear/VERSION` is part of each report's environment fingerprint, until `clear report` runs again.
