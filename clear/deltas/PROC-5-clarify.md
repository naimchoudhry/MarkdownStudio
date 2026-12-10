---
kind: clarify
ticket: PROC-5
clauses: {}
emergency: false
approved_by: Naim Choudhry 2026-12-10
---

**Why:** `clear check-pr` ran the evidence once for each spec it checked, so an audit target that several of those
specs share was run again for each of them. MS-2's check against b602c3c (7 December 2026) checked 9 specs with 29
target runs, though only 10 targets were involved, and took 48 min 44 s. HTMLEditingAudit (about 5.3 min a run) ran
5 times, and MarkdownEditingAudit (about 2 min) and RenderedPaneAudit (about 0.9 min) ran 7 times each.

`check-pr` now collects the audit targets of every spec it checks, builds once and runs each target once, with one
seed. It then judges each spec on the results of its own units' targets only, as each spec's own run did before: a
test in another unit with the same name can't pass or fail it. The checks, the specs and the verdicts don't change,
and neither do the printed lines, though the evidence lines now come together once the run ends.
`CLEAR_LOG`, if set, now holds that whole run instead of the last spec's.

`clear evidence` and `clear report` work as they did. `clear/VERSION` doesn't change, so no report goes stale.

**Measured:** the same check, MS-2 against b602c3c, on branch `proc-5-check-pr` on 7 December 2026, with the package
already built (its first build took 24 s): 9 min 6 s, against 48 min 44 s. It checked the same 9 specs, ran each of
the 10 targets once and passed ids, deltas, tags, roles and evidence (seed 139814276315672). HTMLEditingAudit took
307 s, MarkdownEditingAudit 122 s, RenderedPaneAudit 53 s, SourcePaneAudit 20 s and the other six under 2 s each.
Before that, the old and new `check-pr` ran side by side with `swift` faked, on passing results and on failing,
skipped, missing, hung and crashed ones: they printed the same lines, with 10 target runs and 1 build instead of 29
and 9.

**Expected radius:** `clear/bin/clear` only; no clause, contract or evidence changes.
