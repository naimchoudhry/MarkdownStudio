---
kind: clarify
ticket: PROC-11
clauses: {}
emergency: false
approved_by: Naim Choudhry 2026-12-10
---

**Why:** on 9 December 2026 the owner opened Markdown Studio in CLEARView 1.4.1 and allowed its `clear/bin/clear` to
run, and the Tasks list couldn't refresh: "argument command: invalid choice: 'todo'". CLEARView's Tasks section runs
the project's `clear/bin/clear todo` and reads `clear/todo.json`, and carries out a task by running
`clear/bin/clear` with the task's arguments: `approve`, `handcheck`, `sign` or `report`. CLEARView's command has had
`todo` and `sign` since its PROC-9. PROC-9 here ported that command but left both out, as they were CLEARView's own,
so Markdown Studio's command had neither.

**What this changes:**

- `clear/bin/clear`: `clear todo [--base REF]` and `clear sign <delta>`, ported from CLEARView's command as it
  stands at a6d7fbf (its PROC-9), and built on the functions `status` and `check-pr` use here, so the list can't
  disagree with them.
  - `todo` prints what remains to be done, the person's tasks first: Gate 1 and Gate 2 approvals for each ticket of
    the change, hand checks, and process deltas to sign. Then an agent's: reports, findings no delta answers, and
    backlog. Each task gives the `clear/bin/clear` arguments that carry it out, where a command can. It writes the
    list to `clear/todo.json` in CLEARView's format 1, replacing it whole, with the inputs it was worked out from,
    so that CLEARView can tell when the list may be out of date. The tasks, their fields, ids and words are those
    of CLEARView's PROC-9.
  - `sign` sets a process delta's `approved_by` line to `<user.name> <YYYY-MM-DD>`, the name and the date PROC-8
    asks for. It refuses, as `approve` does, unless the checkout's `clear.role` is `person` and `user.name` is set,
    and it refuses a file that isn't a delta in `clear/deltas/` or whose `approved_by` doesn't say pending.
  - What differs from CLEARView's: `todo`'s base is `main` unless given, where `check-pr`'s stays `develop`. The
    change is what differs between the working tree and the merge base of the base and HEAD, and changes here are
    committed on develop, so against develop a ticket's Gates would leave the list as soon as its commits landed.
    Against main they stay until the release. The inputs are this repository's: `specs`, each unit,
    `units/Package.swift`, `app`, `Support`, `MarkdownStudio.xcodeproj`, `clear/deltas` and `clear/VERSION`.
- `clear/deltas/PROC-2-clarify.md` to `PROC-7-clarify.md`: each gets `approved_by: process owner (pending)`, at the
  owner's word on 10 December 2026. They had no `approved_by` line, which PROC-8 counts as unsigned, and `sign`
  signs only a delta that says pending, so CLEARView listed them with nothing to press. Now the owner can sign them
  there or with `clear/bin/clear sign`. Nothing else in them changes.
- `.gitignore`: `clear/todo.json`, which belongs to the checkout it was written in.
- `clear/rules.md`: the Checks section names `todo` and `sign`, and says that CLEARView runs `clear/bin/clear` for
  the person, only in a project they allow and each action once they have confirmed it, and that an agent never
  approves, records a hand check or signs a process delta, in Terminal or in CLEARView. The command section says
  which subcommands write files, and where `todo` and `sign` depart from CLEAR.
- No new command version. Neither subcommand reads or changes anything a verdict is worked out from: a process
  delta and `clear/todo.json` are in no fingerprint. CLEARView's PROC-9 kept its version too, so every report stays
  current.

**Where this departs from CLEAR 0.4:** `todo` and `sign` are CLEARView's, not CLEAR's. As `approve` and `handcheck`
do, they stand in for what CI would do.

**Compared:** with 6ff2db9's copy, this change's gives the same output and exit status for `status`, `status help`,
`ids`, `ids --base cb07b94`, `tags`, `ledger find-replace`, `ledger help`, `fingerprint find-replace`,
`radius find-replace` and `check-pr --base nosuchref`. Then:

- `todo` lists 53 tasks: three Gate 1 approvals and one Gate 2 for MS-3, 11 process deltas, and 38 backlog items.
  Each of the 11 has a sign action, PROC-2 to PROC-7 included. No hand check waits: find-replace's report passes 4.7
  on its tests. `clear/todo.json` is in CLEARView's format 1 with
  every field its reader needs; worked out as CLEARView does, its fingerprint matches its 390 files and both its
  branches match; and git ignores it.
- `sign` signed a pending delta with the name and the date, PROC-2 among them, and refused a second signing, a delta
  with no `approved_by` (a scratch one, as none is left), a spec's delta, a missing file, a file outside
  `clear/deltas/`, and a checkout whose role is builder.
- `status` says the same before and after the change: all 17 reports stay current.
- `check-pr`, judged by PROC-10's copy as the base's: every check passed, and `clear/process` lists all 11 deltas
  as pending. This change's own copy, with `--own`, agreed.
- All on the system's Python, 3.9.6.

**Expected radius:** `clear/bin/clear`, `clear/rules.md`, `.gitignore`, this delta, and one line in each of PROC-2 to
PROC-7. No spec, contract, evidence or code changes.
