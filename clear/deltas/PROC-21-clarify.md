---
kind: clarify
ticket: PROC-21
clauses: {}
emergency: false
files: [clear/VERSION, clear/bin/clear, clear/environment.md, clear/models.yaml, clear/roles/auditor-backward.md, clear/roles/auditor-evidence.md, clear/roles/builder.md, clear/roles/drafter.md, clear/rules.md]
---

**Why:** the last of the three process changes that take Markdown Studio to CLEAR 0.8, which the owner asked for on
23 December 2026. PROC-19 took its rules for hand checks and PROC-20 its rules for deltas. This one takes what 0.8 asks
of the command itself, its context budgets and how clauses are worded, and sets `clear: 0.8`.

**What this changes:**

- **Ceilings.** A run is stopped once more than 64 processes run under it, or once it has filled more than 4 GB of disk
  (`CLEAR_MAX_PROCESSES`, `CLEAR_MAX_DISK_GB`). It ends what it started, writes no record, fails and says which ceiling.
  A cold build of the units and help's evidence reached 20 processes and 0.8 GB. PROC-10's fault, a copy of the command
  that started itself without end, would now be stopped within seconds.
- **One run to a folder.** `evidence`, `report`, `check-pr`, `selftest`, `approve`, `handcheck`, `renew`, `sign` and
  `worktree` take their checkout's lock. A second one in the same worktree waits a minute (`CLEAR_LOCK_WAIT`), then
  refuses and names the run that holds it. So an approval or a hand check made while a long report runs in the same
  folder may be refused, and is given again when the report ends. `status`, `todo` and the rest run beside it.
- **A run whose files change doesn't count.** `report` writes nothing when a spec's fingerprints differ after the evidence
  ran, and `check-pr` fails `clear/evidence` when any file differs.
- **A temporary folder for each run**, given to what it starts as `TMPDIR` and removed when it ends. Swift's
  `temporaryDirectory` ignores `TMPDIR`, which `selftest` found, so today's tests still write in the person's own
  temporary folder and remove what they wrote. The auditor's role now says to use the run's folder in what it next writes.
- **Context budgets** in `clear/models.yaml`: 100,000 tokens for a unit and 40,000 for regenerating a file, a token
  counted as four characters. They replace the builder's 200-line rule. Today 1 of 16 units is over, `markdown-editing`
  at about 115,000, and 7 of 54 files. `clear status` names them, and nothing fails on them. Splitting that unit would be
  a change of its own.
- **How clauses are worded** (from 0.6): a clause with a new ID is one EARS sentence with one SHALL. Clauses written before
  stand as they are. The drafter's role also says that a screen's decisions belong in a unit, and the backward check
  flags one that isn't.
- **`Definition` lines** (from 0.6) are part of their clause, so changing one needs a delta. Until now the command left them
  out. No clause has one yet.
- **`clear/environment.md`** gains that fact, and what MS-4 found, that macOS keeps ⌘? for itself: 0.8 has the drafter
  read that file before writing a clause about a screen.
- `selftest` has 83 trials, seven of them new: a definition changed with no delta (two checks), the temporary folder a
  test is given, the lock held and a run that only reads beside it, and each ceiling.
- `clear: 0.8`, and the command is 0.8.0. The subcommands, `capabilities` and `clear/todo.json` keep their
  shape, so CLEARView needs no change. Every report is stale, and the 17 are run once after this is committed.

**Where this departs from CLEAR 0.8:**

- The command stays a script in `clear/bin/`, with the project's facts in it. 0.8 prefers one installed and pinned.
- `check-pr` and `report` run in the checkout, not in a copy made for the run, which would build the units from nothing.
- Today's tests don't write in the run's folder, as above. macOS has an undocumented setting that would move them, but it
  doesn't work for a run inside another, and macOS locks the folder it makes, so the run couldn't remove it.
- The disk ceiling is the drop in the volume's free space, so another program that fills the disk counts too. The
  ceilings are read once a second while a program the run started is running.
- `clear/deltas` doesn't check how a clause is worded: 0.8 starts that as a report only, and Gate 1 reads each clause.
- No runner drives the built app, and the auditor's observations stay out (PROC-16). The 38 clauses with no evidence stay
  on the backlog (the owner's decision of 10 December 2026), which 0.8 allows at Tiers 2 and 3.
- 0.8's section on front ends (design tokens, a screen's states, pictures, devices, flows) isn't taken up, beyond the
  accessibility line of `clear/hazards.md`. CLEAR marks all of it as untried.

**Left for the owner to decide:** the two budgets, and the two ceilings. All four are starting values.

**Compared on 23 December 2026**, the old command (PROC-20's, 47d86e8) and the new one on the same files, in scratch
clones with no remote, so that no real record was written:

- Six ranges of the project's history and eight changes: every spec's fingerprints, every hand-check key, what seven
  checks say, and what `todo`, `status`, `ledger` and `ids` print. Nothing differs but the new last lines of `status`.
- A hand check, an approval, a signature, an auditor's sandbox, `evidence`, `report` for two specs and `check-pr` against
  2.1.4: the same results, and the same records but for their times and seeds.
- In use: with `evidence` running, a hand check in the same folder waited, refused and wrote nothing, `status` ran, and a
  hand check that waited longer was written once `evidence` ended. A file edited while `report` ran, and one added while
  `check-pr` ran, made each refuse as above.
- `selftest` passes all 83 trials, leaving nothing running.
- This change, committed as the toolsmith on 47d86e8: 47d86e8's copy of the command ran `check-pr`, which failed only
  `clear/process`, until the delta was signed in the clone by a name made up for it. Then all twelve checks passed.

**Expected radius:** the nine files on the `files:` line, and this delta. Every report is stale through the command's
version. No spec, contract, evidence, code, hand check or approval changes.
