---
kind: clarify
ticket: PROC-13
clauses: {}
emergency: false
files: [clear/bin/clear, clear/roles/toolsmith.md, clear/rules.md]
---

**Why:** CLEAR 0.5 fixes the command's interface: `capabilities` says what a copy has, `selftest` shows that each
check passes a good change and rejects a bad one, and `clear/interface` holds a command to the interface on every
change. It also asks that every run have a time limit and end everything it started, however it ends, and that a
stopped run write no record. PROC-9 limited each audit target to 900 s and ended a hung one with every process
under it, but left the build and the base's copy that `check-pr` runs with no limit at all. A run stopped from
outside left what it had started running: sent SIGTERM, as a tool that ends it would send, PROC-12's copy left
`swift test` and the test helper running, and after a closed terminal's SIGHUP the helper, in a process group of its
own, ran on. Only Ctrl-C, which `swift test` passes on to its helper, left nothing. A `report` of several specs wrote
one record at a time, so a stop between two left some written: stopped while it wrote the first of two, PROC-12's
copy wrote that one and not the other. PROC-10 stopped the base's copy starting itself again by comparing it with
the copy that's running, and refused the commits known to loop, but nothing kept any other copy from starting
another.

**What this changes:**

- `clear capabilities` prints JSON, format 1: `clear` and `command` from `clear/VERSION`, the subcommands by the
  names CLEAR gives them (`worktree auditor`, and `tags`, this project's own), and the checks, with those that only
  report listed again under `report_only`, a field 0.5's example doesn't have, which a reader that doesn't know it
  ignores.
- `clear/interface`, a required check: the change's command has every subcommand CLEAR 0.5 requires, each one
  `capabilities` lists runs (`--help` exits 0), and each one its parser has is listed. It asks that command only for
  `capabilities` and `--help`.
- `clear selftest`, in a clone of the repository with a copy of `clear-records` and no remote, made from the files
  as they are, what isn't committed included, with any waiting process delta signed there: seventeen trial changes
  through `check-pr`, as it judges a change, with what each of twelve checks should say of them; that
  `capabilities` lists the checks `check-pr` prints, and no others; `evidence` and `report` past their limit, while
  a test sleeps in the test helper, failing and leaving nothing running, and the report writing no record;
  `check-pr` stopped while the base's copy runs the evidence, leaving nothing running; and a copy that `check-pr`
  started refusing to start another. The trials use the help spec, whose evidence runs in seconds.
- Every run has a time limit: `CLEAR_RUN_LIMIT` seconds when set, else an hour for `evidence`, `report`,
  `check-pr` and `selftest` and ten minutes for the rest. The build has 30 minutes (`CLEAR_BUILD_TIME_LIMIT`), and
  each audit target keeps its 15. The base's copy runs within what is left of check-pr's limit, less five seconds,
  so it stops first and ends what it started.
- Every process a run starts gets a process group of its own and the run's id in its environment, and while one
  runs the run notes every process under it and its group, each second. When the run ends, by finishing, failing,
  its limit or SIGINT, SIGTERM or SIGHUP, it ends every one still running: those under it, those it saw under it,
  those in a group one of them made since the run began, and those with its id in their environment, which macOS
  shows for every program but its own, such as `/bin/sleep`. It replaces PROC-9's `kill_tree`.
- A stopped run fails (exit 1), says it was stopped and why, and writes no record: `report` makes every report
  first and moves `clear-records` once, at the end, with a commit for each report as before. A stop that comes while
  the branch is being moved comes too late to stop the records, so the run finishes and prints them. `todo` leaves
  no half-written list behind.
- A copy that `check-pr` starts knows it is the copy (`CLEAR_COPY`), and stops with an error rather than start
  another. PROC-10's refusal of the copies known to loop stays.
- `clear/rules.md`: the interface check, the limits, `capabilities` and `selftest`; `selftest` no longer among
  what's missing. `clear/roles/toolsmith.md`: the toolsmith runs `selftest` for every change to the command.
- No new command version: no report's verdict can change, and a report's shape doesn't.

**Where this departs from CLEAR 0.5:**

- The interface's required list is CLEAR 0.5's, held from this change on, though `clear/VERSION` says 0.4 until the
  change that moves this repository to 0.5.
- `selftest` proves the checks, not an agent tool's permissions. 0.5 asks for a run for each combination of tools,
  as their permissions differ; no tool here blocks a path, and `check-pr` is what stops a change, so there is one
  run.
- A run killed outright (`kill -9`) ends nothing it started, as no program can catch that signal.
- `capabilities` names the checks as `check-pr` prints them, by this project's names: `clear/process` is the part of
  0.5's `clear/approvals` that approves process changes, and `clear/tags` and `clear/size` are this project's own.
  Which of 0.5's twelve checks run here, and under which names, is for the change that moves this repository to 0.5.

**Compared**, in a clone of the repository at PROC-12's trial commit, with a copy of `clear-records`, no remote and
git's user.name set to a trial owner, every run under a limit on time and processes, with PROC-12's copy of the
command as the old:

- **The same tree:** `--version`, `status`, `status help`, `tags`, `ids --base main`, `ids --base cb07b94`,
  `radius`, `fingerprint` and `ledger` of find-replace, `ledger help`, `check-pr --base nosuchref`, and `sign`,
  `approve`, `handcheck` and `worktree` with nothing named print the same, with the same exit, from the old command
  and the new. `todo` writes the same `clear/todo.json`: format 1, the same 39 tasks and fields. `evidence help` and
  `evidence window-placement` give the same results but for their random seeds, in the same time: 7 s and 7 s, 11 s
  and 10 s. `--help` lists `capabilities` and `selftest` too.
- **Stopped from outside**, while a test slept in the test helper (a test file added for it and taken out after):
  this copy, sent SIGTERM, SIGHUP, SIGINT to its process group as Ctrl-C sends it, or SIGHUP to its group as a closed
  terminal does, failed with exit 1, said why and left nothing running; so did `report help window-placement` sent
  SIGTERM during its evidence, and it wrote no record. PROC-12's copy, sent SIGTERM, left `swift test` and the helper
  running; its group sent SIGHUP, the helper; its group sent SIGINT, nothing.
- **Stopped while it moved `clear-records`**, held there for 4 s by a `reference-transaction` hook set through the
  environment: this copy wrote both reports of `report help window-placement`, or the one of `report help`, and
  finished with exit 0. PROC-12's copy wrote help's report and not window-placement's.
- **`selftest`:** pass, 42 trials in 250 s, at most 20 processes at once, nothing left running. Two earlier runs
  failed one trial each, its `check-pr` killed (status -9) while it checked a renumbered clause: another session's
  cleanup on this Mac had ended every process whose command line held `clear-selftest-`. Run again with only those
  trials and a copy that logged each process it ended and why, both passed, and the runs ended only the processes of
  the three runs stopped by their limits.

- **This change's commit**, base PROC-12's, in a worktree of its own: judged by PROC-12's copy, which runs the
  checks as the command changes, it fails `clear/process` until the trial owner signs this delta, then passes every
  check; this copy, with `--own`, passes all twelve, `clear/interface` among them.
- **`check-pr` stopped while PROC-12's copy ran the evidence**, for a commit on top of this one adding a test that
  sleeps: sent SIGTERM after 32 s, or past a limit of 60 s (55 s for the copy), this copy ended PROC-12's copy, the
  build and the test helper, failed with exit 1 and said why, and nothing was left running.

**Evidence:** not run again. No fingerprint or hand-check key holds a file this changes, and `status` shows all 17
reports current, as before.

**Expected radius:** the three files on the `files:` line, and this delta. No spec, contract, evidence, code, record
or user doc changes.
