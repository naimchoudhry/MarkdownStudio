---
kind: clarify
ticket: PROC-15
clauses: {}
emergency: false
files: [clear/bin/clear, clear/rules.md]
---

**Why:** CLEAR 0.5 names `clear matrix --release <tag>`, the traceability matrix for a release: from each hazard or
control through clause, evidence, results, implementing units and commits to approvals. This project holds each of
these, on `clear-records` and in git, but nothing puts them side by side for a release. On 10 December 2026 the owner
asked for it here, where the recommendation had been to leave it out with `examples` and `qualify`.

**What this changes:**

- `clear matrix --release <tag>` makes a worktree of the tag, runs this copy of the command in it with a hidden
  `--here`, and removes the worktree however the run ends. A stop that comes while the worktree is being made waits
  until it's made, so the removal always finds it, and the removal forces past the lock git keeps on a worktree still
  being made. The copy in the worktree stops itself five seconds before the run's own limit.
- For each spec at the tag, a table with a row for each live clause:
  - the tests that cite it, how many are switched off and what they need;
  - its result in the newest report on `clear-records` whose spec, contract, evidence and units fingerprints match
    the tag's files, on any toolchain, as each release's reports were written on the toolchain of its day;
  - the files whose `clear-implements` lines name it;
  - the deltas that name it (an adoption names every clause it adopted), each with the commit that added it and
    every approval recorded for its ticket, a Gate 1 marked "for an earlier text" when the spec's intent has
    changed since, and a Gate 2 when the evidence has;
  - its latest hand check, under its key as it is at the tag;
  - the commits since the release before that changed any of those files, with those that changed only `clear-`
    tag lines listed apart.

  A line at the end counts the clauses by result, and those changed. `--json` prints the same as data, format 1.
- A tag with no `clear/VERSION` or no specs (v1.7 and before) is refused, as nothing in it can be traced. A spec
  this copy can't read at an older tag says why, and the others are still read.
- `capabilities` lists `matrix`, so `clear/interface` runs its `--help`. `selftest` runs it on the newest release
  that has `clear/VERSION`, whole and past a one-second limit. It fails if either run leaves a worktree or a process
  behind.
- `rules.md`: a paragraph on `matrix`, and "There is no `examples` or `qualify` yet". The paragraph on the
  command says that `selftest` and `matrix` work in a clone or a worktree of their own, in a temporary folder,
  which they remove; it is rewrapped, which also mends a short line PROC-12 left in it.
- No new command version: no verdict, report or record changes.

**Where this departs from CLEAR 0.5:**

- No hazards or controls: this project names none, so the chain starts at the clause.
- Implementing units are named by their files, those whose `clear-implements` lines cite the clause.
- A commit counts for a clause when it changed any file in its row (an implementing file, a test that cites it, a
  delta that names it), so a change to a file that implements many clauses shows on each of them.
- The result is from the newest report for the tag's files. That can be one written after the release for the same
  files, so the matrix prints when each report was written, and by which command.

**Compared**, in a clone of the repository at PROC-14's trial commit, with a copy of `clear-records`, no remote and
a trial owner, every run under a limit on time and processes, with PROC-14's copy of the command as the old:

- **The same tree:** `--version`, `status`, `status help`, `tags`, `ids --base main`, `ids --base cb07b94`,
  `radius`, `fingerprint` and `ledger` of find-replace, `ledger help`, `check-pr --base nosuchref`, and `sign`,
  `approve`, `handcheck` and `worktree` with nothing named print the same, with the same exit, from the old command
  and the new. `todo` writes the same `clear/todo.json`: format 1, the same 39 tasks and fields, this delta's
  signature among them. `evidence help` and `evidence window-placement` give the same results; only the seed
  differs. `capabilities` lists `matrix` as well. The old command refuses `matrix` (exit 2).
- **`matrix` on every release tag:**
  - v2.1.2: 17 specs, 479 live clauses, PASS 441 and BACKLOG 38, as `status` counts them today. 110 changed since
    v2.1.1, and 366 more in their tag lines only, by PROC-9's one clause per `clear-implements` line (0654edc).
  - v2.1.1: 476 clauses, 93 changed. v2.1: 476 clauses, 185 changed and 4 more in their tags only. v2.0: 469
    clauses, all changed since v1.7.
  - Every spec found its report at each tag. find-replace#4.7, #6.7 and #9.15 show MS-3's delta, the commit that
    added it (6b7aec0) and the owner's Gate 1 (as spec, as product) and Gate 2 approvals. help#4.5 shows MS-3's
    supersede delta and its Gate 1.
  - v1.7 is refused. `--json` gives format 1, 17 specs and 479 clauses. Each run took about 4 s.
- **Stops:** with a limit of 1, 2 and 3 s, and with SIGTERM 2 s in, `matrix` stops, fails, and leaves no process,
  worktree or temporary folder behind.
- **`selftest`:** pass, 54 trials in 294 s, the two for `matrix` among them, nothing left running.
- **This change's commit**, base PROC-14's, in a worktree of its own: judged by PROC-14's copy, which runs the
  checks as the command changes, it fails `clear/process` until the trial owner signs this delta, then passes all
  twelve checks; this copy, with `--own`, passes all twelve.

**Evidence:** not run again. No fingerprint or hand-check key holds a file this changes, and `status` shows all 17
reports current, as before.

**Expected radius:** the two files on the `files:` line, and this delta. No spec, contract, evidence, code, record
or user doc changes.
