---
kind: clarify
ticket: PROC-7
clauses: {}
emergency: false
approved_by: Naim Choudhry 2026-12-10
---

**Why:** `clear report` wrote the report of one spec, or of every spec. Writing the reports of some specs meant a run
for each, and an audit target that several of them share ran again for each. After MS-1, MS-2, PROC-5 and PROC-6
(3c95830, 7 December 2026), 10 of the 17 specs were stale. One at a time, their reports took 30 target runs, though
only 10 targets were involved: about 47 min of tests by the target times PROC-5 measured, as MarkdownEditingAudit
and RenderedPaneAudit would have run 7 times each and HTMLEditingAudit 5 times. Writing every spec's report runs
each target once, but it would also have written over the records of the 7 specs that were current, and records are
never rewritten.

`clear report` now takes any number of specs, as in `clear report find-replace help`, and with none it still means
every spec. As `check-pr` has done since PROC-5, it collects the audit targets of the specs it reports on, builds once
and runs each target once, with one seed. It then writes each spec's report from the results of its own units'
targets only, so a report is the one that spec's own run would have written, and a test in another unit with the
same name can't pass or fail it. That's new for every spec's report too, which before was made from every target's
results. A spec named twice gets one report. A name that isn't a spec stops the command before anything runs. The
records, their keys and their contents don't change, and each is still its own commit on `clear-records`.
`CLEAR_LOG`, if set, holds the whole run.

`clear/VERSION` doesn't change, so no report goes stale.

**Measured:** the 10 stale specs' reports at 3c95830 on 7 December 2026, in one command in a detached worktree with
the package already built: 9 min 2 s, each of the 10 targets run once (seed 69918283351616). Every verdict was PASS,
some with BACKLOG, and `clear status` then showed all 17 specs current. HTMLEditingAudit took 306 s,
MarkdownEditingAudit 122 s, RenderedPaneAudit 53 s, SourcePaneAudit 20 s and the other six under 2 s each. The same
reports one at a time had been started first, in a fresh worktree, and were stopped after 7 min, still on
find-replace, the first of the 10, with nothing written. Before the real run, the old and new `clear report` ran side
by side in a clone with `swift` faked. For one spec they printed the same lines, with 1 build and 1 target run each.
Given html-pages, rendered-editing and html-pages again, the new one built once, ran each of the 3 targets once and
wrote 2 reports. Given a name that isn't a spec, it stopped before building.

**Expected radius:** `clear/bin/clear` only; no clause, contract or evidence changes.
