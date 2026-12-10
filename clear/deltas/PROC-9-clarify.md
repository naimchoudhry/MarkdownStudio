---
kind: clarify
ticket: PROC-9
clauses: {}
emergency: false
approved_by: Naim Choudhry 2026-12-10
---

**Why:** CLEAR 0.4 was published on 9 December 2026, and the owner asked the same day for Markdown Studio to follow
it. Markdown Studio followed CLEAR 0.2 and never took 0.3, so this delta takes both. The command is ported from
CLEARView's, which follows 0.3 and takes 0.4 in its PROC-10 and PROC-11, and keeps what is Markdown Studio's own.

**What this changes:**

- `clear/VERSION`: `clear: 0.4`, `command: 0.2.0`. The environment fingerprint holds the file, so all 17 reports go
  stale and are written again. Each report now records both versions and its run.
- `clear/bin/clear` 0.2.0. Kept from 0.1.0: the evidence is built once and the audit targets run one at a time,
  serially, with 900 s per target; `check-pr` and a `report` of several specs share one run (PROC-5, PROC-7), and
  each spec is judged on its own units' targets; `develop` is the default base; BACKLOG blocks only at Tier 0 and
  1; `clear/process` (PROC-8). New:
  - A target that hangs is stopped with every process under it. 0.1.0 stopped only `swift test`, and the test
    helper it starts, in a process group of its own, ran on at full CPU and slowed every later run. A test with no
    result says that its target hung, where 0.1.0 said only "did not run".
  - NOT RUN (0.3). A test whose `// clear-needs:` line names something this runner lacks gives NOT RUN, which
    blocks the release until the test passes where the need is met or a person records a hand check. The known
    needs are `display`, `network` and `app`. What the runner provides comes from `CLEAR_PROVIDES`, else from this
    Mac: `display` in a logged-in desktop session, and `network`, asked only when a test needs it, when
    www.apple.com answers. `app` is never provided.
  - Time limits (0.3). Every test is held to its spec's `time_limit`, 60 s when the front matter sets none, and a
    test that passes after longer is a FAIL that names it and the limit. A test reported skipped although the
    runner has everything it declares is a FAIL. A `.disabled` test is BACKLOG, as before.
  - Hand checks (0.4). `clear handcheck <spec>#<id>` records a person's check of a NOT RUN clause. It is keyed to
    the clause: its text, the files tagged with it, the untagged files in the spec's units and the app shell, and
    the Xcode project with its two version numbers blanked. It records the build it was made on, and stands until
    5 releases of later versions have been tagged. `status` gives each spec's measure of hand checks. There are none
    yet, as no test declares a need.
  - Approvals (0.3, 0.4). `clear approve` records a person's Gate 1 or Gate 2 approval, tied to the intent
    fingerprint (the spec and its contracts) or the evidence fingerprint. At Tier 2 and 3 one approval may name
    several capacities, as in `--as spec,product`. `check-pr` lists what each delta it changes still needs, as a
    report only (`clear/approvals`).
  - One report per run (0.3). A report is filed under its five fingerprints and its run, so no run writes over
    another. 0.1.0 wrote one file per set of fingerprints and a second run replaced it, so running again until a
    pass hid a failure. A spec is current when the latest report for its fingerprints is PASS and no report for
    the same fingerprints failed a test: after a failed run it is BLOCKED, and running it again can't clear that. A
    run whose evidence doesn't build writes no report, as it judged nothing.
  - Checks from the base (0.3). When a change edits `clear/bin/clear`, `check-pr` runs the base's copy and exits
    with its result, so a change can't choose the checks that judge it. `--own` tries the change's copy.
  - Checks: `clear/docs` and `clear/hygiene` (0.3) are new. `tags` asks for one clause per `clear-implements` line,
    in ID order (0.3), and for an audit test's name to start with a clause it cites. `deltas` checks each delta's
    name and ticket, and that some delta names every clause, reading `adopt.md`'s `add: [all]` as the clauses the
    spec had when it was adopted. `check-pr` reports specs in its scope with more than 40 live clauses
    (`clear/size`, 0.4), and runs every spec when `units/Package.swift` changes, and a spec whose units test a
    touched unit's contract (`tests/audit/contracts/<unit>/`, 0.3; there are none yet).
  - `clear worktree auditor <spec…> --export <dir>` makes the auditor's sandbox (0.3, auditing without CI).
  - A clause's text takes in its lines wrapped with two or more spaces. 0.1.0 joined only lines indented four, so
    `ids` missed a change to any of the 684 wrapped lines indented two or three.
  - A `--base` that names no commit, and a spec that doesn't exist, are refused before anything runs. `--version`
    prints both versions. `ledger` lists each delta's clauses as words, not YAML.
- `clear/rules.md`: CLEAR 0.4. NOT RUN, needs and time limits; when a hand check lapses, how long it is carried, and
  each hand check as a debt; instrument checks, new-seed failures and small shared fixtures; approvals tied to what
  was approved, in several capacities, and one sitting for a small change; a revert as a new delta; consumers'
  contract tests; splitting a spec at about 40 live clauses; checks from the base, one report per run, and when a
  spec is current; what the command guarantees and where it departs; auditing without CI; the user docs in the
  Derived zone, and `visible: true`. The old rules listed a `radius` check that `check-pr` never ran; the new ones
  list the checks it runs.
- `clear/environment.md` (new, 0.3): platform and toolchain facts, each with how it was established.
- `clear/roles/`: the evidence auditor checks the Examples first, and writes needs lines, time limits, instrument
  checks and small shared fixtures; the backward auditor flags a tag line with more than one clause; the builder
  tags one clause per line and writes the user docs; the drafter writes `clear: 0.4` and `time_limit` in new front
  matter and `visible: true` in deltas, and proposes a split past about 40 clauses.
- The builder's part, in its own commit: the 102 `clear-implements` lines in 58 files of `units/*/src/` and `app/`
  are now 720, one clause each, in ID order, and each file cites the same clauses as before (compared file by
  file). The one tag with a note, in `app/MarkdownStudioApp.swift`, moved into the file's tag block, and its note
  stays where it was as a comment.

**Where this departs from CLEAR 0.4:**

- There is no CI. The checks run locally before a merge, `approve` and `handcheck` write a person's records, and
  the approvals check is a report only.
- There is no `selftest`, `examples`, `matrix` or `qualify`. This delta was tested by comparison, below.
- A hand check's key leaves out the contract, as CLEARView's PROC-10 does: a contract change counts through the
  tagged source that changes with it, and the 5 releases are the backstop.
- One sitting needs a blast radius that matches the delta's expected set. Deltas here name none, so the units the
  spec lists stand in for it.
- No spec changes here. Each spec's `clear:` line (1.2 or 0.2 today) and any `time_limit` move with its next delta,
  and until then it gets the 60 s default.
- The evidence declares no needs yet, so on a runner without a display its WebKit and AppKit tests fail instead of
  giving NOT RUN. The auditor adds the lines as it next writes each spec's evidence.
- Duplicate test names aren't checked. outline-folding#2.8 has five tests named alike in the markdown-editing and
  rendered-pane targets, and as each spec is judged on its own targets, they don't collide.

**Left for the owner to decide:**

- A hang found while comparing, older than this delta. ICU, under `NSRegularExpression`, never returned from
  matching a pattern such as `^+?é` (a lazy repeat of the line anchor) against any text tried that wasn't empty,
  even "x". `FindTextMatcher` passes the user's pattern straight to it, so a regular-expression search for one
  never finishes. find-replace#9.11's fuzz test generates such patterns now and then: on seed 10945748754293 its
  target hangs, at cb07b94 as at this change, and on none of 40 other random seeds. No clause says how long a search
  may take. By 0.3's rule the auditor triages it first, as a regression test with that seed, and a clause and a fix
  follow as a ticket of their own. The owner took it up the same day as MS-3: a regular-expression search stops
  after 5 seconds (find-replace 4.7, 6.7 and 9.15), in release 2.1.2 (11). `clear/environment.md` records what ICU
  does with such a pattern.
- Three specs are past 0.4's 40 live clauses: `find-replace` (74), `markdown-conversion` (63) and
  `rendered-editing` (54). A split takes Move deltas, each with its Gate 1.
- The auditor's needs pass: eleven audit targets use a window server.
- `units/rendered-pane/tests/audit/syntax-colouring/` holds four syntax-colouring tests, but the spec doesn't list
  rendered-pane, so they count for no spec and are in no fingerprint. 0.1.0 did the same. Found while comparing.
- `clear selftest`.

**Compared:** on 9 December 2026, the old command (0.1.0) and the new one, in a clone of develop at cb07b94 with a
copy of the records, so that no real record was written. The new one kept the old `clear/VERSION` there, so that
only its logic differed.

- `status`: the same 17 lines, every spec CURRENT. `ids`, `radius` and `fingerprint`: the same. `ledger`: the same
  deltas, with the clauses listed as words.
- `evidence --all --seed 424242`, run by each: the same outcome for all 1,596 test names, and the same verdict for
  all 17 specs, once a fault was fixed. The first run of the new command judged `syntax-colouring#4.4` FAIL: it
  missed the `.disabled` of a test whose name contains "func", and read the test's skip as a failure. With the fix,
  every test the old run skipped is a disabled test or one of the four above, and the run's results give the old
  verdicts for all 17 specs. The slowest test took 36.0 s (34.5 s in the old run), under the 60 s default.
- `tags` on the old tree: the old command passed; the new one found the 98 lines with more than one clause and 19
  files out of ID order. After the builder's commit it passes.
- `--base nosuchref` and an unknown spec: refused before anything ran. `worktree auditor json-folding --export`: the
  role file, environment facts, `units/Package.swift`, every spec and contract, and json-folding's and source-pane's
  evidence, with no `src/` or `app/` file; refused into a folder that isn't empty or inside the repository.
- `check-pr --base cb07b94` on this change, committed in a second clone as a person commit and a builder commit: the
  base's copy ran the checks, as it should, and failed find-replace 9.8, 9.10 and 9.11 on seed 10945748754293. That
  was the ICU hang above: FindReplaceAudit, which takes 0.2 s, gave nothing until it was stopped at 900 s. The same
  seed hangs it at cb07b94, and on seed 424242 it passes. `--own`, on seed 181415532246286: every check passed, with
  the three large specs and nine unsigned process deltas reported.
- In that clone, on help's evidence: a failing run wrote a FAIL report and help was BLOCKED; a passing run on the
  same files wrote a second report beside it, and help stayed BLOCKED. With a test given `// clear-needs: app`, the
  clause was NOT RUN and help CURRENT, "release: waits for 2.1  hand checks 1"; with `CLEAR_PROVIDES=display,app`
  it passed. A `time_limit` of 0.0005 failed the tests that took longer, naming each. Evidence that didn't build
  wrote no report. Seed 10945748754293 with a 30 s limit: the three clauses' notes named FindReplaceAudit as hung,
  and no test process was left running.
- The final command judged the first run's results as the old command did, for all 17 specs. The app builds in
  Release.

**Expected radius:** `clear/` and the tag lines of 58 files in `units/*/src/` and `app/`. No clause, contract or
evidence changes.
