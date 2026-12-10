---
kind: clarify
ticket: PROC-10
clauses: {}
emergency: false
approved_by: Naim Choudhry 2026-12-10
---

**Why:** PROC-9 made `check-pr` run the base's copy of `clear/bin/clear` when a change edits it, so that a change
can't choose the checks that judge it. To tell, `base_command` compared the base's copy with the working tree's, not
with the copy that's running. So the base's copy, once running, found the working tree's still different and started
the base's copy again, and that copy did the same, without end. No one met it until a base had PROC-9's command: on
9 December 2026, `check-pr --base 6ff2db9` on a trial commit of PROC-11 started about 10,000 copies, each waiting on
the next, for 1 hour 41 minutes, until macOS refused to start another process ("Resource temporarily unavailable").
CLEARView's PROC-12 ported the same code.

**What this changes:**

- `clear/bin/clear`: `base_command` compares the base's copy with the copy that's running. Run for a change, the
  base's copy finds itself and runs the checks; any other copy still hands over to the base's. `--own` is as it was.
- A base whose copy still has the old comparison, from PROC-9's commit 27699b2 up to this one, isn't started:
  `check-pr` stops with an error and says how to run that copy with `--own`, which skips the step in it, so its
  checks still judge the change.
- No new command version: no report's verdict can change, so every report stays current.

**Where this departs from CLEAR 0.4:** nowhere. `check-pr` now does what PROC-9 says it does.

**Compared:** before this change, on a trial commit that edits the command, `check-pr --base 6ff2db9` started 13
copies of itself in 0.8 seconds, when a cap of 12 processes stopped it. With this change:

- Judging PROC-11, this change's copy, run as the base's, found itself and ran the checks once: every check passed,
  with at most two copies running.
- Against 6ff2db9, this change's copy and PROC-11's stop with the error and the two commands, and start nothing.
- 6ff2db9's copy, run with `--own` as the error says, judged this change: every check passed, and `clear/process`
  lists this delta among those waiting to be signed. This change's own copy, with `--own`, agreed.
- With the command unchanged, `check-pr` runs its checks itself, as before.
- The error finds 27699b2's and 6ff2db9's copies here and CLEARView's at a6d7fbf, and none from before PROC-9 (cb07b94
  here, CLEARView's main) or with this change.
- All on the system's Python, 3.9.6.

**Expected radius:** `clear/bin/clear` and this delta. No spec, contract, evidence or code changes.
