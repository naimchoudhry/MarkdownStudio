---
kind: clarify
ticket: PROC-18
clauses: {}
emergency: false
files: [clear/bin/clear]
---

**Why:** `clear/bin/clear selftest` has failed 3 of its 54 trials since MS-4 superseded help#1.1 on 16 December 2026.
Its trials were written against that clause, so a trial test citing it cited a tombstone. PROC-17 recorded the failure
and left it for a change of its own. It comes first in the move to CLEAR 0.8, which the owner asked for on 23 December
2026, as the toolsmith's role file asks for the selftest to pass on every change to the command that follows.

**What this changes:**

- `selftest` takes the first live clause of the spec it uses, `help`, wherever a trial needs a clause the spec already
  has: a test that fails, a clause renumbered, a clause changed with no delta, a clause clarified, and the test that
  runs past the time limit. Today that is help#1.2. Superseding or retiring a clause no longer breaks the selftest,
  while the spec has a live one.
- Nothing else. The trials, what each expects and their number are as they were, and so are every check, record and
  verdict. The command stays 0.3.0, as no verdict can change, so no report goes stale.

**Where this departs from CLEAR 0.5:** nowhere.

**Left for the owner to decide:** nothing.

**Compared on 23 December 2026**, in scratch clones of the repository, each with a copy of the records and no remote,
so that no real record was written:

- On develop (c180e7a), where help#1.1 is a tombstone, the old command's `selftest` failed 3 of its 54 trials: "a test
  that fails", for `clear/evidence` and `clear/tags`, and "a clause changed with no delta", for `clear/ids`. The new
  one's passed all 54, in 462 s. The other 51 gave the same results from both.
- On 5ecb211, from before MS-4, where help#1.1 is live, the new command's `selftest` passed the same 54, in 455 s.
- Nothing was left running, and no temporary folder or worktree was left behind.
- This change, committed as the toolsmith on develop: develop's copy of the command ran `check-pr`, which failed only
  `clear/process`, on this delta and on `clear/bin/clear`, until the delta was signed in the clone by a name made up
  for it. Then all twelve checks passed.

**Expected radius:** `clear/bin/clear` and this delta. No spec, contract, evidence, code or record changes.
