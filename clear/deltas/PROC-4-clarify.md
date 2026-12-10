---
kind: clarify
ticket: PROC-4
clauses: {}
emergency: false
approved_by: Naim Choudhry 2026-12-10
---

**Why:** the owner's own checkout never had the commit hook on, so its commits carried no Role trailer and
`clear check-pr`'s roles check failed on each of them (PROC-3's a05971a was the latest). The shared config also held
`clear.role auditor`, which every checkout would inherit. On 6 December 2026 the owner had both fixed: the shared
setting is gone, and the owner's checkout sets `core.hooksPath`, `clear.role person`, `clear.tool` and `clear.model`
with `--worktree`, as CLEARView's does.

`clear/rules.md` now lists `person` among the roles a checkout can set, and the hook's comment says to enable it per
checkout with `--worktree`, as the rules do.

**Expected radius:** process files only; no clause, contract or evidence changes.
