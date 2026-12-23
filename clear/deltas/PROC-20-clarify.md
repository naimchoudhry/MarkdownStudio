---
kind: clarify
ticket: PROC-20
clauses: {}
emergency: false
files: [clear/VERSION, clear/bin/clear, clear/hazards.md, clear/roles/auditor-backward.md, clear/roles/drafter.md, clear/rules.md]
---

**Why:** the second of the three process changes that take Markdown Studio to CLEAR 0.8, which the owner asked for on
23 December 2026. PROC-19 took 0.8's rules for checks made by hand. This one takes its rules for deltas. PROC-21 follows,
with what 0.8 asks of the command itself and `clear: 0.8`. Until then the project follows 0.5.

**What this changes:**

- **The Fix delta** (from 0.6), `<ticket>-fix.md`, for a bug in code that breaks a clause as it is written. For one that a
  change adds, `clear/deltas` fails unless it names the clauses it fixes and nothing else, each live and worded as at the
  base; has a `**Missed:**` line; and comes with a test of the auditor's, added or changed, that cites each clause. Until
  now every bug fix was an Add.
- **Looks and Upkeep.** A Tier 2 or 3 change with no clause names its kind and ticket in each commit, `Kind: looks` or
  `Kind: upkeep` with `Ticket: MS-<n>`. `clear/deltas` fails such a commit when it names another kind or no ticket, or
  changes a spec, a contract, evidence, or a file tagged with a Tier 0 or 1 clause (no spec here is below Tier 2 today).
  `clear/approvals` reports one that changes a tagged file and has no backward check. A commit that names no kind is
  judged as before.
- **The hazard list.** `clear/hazards.md` is new: ten lines, nine of them from this app's own late faults, with the
  release or ticket that found each. A spec delta answers each one before Gate 1.
- **Check lanes.** Each clause on a delta's Product checks line says `run` or `eye` after it.
- Gate 1's task in `todo` counts the lanes and names the hazards left unanswered. `clear/approvals` reports both, and
  blocks nothing.
- **Notes cost no approval.** Whatever follows a `## Notes` heading in a delta is left out of the spec's fingerprint. A
  delta with no such heading is hashed as before, so no approval or report lapses through this. MS-4's
  Gate 1 was given again only because the answers to its findings had been added to its delta.
- **The contract comes before Gate 1.** `approve --gate 1` refuses a delta whose `**Contract:**` paragraph names, in
  backticks, a file that isn't there and never was. One that the change takes away is let through.
- The rules, the drafter's role and the backward check's role say all this. The rules also take two of 0.7's: a late fault
  is a missing clause until shown otherwise, and someone uses the built app around the change before Gate 2.
- `selftest` has 14 more trials for these.
- The command is now 0.5.0, as `clear/deltas` fails changes it let through before. Every report goes stale, as it did with
  PROC-19, and the 17 are run once, after PROC-21.

**Where this departs from CLEAR 0.8:**

- A Fix's test isn't shown by the command to fail on the old code, or the other tests to give the same results on both:
  that means building and running the evidence twice. The auditor shows the first, as before.
- 0.8 has `clear/deltas` check that each hazard has an answer, as a report only until a project has run it. Here
  `clear/approvals` reports it, as `clear/deltas` fails a change.
- 0.8 has three check lanes. The auditor's observation isn't used here (PROC-16), so there are two. `run` is for what a
  runner that drives the built app would settle. There is none yet, so a person makes both kinds by hand.
- A change with no delta and no kind is still let through, as a refactor: 0.8 allows those too.
- The owner's look at a Looks build leaves no record.

**Left for the owner to decide:** the hazard list. It was drafted from Version History, the MS deltas and the 2.1.1 build
fixes. Correct any line before signing, or later with a process delta. H10 is CLEAR's own: nothing here has checked those
settings yet.

**Compared on 23 December 2026**, the old command (PROC-19's, d4814ea) and the new one on the same files, in scratch
clones with no remote and without the hazard list, so that no real record was written:

- Five ranges of the project's history: 2.1.2, 2.1.3 and 2.1.4, each against the release before it, and d4814ea against
  2.1.4 and against 2.0. And eight changes: a clause with no delta, a delta with no Product checks line, a good one, one
  misnamed, one with the wrong ticket, one naming no such clause, an old delta edited, and a contract edited.
- For each: every spec's five fingerprints, every hand-check key, what seven checks say (ids, deltas, tags, roles, docs,
  hygiene and approvals), and what `todo`, `status`, `ledger` and `ids` print. The only differences are the ones this delta
  makes to deltas that give no lane: a line in `clear/approvals`, and the count in Gate 1's task.
- `selftest` passes all 76 trials, leaving nothing running.
- This change, committed as the toolsmith on d4814ea: d4814ea's copy of the command ran `check-pr`, which failed only
  `clear/process`, until the delta was signed in the clone by a name made up for it. Then all twelve checks passed.

**Expected radius:** the six files on the `files:` line, and this delta. Every report is stale through the command's
version. No spec, contract, evidence, code, hand check or approval changes.
