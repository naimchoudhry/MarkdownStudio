---
kind: clarify
ticket: PROC-12
clauses: {}
emergency: false
files: [clear/bin/clear, clear/models.yaml, clear/process-baseline.json, clear/roles/auditor-evidence.md, clear/roles/toolsmith.md, clear/rules.md]
---

**Why:** CLEAR 0.5, published on 10 December 2026, adds a toolsmith role for the process zone, says that an agent
never commits as a person, and records the process owner's approval of a process delta like any other approval. Of
the 18 commits here that changed `clear/bin` or `clear/deltas`, 9 carry the person role with a model named, 6 have no
trailers, 2 are the auditor's and 1 is the builder's, because no agent role could write `clear/`. An approval was a
line of text in the delta, which only `clear/process` read, as a report. This is the first of the process changes
that take 0.5 here, and the last made under the rules before it. CLEARView took the same step in its PROC-14
(cf61bb8), and this change ports it by comparison, keeping what is Markdown Studio's own.

**What this changes:**

- The toolsmith (`clear/roles/toolsmith.md`, CLEARView's but for the delta it names): it writes the process zone
  (`clear/`, `.githooks/`, `.gitignore`, `AGENTS.md`, `CLAUDE.md`), each change with its process delta in the same
  commit, and nothing in Source, Evidence or Derived. It never approves its own delta. `clear/roles` checks its
  paths, and that a toolsmith commit touching the process zone carries a process delta. A role that `clear/rules.md`
  doesn't name now fails `clear/roles`; before, it could write anything, as a person can.
- `clear/provenance`, a new check and a report only for now, as the owner chose on 10 December 2026. For each commit
  made under these rules it checks the Role, Tool, Model and Session trailers, that a person's commit names no model,
  and that an agent's tool and model are approved for its role in `clear/models.yaml`, which nothing read before. A
  commit is judged by the rules it was made under, told by whether its parent has `clear/roles/toolsmith.md`, so this
  change's own commit is judged by the rules before it, which asked for a Role trailer only.
- `clear/models.yaml`, brought up to date with the tools and models the trailers name. `Claude Code (desktop app)`
  with claude-opus-5-5 stays approved for the drafter and the builder, and now the toolsmith. The same as a sub-agent
  (`Claude Code (desktop app), sub-agent`) is approved for the drafter and the builder, as 17 commits name it.
  claude-sonnet-5-5 stays approved as the auditor, under the tool its commits name, `Claude Code (desktop app)`
  (d306365 and 842badc, MS-3): the entry named a tool, "Claude Code (desktop app), separate sub-agent session", that
  no commit writes. The auditor works in a session of its own, so as a sub-agent of the session whose work it checks
  it isn't approved. claude-fable-5-2, which one commit names (e7ea3a1, PROC-8), is approved beside claude-opus-5-5.
  claude-opus-5-5 isn't approved as the auditor, though ten auditor commits up to MS-2 name it: the auditor's model
  should differ from the builder's.
- `clear sign <delta>` records the process owner's approval on `clear-records`, under `process/<ticket>/`: who, when,
  the hash of the delta and of each process file its `files:` line names, and a fingerprint of them all. It edits no
  file. It refuses a delta that still has an `approved_by` line, a `files:` line naming a file outside the process
  zone, and a delta already approved as it is.
- `clear/process` is required, and reads those records: every process delta is approved by a record as it is now,
  and every process file the change touches is, as it is now, named on the `files:` line of a delta whose record
  holds it. `todo` lists a task to sign each delta that waits, saying why: not signed yet, changed since the owner
  signed it on a date, or changed since it was kept as history. Its fields are as they were.
- PROC-1 to PROC-11 stand as history, as the owner chose on 10 December 2026: `clear/process-baseline.json` holds each
  one's hash as e034622 signed it, and an edit to one needs a record like any other. e034622 changed only their
  `approved_by` lines, so each line was written for the text it stands in.
- `clear/rules.md`: the toolsmith in the Process zone, `sign` among the records' writers, an agent never committing
  as a person, the owner's checkout setting no tool or model, and the provenance and process checks.
- `clear/roles/auditor-evidence.md`: the auditor commits naming its tool and model as well as its role, as the owner's
  checkout no longer sets them for a worktree made from it to copy.
- The owner's checkout, once this is committed: `clear.tool` and `clear.model` come out of its `.git/config.worktree`,
  so the owner's own commits say `Tool: none` and `Model: none`, and an agent passes its role, tool and model with
  `git -c`.
- No new command version: no report's verdict can change, and no fingerprint or hand-check key holds a process file
  but `clear/VERSION`, which this leaves as it is. `check-pr`'s verdict can change, as PROC-10's could.

**Where this departs from CLEAR 0.5:**

- 0.5 checks the process owner's approval in `clear/approvals`. Here `clear/process` does, as `clear/approvals` is
  still a report only for the spec gates. The process change that moves this repository to 0.5 says what happens to
  both.
- 0.5 works out what an approval covers from the change, in a pull request. Here a change is commits on develop, with
  several process deltas in flight between releases, so the delta's `files:` line names what its record covers, and
  the owner sees the list before signing.
- 0.5 proves what a commit could do by its signature: each role's checkout has its own key, and a person driving an
  agent signs as themselves. No commit here has ever been signed, so `clear/provenance` takes the trailers as they
  are written. Signing with the owner's own key would prove who made a commit, not the role, which the trailer still
  says; whether to turn it on is the owner's.
- `clear/provenance` is a report only, where 0.5 lists it among the required checks. 0.5 starts every check that way
  while adopting, and the owner chose to start this one so.

**Left for CLEARView:** CLEARView 1.4.2's Sign sheet says "It signs the delta with your name, as git's user.name gives
it, and today's date." Its action runs `clear sign`, which here now records the approval and changes no file, so in
this project the words are wrong until CLEARView's own change for 0.5 changes them.

**For the owner to decide:** the calls in `clear/models.yaml` above (claude-fable-5-2 approved; claude-opus-5-5 not
approved as the auditor; the auditor not approved as a sub-agent), and whether commits are signed. Each is one line to
change.

**Compared**, in a clone of the repository at e034622 with a copy of `clear-records`, no remote, and git's user.name
set to a trial owner, every run under a limit on time and processes, with e034622's copy of the command as the old:

- **Reading subcommands, the same tree:** `--version`, `status`, `status help`, `tags`, `ids --base main`,
  `ids --base cb07b94`, `radius`, `fingerprint` and `ledger` of find-replace, `ledger help`,
  `check-pr --base nosuchref` (exit 1) and `sign` with no delta (exit 2) print the same, with the same exit, from the
  old command and the new. `status` shows all 17 reports current.
- **`todo`:** the same 39 tasks with the same ids and fields, but for PROC-12's Sign task, whose why reads "Not signed
  yet" for "Not signed: no approved_by" and which gains its command and action, as the old command offered them only
  to a delta whose `approved_by` line said pending. `clear/todo.json` keeps format 1 and the same keys, and its inputs
  add `clear/process-baseline.json`.
- **`sign` refuses**, writing no record (exit 1 each): a builder's checkout, no user.name, `clear/rules.md`, a spec's
  delta, a delta that isn't there, a link to a delta, PROC-11 (its `approved_by` line), and a delta whose `files:` line
  names a unit's source. Signing PROC-12 wrote one record, with the hash of the delta and of the six files, and
  changed no file; signing it again was refused, as it is already approved as it is; `todo` then lists nothing for the
  person.
- **This change's commit**, base e034622: its own copy (`--own`) passes every check, provenance and process included,
  as the commit is judged by the rules before it; e034622's copy, which judges it, as the command changes, passes, with
  process a report only ("no approved_by").
- **Commits after it**, judged by the new copy: a toolsmith's change to `clear/environment.md` with a delta naming it
  fails process until it is signed, then passes, its trailers `toolsmith`, `Claude Code (desktop app)` and
  claude-opus-5-5; the signed delta edited after fails process ("changed since … signed it"); a file it names edited
  after, with no delta, fails roles and process; a toolsmith's change to `clear/rules.md` with no delta fails roles
  and process; a toolsmith touching `README.md` and `app/` fails roles; a role named wizard fails roles; a person's
  commit naming a model, a builder on claude-haiku-5-5 and a commit with no Session trailer are reported by
  provenance; the owner's checkout, with no tool or model set, writes `person`, `none` and `none` and passes; PROC-5
  edited fails process, and `todo` lists it to sign, with no command until its `approved_by` line comes out; a process
  file added and taken out again, signed after, passes. e034622's copy, with `--own`, passes all eleven, listing
  only unsigned deltas.
- Every run left nothing running; the most processes any one had at once was three.

**Evidence:** not run again. No fingerprint or hand-check key holds a file this changes, and `status` shows all 17
reports current, as before.

**Expected radius:** the six files on the `files:` line, and this delta. No spec, contract, evidence, code, record or
user doc changes.
