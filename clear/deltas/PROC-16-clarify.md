---
kind: clarify
ticket: PROC-16
clauses: {}
emergency: false
files: [clear/VERSION, clear/bin/clear, clear/roles/drafter.md, clear/rules.md]
---

**Why:** PROC-12 to PROC-15 brought in what CLEAR 0.5 asks of this project's process: the toolsmith and approvals as
records, the interface and a time limit for every run, product checks and trial builds, and the matrix. This change
moves the project to 0.5. `clear/VERSION` says so, `rules.md` follows it, and what this project does differently is
written down in one place.

**What this changes:**

- `clear/VERSION`: `clear: 0.5` and `command: 0.3.0`. Every report records both, `capabilities` prints them, and
  `clear/interface` holds the command to 0.5's interface as the version it names.
- `rules.md`: the project follows CLEAR 0.5, and the command keeps what 0.5 asks. A new section, "Where this
  project departs from CLEAR 0.5", says which of the twelve checks run, under which names, and which only report; which
  subcommands are left out; and that the auditor's observations are left out.
- `clear/roles/drafter.md`: a new spec's front matter says `clear: 0.5`. No spec's `clear:` line changes here: each
  moves to 0.5 with its spec's next delta, as the drafter's role file says. Today 12 specs say `clear: 1.2`, the
  name 0.2 had before the renumbering, 3 say 0.2 and 2 say 0.4. No check holds a spec to its line.
- The command's description and the interface's note say 0.5. Nothing else in the command changes.

**CLEAR 0.5's subcommands here:**

| Subcommand | Here |
|---|---|
| `status`, `fingerprint`, `ids`, `evidence`, `report`, `check-pr`, `capabilities`, `selftest` | Present: the eight 0.5 requires, which `clear/interface` holds the command to (PROC-13) |
| `radius`, `ledger`, `worktree auditor`, `approve`, `handcheck` | Present, as before |
| `todo`, `sign` | Present (PROC-11, PROC-12) |
| `matrix --release <tag>` | Present (PROC-15) |
| `examples <spec>` | Left out: each Example is a line of prose, and the spec's oracles are Swift tests that the command can't call one by one. Until Examples can be run, the person checks each Example against the other clauses before Gate 1 |
| `qualify <model>` | Left out: it runs candidate auditor models against a qualification set, but the command calls no model, and there is no such set. The process owner approves a model in `clear/models.yaml`, with a signed process delta |
| `ids --renumber` | Left out: with no CI, there are no two changes in flight for it to settle |
| `tags` | This project's own (PROC-9) |

**Observations:** the checks the auditor observes on the built product are left out, as the owner's brief of
10 December 2026 says. A person makes every check on the built product, as before, and `clear status` counts them.
Adding them needs an `observed/` folder in each spec, an observation's key and lapse, the archive of its captures and
the Tier 2 sample, a change of its own.

**Where this project departs from CLEAR 0.5**, from PROC-12 to this change:

- There is no CI. `check-pr` runs locally before every merge and `report` after it, and a person records approvals,
  hand checks and process approvals with the command. Nothing signs a report or a commit (PROC-12).
- `clear/approvals` is in two parts: `clear/process`, required, for the process owner's approval of a process
  change (PROC-12); and `clear/approvals`, a report only, for the spec gates, which at Tier 2 and 3 can come after
  the change is built.
- `clear/provenance` is a report only (the owner's decision). `clear/currency` is `clear status` at a release.
  `clear/radius` isn't checked. `clear/budgets` has nothing to check. `clear/tags` and `clear/size` are this
  project's own.
- A process delta's `files:` line names what its record covers, as a change here is commits on develop, not a pull
  request (PROC-12).
- `selftest` proves the checks, not each agent tool's permissions; a run killed outright with `kill -9` ends nothing
  it started (PROC-13).
- A need the auditor adds for a clause that the Product checks line doesn't list isn't shown at Gate 2 as unplanned;
  the command can't judge what a test for the running app says to look at; nothing checks a trial build (PROC-14).
- The matrix starts at the clause, as there are no hazards or controls (PROC-15).
- `examples`, `qualify`, `ids --renumber` and the auditor's observations are left out (above).

**For the owner to decide**, from PROC-12 to this change; each is a line or two to change:

- `clear/models.yaml`: claude-fable-5-2 approved; claude-opus-5-5 not approved as the auditor; the auditor not
  approved as a sub-agent (PROC-12).
- Whether commits are signed (PROC-12).
- The trial build's bundle ID, `com.example.MarkdownStudio.trial`, and its folder, `~/Applications` (PROC-14).
- The change to `clear/ids` that lets a clause's text change with a clarify delta that names it, which turns a
  failing check into a passing one for every such clarify (PROC-14).
- CLEARView 1.4.2's Sign sheet still says it "signs the delta with your name"; `clear sign` now writes a record and
  changes no file. CLEARView's own change for 0.5 fixes the words (PROC-12).

**Compared**, in a clone of the repository at PROC-15's trial commit, with a copy of `clear-records`, no remote and
a trial owner, every run under a limit on time and processes, with PROC-15's copy of the command as the old:

- **The same tree:** `--version`, `--help` of `check-pr` and `matrix`, `status`, `status help`, `tags`,
  `ids --base main`, `ids --base cb07b94`, `radius`, `fingerprint` and `ledger` of find-replace, `ledger help`,
  `check-pr --base nosuchref`, `capabilities`, `matrix --release v2.1.2`, and `sign`, `approve`, `handcheck` and
  `worktree` with nothing named print the same, with the same exit, from the old command and the new, as both read
  `clear/VERSION` from the tree: `clear 0.3.0 (CLEAR 0.5)`, and every spec stale. `--help` differs only in its
  first line, which says 0.5. `todo` writes the same `clear/todo.json`: format 1, the same 56 tasks and fields,
  among them the 17 reports to write again and this delta's signature. `evidence help` and
  `evidence window-placement` give the same results; only the seed differs.
- **Before and after:** with `clear/VERSION` at 0.4, `status` shows all 17 reports current; at 0.5, all 17 are
  stale, and for each the environment fingerprint is the only one that moved.
- **`selftest`:** pass, 54 trials in 289 s, nothing left running.
- **This change's commit**, base PROC-15's, in a worktree of its own: judged by PROC-15's copy, which runs the
  checks as the command changes, it fails `clear/process` until the trial owner signs this delta, then passes all
  twelve checks; this copy, with `--own`, passes all twelve.

**Evidence:** run again once, for all 17 specs, as `clear/VERSION` is in the environment fingerprint and every report
went stale with this change. PROC-12 to PROC-15 ran none. In the clone, one `report` run of all 17 on a fresh seed
took 634 s. Every verdict and release line is as before: PASS, with the same 38 BACKLOG clauses, and every release
ready. Each report records CLEAR 0.5, command 0.3.0 and its switched-off clauses, and `status` shows all 17 current.
In the repository, the reports are written once this change is signed.

**Expected radius:** the four files on the `files:` line, and this delta. Every spec's report is stale until it is
written again; no spec, contract, evidence, code, hand check, approval or user doc changes.
