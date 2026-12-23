---
kind: clarify
ticket: PROC-19
clauses: {}
emergency: false
files: [clear/VERSION, clear/bin/clear, clear/roles/auditor-backward.md, clear/rules.md]
---

**Why:** the owner asked on 23 December 2026 for Markdown Studio to move to CLEAR 0.8. This is the first of three
process changes that take it there, after PROC-18 mended the selftest. It takes 0.8's rules for checks made by hand.
The next two take its rules for deltas, and what it asks of the command itself, with `clear: 0.8`. Until then the
project follows 0.5.

**What this changes:**

- **A lapse names its cause.** For each hand check that waits, `clear status <spec>` and `clear todo` say why the last
  one no longer stands: its clause's text changed; a file tagged with the clause changed, named; a file with no clause
  tag or the project's settings changed, named; or it was carried into 5 releases.
- **A record holds what it covered**, under `covers`: the hash of the clause's text, of each tagged file, of each file
  with no tag, and of the project's settings. These are what its key has always been made of, and no key changes: the
  two checks that stand today still stand.
- **`clear renew <spec> --finding <file>`** renews, with one record on `clear-records` (`<spec>/renewals/<time>.json`),
  the lapsed checks that the backward check's finding clears with a line `- CLEARS <spec>#<id>: <why>`.
  - It refuses at Tier 0 and 1, for anyone but a person, and for a finding that isn't committed as it is or that a
    commit other than the auditor's last changed.
  - It renews only a check that passed, is within its 5 releases, and lapsed through files with no clause tag or the
    project's settings alone. It names each clause it refuses, and why.
  - A renewed check is still carried from the build it was made on, and shows who renewed it, when, and from which
    finding, in `status` and in the reports.
  - `todo` lists one task to renew the checks that a finding in the change clears, in place of their own tasks.
- **A note says what was seen.** `handcheck` refuses a blank note, the placeholder `todo` now shows
  (`<what you did and saw>`), and the one it filled in before, "Checked by hand in the running app", which all three
  hand checks on record have. `todo`'s Pass and Fail actions start with an empty note.
- **Times.** `handcheck` takes `--shown` and `--answered`, two times in UTC, given together or not at all. Shown can't
  be after answered, and answered can't be in the future or more than six hours ago. `todo` marks the Pass and Fail
  actions with `"times": true`, so a tool knows to give them.
- **Repeats and speed are counted.** `clear status <spec>` prints how many hand checks and approvals repeat an earlier
  one for the same clause, or the same ticket, gate and capacity; and, on the current build, how many checks were
  answered within 5 seconds of being shown or recorded within 5 seconds of the one before. `clear status` prints the
  line only for a spec where one of those isn't zero. Today that is `help` (1 of 2 hand checks, 2 of 5 approvals) and
  `document-files` (2 of 5 approvals).
- `capabilities` lists `renew`. `selftest` has 8 new trials for all this. The rules and the backward check's role file
  say how a finding clears a clause.
- The command is now 0.4.0, as a renewed check can turn a clause that waited into one that passes. Every report goes
  stale. As the next two changes do the same, the owner may run the 17 reports once, after the last of them.

**In CLEARView**, from 1.5.4, the Tasks section offers Renew…, and gives a check's times. Its note field starts empty.

**Where this differs from CLEARView's own change** (its PROC-24): CLEARView works a lapse's cause out from the commit
the check was recorded on. Here a release's hand checks are made before its files are committed, as 2.1.4's were, so
that would find no cause and nothing could be renewed. The record holds what it covered instead.

**Where this departs from CLEAR 0.8:**

- The repeats are counted, but not the cause of each. Only a check that waits now gets a cause.
- No sitting is opened or closed: a sitting is the checks one person makes on one build, worked out from their times.

**Left for the owner to know:** the two hand checks that stand, help#1.4 and document-files#4.8, were recorded before
this change, so their records don't hold what they covered. They stand as they are. When either next lapses, its cause
shows as not known and it is made again, once; from then on its record holds what it covers.

**Compared on 23 December 2026**, the old command (PROC-18's) and the new one run on the same files and records, in
scratch clones with no remote, so that no real record was written:

- The keys of all 481 live clauses are the same.
- 26 states of the repository: as it is; an app file, a tagged file, the project's settings, a clause, a contract, a
  process file and a finding changed; no records; a failed check; a broken record; four and five releases on; no tags;
  the files of 2.1.2, 2.1.3 and e6fc0e3; and the records at 8 earlier points. In each, both ran `status`, `todo`, `ids`,
  `tags`, `ledger`, `fingerprint`, `capabilities`, `handcheck` and `sign`. Every difference was one this delta makes. No
  verdict, release line, task, key or approval differed, and no record but for `covers`.
- `matrix --release v2.1.4 --json` is the same from both.
- `selftest` passes all 62 trials, in 486 s, leaving nothing running.
- This change, committed as the toolsmith on top of PROC-18's: PROC-18's copy of the command ran `check-pr`, which
  failed only `clear/process`, until the delta was signed in the clone by a name made up for it. Then all twelve checks
  passed.

**Expected radius:** the four files on the `files:` line, and this delta. Every report goes stale through the command's
version. No spec, contract, evidence, code, hand check or approval changes.
