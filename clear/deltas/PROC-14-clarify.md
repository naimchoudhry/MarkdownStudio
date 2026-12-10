---
kind: clarify
ticket: PROC-14
clauses: {}
emergency: false
files: [clear/bin/clear, clear/roles/builder.md, clear/roles/drafter.md, clear/rules.md]
---

**Why:** CLEAR 0.5 asks three things of a change to the product that this project doesn't do yet. Gate 1 sees what
a change will cost a person at each release: a delta's Product checks line lists the clauses it expects to be
checked on the built product, each with why no test can reach it. A change adds no backlog: BACKLOG is for the
clauses that had no evidence when their spec was adopted, and a clause a delta adds or changes has a test that runs,
or one that declares what it needs and is checked on the product. And a clause about how something looks is settled
on a trial build before Gate 1 approves it. The owner decided on 10 December 2026 to leave the 38 BACKLOG clauses as
they are, but to count the clauses that pass with a test switched off: 92 in the 17 specs pass with a test of theirs
switched off (`.disabled`) beside one that runs, and nothing showed them. Trying the rule on a clarify found that
`clear/ids` failed every clarify: it reported any change to a live clause's text, whatever delta came with it, so
none of the nine clarify deltas here (REV-1 and REV-2, 1 and 2 December 2026) could have passed it.

**What this changes:**

- **Product checks.** Each spec delta, from this change on, has a `**Product checks:**` line: the clauses to be
  checked on the built product, each with why no test can reach it, or `none` (`clear/rules.md`, Deltas, and
  `clear/roles/drafter.md`). `clear/deltas` fails a spec delta the change adds without one. Deltas already merged
  keep their text.
- **No new backlog.** `clear/evidence` fails a change whose new spec delta adds or clarifies a clause that has
  nothing that runs for it: it gets a test that runs, or one that declares `clear-needs: app` and says what a person
  does, looks at and should see, which makes it NOT RUN and a hand check at the release (`clear/rules.md`, Tests,
  and `clear/roles/drafter.md`).
- **The count.** A clause that passes while a test of it is switched off beside one that runs says so in its notes
  ("1 switched off"); `evidence` and `report` print a `Disabled` line naming them, each report lists them under
  `switched_off`, and `status` counts them for each spec ("9 passing with a test switched off") once its report is
  written by this copy. No verdict changes.
- **Trial builds.** A clause about how something looks is a proposal until the owner has seen it on a trial build
  (`clear/rules.md`, Gates, and `clear/roles/drafter.md`). `clear/roles/builder.md` gives the build: Release, bundle
  ID `com.example.MarkdownStudio.trial`, display name "Markdown Studio Trial", copied to
  `~/Applications/MarkdownStudio Trial.app`, beside `/Applications/MarkdownStudio.app` and never over it, never
  through `install.sh`, and deleted and unregistered once the look is settled.
- **Clarify.** `clear/ids` lets a live clause's text change when a clarify delta in the same change names it, and
  `clear ids` judges the same way; a change with no such delta still fails (`clear/rules.md`, Deltas).
- **`selftest`.** Spec deltas in its trials carry the line, and four trials join it: a new clause with nothing that
  runs for it (evidence fails), one whose test needs the running app (evidence passes), a new delta with no Product
  checks line (deltas fail) and a clause clarified with its delta (ids passes); a clause changed with no delta now
  fails ids as well as deltas.
- No new command version: no report's verdict changes. Reports written by this copy carry `switched_off`; the
  command's version moves with the change that moves this repository to 0.5.

**Where this departs from CLEAR 0.5:**

- A need the auditor adds for a clause the delta's Product checks line doesn't list isn't shown at Gate 2 as
  unplanned: the command doesn't compare the line with the tests' `clear-needs` lines. The person compares them at
  Gate 1, and at Gate 2 where the tier has one.
- The command can't judge what a test for the running app says to look at; that it says what a person does and
  should see is the auditor's rule.
- Nothing checks a trial build, as nothing in a trial counts.
- Observations by the auditor are left out, as the change that moves this repository to 0.5 says.

**For the owner to decide:** the trial build's bundle ID and folder; and the change to `clear/ids`, which turns a
failing check into a passing one for every clarify that comes with its delta.

**Compared**, in a clone of the repository at PROC-13's trial commit, with a copy of `clear-records`, no remote and
a trial owner, every run under a limit on time and processes, with PROC-13's copy of the command as the old:

- **The same tree:** `--version`, `status`, `status help`, `tags`, `ids --base main`, `ids --base cb07b94`,
  `radius`, `fingerprint` and `ledger` of find-replace, `ledger help`, `check-pr --base nosuchref`, and `sign`,
  `approve`, `handcheck` and `worktree` with nothing named print the same, with the same exit, from the old command
  and the new. `todo` writes the same `clear/todo.json`: format 1, the same 38 tasks and fields. `evidence help` and
  `evidence window-placement` give the same verdict, release and result for every clause; this copy adds
  "1 switched off" to the notes of 9 and 8 clauses and a `Disabled` line naming them.
- **Commits on top of this change**, in a worktree, judged by both copies: a new help clause 5.1 whose test
  declares `clear-needs: app`, listed under Product checks, passes both, NOT RUN with the release waiting for 5.1;
  its report, then the trial owner's hand check, made on 2.1.2 (11), and `status` says "release: ready" and
  "9 passing with a test switched off". A new clause with nothing that runs for it fails `clear/evidence` here and
  passed the old; a new delta with no Product checks line fails `clear/deltas` here and passed the old; help#1.3, an
  adopted BACKLOG clause, clarified with its delta and nothing that runs fails `clear/evidence` here and passes
  `clear/ids`, where the old failed `clear/ids` and passed `clear/evidence`; with a test for the running app it
  passes, the release waiting for 1.3. A change to README.md alone passes.
- **The trial build**, made in the clone with the builder's command and not installed: bundle ID
  `com.example.MarkdownStudio.trial`, display name "Markdown Studio Trial", version 2.1.2 (11), signed to run
  locally, in the app sandbox. Removed after.
- **`selftest`:** pass, 52 trials in 286 s, nothing left running.
- **This change's commit**, base PROC-13's, in a worktree of its own: judged by PROC-13's copy, which runs the
  checks as the command changes, it fails `clear/process` until the trial owner signs this delta, then passes all
  twelve checks; this copy, with `--own`, passes all twelve.

**Evidence:** not run again. No fingerprint or hand-check key holds a file this changes, and `status` shows all 17
reports current, as before.

**Expected radius:** the four files on the `files:` line, and this delta. No spec, contract, evidence, code, record
or user doc changes.
