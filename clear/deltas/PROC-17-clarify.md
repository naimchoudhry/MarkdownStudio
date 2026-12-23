---
kind: clarify
ticket: PROC-17
clauses: {}
emergency: false
files: [clear/models.yaml]
---

**Why:** the owner asked on 23 December 2026 for Markdown Studio to colour scripts that have no extension, such as
`clear/bin/clear` (MS-5, 2.1.4), and for the move to CLEAR 0.8 after it. The session the work was asked for in runs on
claude-opus-5-6, which `clear/models.yaml` doesn't approve for any role. Before anything was drafted the owner was
given three ways on: do the work on claude-opus-5-5, approve claude-opus-5-6 first, or work on it unapproved, which
`clear/provenance` would only report. They chose to approve it first.

**What this changes:**

- `clear/models.yaml` approves claude-opus-5-6 with "Claude Code (desktop app)" for the drafter, the builder and the
  toolsmith, the roles that entry gives claude-opus-5-5 and claude-fable-5-2. Both stay approved.
- It isn't approved for sub-agents ("Claude Code (desktop app), sub-agent"), which this work doesn't need, or for the
  auditor, which stays on claude-sonnet-5-5 in a session of its own. So no model checks work it did itself.
- Nothing else: the command and its version (0.3.0), the rules, the records and the verdicts of every other check are
  as they were.

**Where this departs from CLEAR 0.5:** nowhere. 0.5 asks for a new auditor model to be qualified, not a new drafter,
builder or toolsmith: a person approves the drafter's work at Gate 1, and the auditor's evidence judges the builder's.

`clear/provenance` reads `clear/models.yaml` as the change has it, so this delta approves the model of the commit that
adds it. The process owner's signature is what stands behind that. No other commit is made on claude-opus-5-6 before
this delta is signed.

**Left for the owner to decide:**

- Whether claude-opus-5-5 and claude-fable-5-2 stay approved once claude-opus-5-6 is in use. This leaves them.
- Whether to sign this while the selftest fails, as the toolsmith's role file asks for it to pass. Mending it changes
  the command, so it is a process change of its own, in which the selftest would pick a live clause itself.

**Tried on 23 December 2026:** the command is unchanged, so there was no old and new command to compare. In a scratch
clone of develop (4d676ab), with a copy of the records and no remote, so that no real record was written:

- Before this change, `clear/provenance` listed a toolsmith's commit on claude-opus-5-6 as not approved.
- With this change committed and unsigned, `clear/provenance` passed it, and `clear/process` failed on this delta and on
  `clear/models.yaml`.
- With this delta signed in the clone, by a name made up for it, all twelve checks of `check-pr` passed.
- `clear/bin/clear selftest` failed 3 of its 54 trials, and the same 3 on a clone of develop without this change, where
  all 54 gave the same results. This change isn't the cause: the selftest writes its trials against help#1.1, which
  MS-4 superseded on 16 December 2026, so a trial test citing it cites a tombstone. The trials are "a test that fails",
  for `clear/evidence` and `clear/tags`, and "a clause changed with no delta", for `clear/ids`.

This section, and the question above of signing while the selftest fails, were written after those runs, so the delta
the clone signed differs from this one in them alone.

**Expected radius:** `clear/models.yaml` and this delta. No spec, contract, evidence, code or record changes.
