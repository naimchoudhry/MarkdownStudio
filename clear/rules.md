# CLEAR rules for Markdown Studio

Markdown Studio follows CLEAR 0.8 (Clause-anchored contracts, Ledgered change, Explicit local units, Audited
independently, Regenerable not repaired). Every agent except the auditor follows this file. The auditor follows
only its role file in `clear/roles/`, plus the platform facts in `clear/environment.md`, which every role may read.

Run `clear/bin/clear status` at the start of a session. If a spec is current, start from its `requirements.md`
instead of re-reading source.

## Zones

| Zone | Paths | Written by | Changed by |
|---|---|---|---|
| Source | `specs/*/requirements.md`, `specs/*/deltas/`, `units/*/contract/` | Drafter or a person | A delta that the spec owner approves |
| Evidence | `units/*/tests/audit/`, `specs/*/findings/` | Auditor only | The auditor, from the spec and contracts alone |
| Derived | `units/*/src/`, `units/*/tests/unit/`, `units/Package.swift`, `app/`, `Support/`, `MarkdownStudio.xcodeproj/`, `install.sh`, `Design/`, `specs/*/design.md`, `specs/*/tasks.md`, and the user docs (`README.md`, `docs/`) | Builder or a person | Anything that passes the evidence |
| Process | `clear/`, `.githooks/`, `.gitignore`, `AGENTS.md`, `CLAUDE.md` | The toolsmith (`clear/roles/toolsmith.md`), or a person | A delta in `clear/deltas/` that the process owner approves with a record (`clear/bin/clear sign`) |
| Records | the `clear-records` branch | `clear/bin/clear report`, `approve`, `handcheck`, `renew` and `sign` only; all but `report` are a person's, never an agent's | Never rewritten |

The builder can read and run evidence, never edit it. A failing audit test means the code is wrong, or the
clause is: raise it, don't change the test.

## Layout

All units live in the Swift package `units/Package.swift`. One folder per unit, organised by feature:

```
units/<unit>/
├── contract/        <Module>Contract   types, protocols, entry point     // clear-contract: <spec>
├── src/             <Module>           the one implementation            // clear-implements: <spec>#<id>
└── tests/
    ├── audit/       <Module>Audit      evidence, auditor only            // clear-clause: <spec>#<id>
    │   ├── <spec>/  one folder per spec
    │   ├── oracles/
    │   └── fixtures/ synthetic data only
    └── unit/        <Module>UnitTests  builder tests, never evidence
```

- `app/` is the composition root: the `@main` app, scenes, and the wiring that passes one unit's
  implementation to another through its contract. It holds no feature logic.
- A unit's implementation imports other units' **contracts** only, never their implementations. Only `app/`
  and audit targets import implementations.
- Each implementation target exposes one entry point, an `enum <Module>Unit` (or the type the contract
  names), that the evidence and `app/` call.
- The provider owns a contract. A consumer that relies on parts of it may test them in
  `units/<consumer>/tests/audit/contracts/<provider>/`, and `check-pr` runs those tests on every change to the
  provider, even one that leaves the contract alone. There are none yet.

## Clauses

```
- [2.4] WHEN <trigger>, THE <Subject> SHALL <behaviour>.
  - Must not: <what must never happen>
  - Example: <concrete input> → <concrete result>
  - Decided: 2026-12-01. <why>
  - Definition: <what a term in it means>
```

- IDs are written out and permanent once cited. Never renumber, reuse or insert; append the next free ID.
- A removed clause stays as a tombstone: `- [2.1] SUPERSEDED by 2.4 on <date> (delta <ticket>)`, `RETIRED`, or
  `MOVED to <spec>#<id>`.
- Every Tier 0, 1 and 2 clause has at least one Example. Tier 3 clauses should.
- A Definition says what a term means, under the first clause to use it. It holds no SHALL, and changing it changes the
  clause (CLEAR 0.6, PROC-21).
- Cross-spec references carry the spec: `find-replace#3.2`.
- Quote IDs in YAML: `"2.10"`.
- Split a spec before it grows past about 40 live clauses, along a line a user would recognise, such as one window
  or one flow: Move deltas carry the clauses across, and each old ID stays as a tombstone that points to the new
  one. Reports, approvals and staleness are counted for a whole spec, so every change to a large spec is a large
  change. On 9 December 2026 three specs are past it: `find-replace` (74 live clauses), `markdown-conversion` (63)
  and `rendered-editing` (54).

## Deltas

Every change to clauses is a file `specs/<spec>/deltas/<ticket>-<kind>.md`, kind one of add, supersede, clarify,
retire, move, fix. A live clause's text changes only with a clarify delta in the same change that names it
(`clear/ids`, PROC-14). One ticket that changes two specs has a delta file in each, under the same key. Ticket
keys are `MS-<n>` (no tracker); each spec's first delta, `adopt.md`, is from before deltas were named by ticket.
A bug that shows a rule was missing is an Add, whose regression test cites the new clause and the violated one.
A bug in code that breaks a clause as it is written is a Fix. A change with no delta (a refactor) must pass the
existing evidence unchanged. A revert is a new delta: undo a merged change with a delta that supersedes or
retires its clauses, so the earlier wording returns under the next free ID and the ledger shows the change and
its undoing. New third-party dependencies need a delta. A delta whose change users can see says `visible: true`,
and the user docs change with it (`clear/docs`).

Each spec delta, from PROC-14 on, has a `**Product checks:**` line: the clauses it expects to be checked on the built
product, each with why no test can reach it, or `none`. Gate 1 sees there what the change will cost a person at each
release, and a clause that only a hand can check often means the contract lacks an entry point the evidence could
call. `clear/deltas` fails a spec delta the change adds without the line (CLEAR 0.5, PROC-14).

A Fix (CLEAR 0.6, PROC-20) names the clauses it fixes and nothing else, `clauses: { fix: ["2.5"] }`, and changes no
clause's text. A `**Missed:**` line says why the evidence didn't catch the fault, and a test of the auditor's that the
change adds or changes cites each clause and fails on the old code. `clear/deltas` checks all of it but the last, which
the auditor shows. If saying what the clause meant takes a decision, it is an Add.

From PROC-20 on, a spec delta also has (CLEAR 0.8):

- A check lane for each clause on its Product checks line, straight after the clause, as in
  `document-files#4.8 eye (needs app: …)`: `run`, when a runner that could drive the built app would settle it, or `eye`,
  when only a person can judge it. There is no such runner yet, so a person checks both by hand. The lanes say which
  checks a runner would take over.
- An answer to each hazard of `clear/hazards.md`, under a `**Hazards:**` label: `- H1: <the clauses it bears on and what
  they ask for there>`, or `- H4, H6–H8: don't apply, <why>`. Whether an answer is right is the approver's to judge.
- Whatever isn't intent under a last heading, `## Notes`: an answer to a finding or to the auditor's question, what was
  tried, a correction to a reason. No approval covers the Notes, so adding one costs none. An answer that changes what a
  clause means goes in the clause.
- Its contract change written before Gate 1: `approve` refuses Gate 1 while a file that the delta's `**Contract:**`
  paragraph names isn't there.

Gate 1's task in `clear todo` counts the lanes and names the hazards left unanswered. `clear/approvals` reports both, and
blocks nothing.

At Tier 2 and 3 a change that changes no clause's behaviour needs no delta when each of its commits names one of two
kinds, with a `Kind:` and a `Ticket:` line in its message (CLEAR 0.8, PROC-20):

- `Kind: looks`: how something appears where no clause describes it, such as a colour, a spacing or a font. The owner
  looks at a build before it merges.
- `Kind: upkeep`: version numbers, build settings, manifests.

`clear/deltas` fails such a commit when it changes a spec, a contract or evidence, or a file tagged with a Tier 0 or 1
clause. Reports it makes stale are run again. Where it changes a file tagged with a clause, the backward check
(`findings/<ticket>.md`) confirms that no clause's behaviour moved, and `clear/approvals` reports one without it. A look
that is changed back, argued over or broken later has shown that it matters: its next change writes the clause.

A fault found late, after the evidence passed or in a release, is a missing clause until shown otherwise. Decide first:
a Fix where a live clause already asks for the right behaviour, or a new clause or Example where none does. One that
fits no hazard adds a line to `clear/hazards.md`, with a process delta (CLEAR 0.8, PROC-20).

## Tags

- Contract files start with `// clear-contract: <spec>[, <spec>…]`.
- Implementation files (Swift, JavaScript, HTML, CSS) list the clauses they implement near the top, **one
  clause per line**, in ID order: `// clear-implements: <spec>#<id>`. Every file in `src/` and `app/` carries at
  least one. (Two branches adding clauses to one shared tag line would conflict.)
- Each audit test is preceded by `// clear-clause: <spec>#<id>[, …]` and its name starts `<spec>#<id>:`.
- A test that needs something a runner may lack says so on the line after its clause tag:
  `// clear-needs: display`. See Tests.
- Code shaped by a performance budget carries `// clear-budget: <spec>#<id>`. There are no budgets yet, so
  there is no optimised code: readable first.

## Tests

- Evidence uses Swift Testing. Results are PASS, FAIL, NOT RUN (a declared need the runner lacks, with the reason;
  it blocks the release until it passes elsewhere or a named person checks it by hand) and BACKLOG (no evidence
  yet; allowed at Tier 2 and 3, never at Tier 0 or 1).
- No new backlog (CLEAR 0.5, PROC-14). A clause that a spec delta adds or clarifies isn't left as BACKLOG: its test
  runs, or it declares `clear-needs: app` and says in its body what a person does, looks at and should see, which
  makes it NOT RUN and a hand check at the release. `clear/evidence` fails a change whose new delta leaves one.
  BACKLOG stays for the clauses that had no evidence when their spec was adopted, until they are paid down.
- A clause can pass while a test of it is switched off (`.disabled(…)`) beside one that runs. Each report lists
  those clauses (`switched_off`), and `clear status` counts them for each spec. The count changes no verdict
  (the owner's decision of 10 December 2026).
- Needs the runner can provide: `display` (a logged-in macOS session with a window server: WebKit and AppKit
  views), `network`, `app` (the built app running, which is never provided: those clauses are checked by hand).
  `clear/bin/clear` sets `CLEAR_PROVIDES` to what this runner has. Markdown Studio's evidence declares no needs
  yet, so on a runner without a display its WebKit and AppKit tests fail instead of giving NOT RUN; the auditor
  adds `clear-needs` lines as it next writes each spec's evidence.
- A hand check belongs to one clause. It lapses when the clause's text changes, when a file tagged
  `clear-implements` with that clause changes, when a file with no tag changes in the spec's units or in the app
  shell (`app/`, `Support/`, the Xcode project), or when the Xcode project's settings change apart from its two
  version numbers. A contract change counts through the tagged source that changes with it. So tag every source
  file, and keep each file to few clauses: a file tagged with many clauses lapses them all. A check's record holds
  the hash of everything it covers, so `clear status <spec>` and `clear todo` say which of these changed and name the
  files (CLEAR 0.8, PROC-19).
- At Tier 2 and 3 a hand check that lapsed only through a file with no tag, or the project's settings, can be renewed
  instead of made again (CLEAR 0.8, PROC-19). The backward check of the change says, for each such clause, whether its
  behaviour could have moved: `- CLEARS <spec>#<id>: <why not>` for one it clears, `- HOLDS <spec>#<id>: <why>` for one
  it can't. The person renews the cleared ones with one record, `clear/bin/clear renew <spec> --finding <file>`, and
  makes the others again. A renewed check is still carried from the build it was made on. The command refuses a finding
  that the auditor didn't commit, and a check whose clause or tagged files changed too.
- A hand check's note says, in the person's own words, what they did and saw: `handcheck` refuses a blank note and the
  placeholder `todo` shows. A tool that shows a check gives `--shown` and `--answered`, the times in UTC when the
  clause was put in front of the person and when they answered. `clear status` counts the hand checks and approvals
  that repeat an earlier one, and on the current build the checks answered within 5 seconds of being shown or recorded
  within 5 seconds of the one before (CLEAR 0.8, PROC-19).
- A hand check records the build it was made on. One that hasn't lapsed is carried into the next release, and
  `clear status` and the reports say so, with that build. It is done again once 5 releases of later versions than
  that build have been tagged. Sign one clause at a time, on the build that will ship: dozens signed in one minute
  were confirmed, not done, and say that the rules ask for more checks than a person can make.
- Each hand check is a debt, paid at every change that reaches its clause. `clear status` counts each spec's. Keep
  each test's `clear-needs` line accurate, move a clause to evidence that runs as soon as a runner can provide what
  it needs, and say in the test when only an eye can judge a clause, such as how a layout looks.
- Every test has a time limit: `time_limit` (seconds) in the spec's front matter, 60 when it sets none. A test past
  its limit is a FAIL that names the test and the limit. (Swift Testing's own `.timeLimit` takes whole minutes.)
- A test that measures (pixels, timing, colours) first measures a known reference in the same run, and fails as
  an instrument fault if the reference reads wrong.
- Property tests take their seed from `CLEAR_SEED` and print it on failure. A failure on a new seed is triaged by
  the auditor first: a wrong generator or oracle is fixed in the evidence, a code fault becomes a regression test
  with that seed.
- Keep shared helpers and fixtures small: a change to one that many specs share makes all their reports stale.
  Anything one spec needs lives in its own folder.

## Gates

- Gate 1 approves a delta: `clear/bin/clear approve <ticket> --spec <spec> --as <role> --gate 1`, by the spec
  owner at Tier 3, and by the spec owner and the product owner at Tier 2. A person holding two roles approves in
  each capacity, and at Tier 2 and 3 one approval may name several (`--as spec,product`); the record lists each.
  Before Gate 1, check each Example against the other clauses: an Example that another clause contradicts goes
  back to the drafter.
- Before Gate 2 the builder's session or a person uses the built app as a user would, around the change and not only on
  it: other sizes, other orders, a second window, the largest text. It follows no script. What it finds is a late fault
  (Deltas) (CLEAR 0.7, PROC-20).
- Gate 2 checks the evidence at Tier 2, on a sample of the delta's clauses: `--as evidence --gate 2`. Tier 3 has
  no Gate 2.
- An approval covers what was approved. Gate 1 records the intent (the spec's and its contracts' fingerprints) and
  Gate 2 the evidence fingerprint; a later change to either makes the approval stale, and it is given again. The
  tier a change is approved at is the base's, or the change's own when that is more critical, so a change can't
  lower the tier that judges it.
- At Tier 2 and 3 a delta needn't be approved before the build. A small change may take Gate 1 and Gate 2 in one
  sitting at the end, with the delta, the evidence and the report side by side: five clauses or fewer, no contract
  change, and no units changed but those its spec lists. Anything larger takes the gates in order.
- A release with only Tier 2 and 3 changes is released by policy: every report PASS and current, and no NOT RUN
  result without a hand check that stands. Nothing ships with a blocked or stale report.
- Settle a look on a trial build (CLEAR 0.5, PROC-14). A clause about how something looks or feels, such as a
  layout, a colour or the wording of a message, is a proposal until the owner has seen it on a trial build: the
  builder builds the change and installs it beside the released app, under its own name and bundle ID, never over
  it (`clear/roles/builder.md`). The owner changes the clause until it is right, and Gate 1 approves the settled
  clause once. Nothing in a trial counts: it has no approval, evidence, check or merge. The auditor still writes the
  evidence from the clause alone, without reading the trial's code, and the builder may keep whatever passes.

## Code

- Swift 6, default actor isolation MainActor, structured concurrency (async/await, Task, actors). No
  completion handlers, Combine or GCD in new code. `NavigationStack`/`NavigationSplitView`, never
  `NavigationView`.
- No global mutable state, no reflection-based dispatch. Pass dependencies in: clocks, user defaults,
  measuring functions. Small shared singletons already in the app (`ActiveDocument`) are wiring and live in
  `app/` or are injected.
- Use unique, greppable names. Duplication inside a unit beats a shared abstraction across units.
- Match the original app's code style and comment density.

## Commits

- Role settings belong to one checkout, never the shared config: with `extensions.worktreeConfig` on, run
  `git config --worktree core.hooksPath .githooks`,
  `git config --worktree clear.role <person|drafter|builder|auditor|toolsmith>`, `git config --worktree clear.tool …`
  and `git config --worktree clear.model …`. Never set `clear.*` or `core.hooksPath` without `--worktree`: every
  other checkout would inherit them.
- An agent never commits as a person (CLEAR 0.5, PROC-12). The person role is for what the owner does themselves,
  such as a Decided line, and a person's commit names no model: the owner's checkout sets `clear.role person` and no
  `clear.tool` or `clear.model`, so the hook writes `Tool: none` and `Model: none`. An agent commits in the role it
  worked in, with a tool and model that `clear/models.yaml` approves for it:
  `git -c clear.role=… -c clear.tool=… -c clear.model=… commit`.
- `git worktree add` copies these settings from the checkout it runs in, so a worktree made from the owner's checkout
  starts as `person`, with no model, and the roles check lets `person` write anything. Before a new worktree's first
  commit, set its own `clear.role`, `clear.tool` and `clear.model`, or give all three with each commit.
- One role per commit. `.githooks/prepare-commit-msg` writes the Role, Tool, Model and Session trailers from those
  settings; nobody types them. The builder never commits under `tests/audit/` or `findings/`, and the toolsmith
  commits only the process zone, each commit with its process delta.

## Checks

`clear/bin/clear check-pr` runs every check locally: ids, deltas, tags, roles, evidence, docs, hygiene, process and
interface, which fail it, and approvals, specs past 40 live clauses and provenance, which it lists as a report only.
There is no CI, so run it before every merge, in a detached worktree of the commit
(`git worktree add --detach <folder> <commit>`), so that nothing edits the files while it runs. The checks come
from the base: when a change edits `clear/bin/clear`, the base's copy runs them, so a change can't choose the
checks that judge it, and `--own` tries the change's own copy. The base's copy runs within what is left of
check-pr's time limit, and a copy that check-pr starts never starts another (CLEAR 0.5, PROC-13).

Each commit made since PROC-12 has the Role, Tool, Model and Session trailers, a person's commit names no model, and
an agent's tool and model are approved for its role in `clear/models.yaml` (`clear/provenance`, a report only for
now). A commit is judged by the rules it was made under. Every process delta is approved by a record as it is now,
and every process file a change touches is, as it is now, named on the `files:` line of a delta whose record holds it
(`clear/process`). A correction to a signed delta, or to a file it names, waits for a new signature. PROC-1 to PROC-11
were approved with an `approved_by` line, before an approval was a record: each stands as history while it is as
`clear/process-baseline.json` holds it, and an edit to one needs a record like any other (CLEAR 0.5, PROC-12).

Only reports written by `clear/bin/clear report` to `clear-records` count, and only approvals and hand checks
written there by a person running `clear/bin/clear approve`, `handcheck` or `renew`. An approval in a chat is not a
gate. Each report run adds its own record, filed under the spec's five fingerprints and the run, so no run writes
over another. A spec is current when the latest report for its fingerprints is PASS and no run on the same
fingerprints failed a test: a failure can't be re-run until it passes, only fixed in the code or the evidence.

`clear/bin/clear todo` lists what remains to be done before a release, worked out as `status` and `check-pr` work
it out, against `main` unless `--base` names another: the person's tasks (approvals, hand checks, process deltas to
sign) and an agent's (reports, findings to answer, backlog), each with the `clear/bin/clear` arguments that carry
it out. It prints the list and writes it to `clear/todo.json`, which isn't committed, for CLEARView's Tasks
section. Run it again after a change; the app says when the list may be out of date. `clear/bin/clear sign
<delta>` records the process owner's approval of a process delta on `clear-records`: their git `user.name`, the time,
and the hash of the delta and of each file its `files:` line names. It edits no file, and a delta carries no
`approved_by` line (CLEAR 0.5, PROC-12).

CLEARView runs `clear/bin/clear` for the person, only in a project they allow: `todo`, to bring the list up to date,
and a task's action once they have confirmed its command. An agent never approves, records or renews a hand check,
or signs a process delta, in Terminal or in CLEARView: those steps are the person's.

## The command

`clear/bin/clear` keeps what CLEAR 0.8 asks of a clear command. It calls no model and needs no network: the same
files, seed and environment give the same verdict. It works the fingerprints out again from the files in front of it
at every run. Agents and the person run the same subcommands and get the same lines. A failed check exits non-zero
and names the clause, file or commit at fault. A name that isn't a spec, an argument it doesn't know or a `--base`
that names no commit stops it before anything is built or written. Only `report`, `approve`, `handcheck`, `renew`
and `sign` add to the records, and they only ever add; only `worktree` and `todo` (`clear/todo.json`) write files;
`selftest` and `matrix` work in a clone or a worktree of their own, in a temporary folder, which they remove; and
every other subcommand only reads. Reports and approvals have a fixed shape, each spec is judged on its own units'
evidence, and it needs only git, Python's standard library and the Swift toolchain. Its version is pinned in
`clear/VERSION`.

Every run has a time limit: `CLEAR_RUN_LIMIT` seconds when that is set, otherwise an hour for `evidence`, `report`,
`check-pr` and `selftest` and ten minutes for the rest, with 30 minutes for the build and 15 for each audit target
within it. When a run ends, by finishing, failing or being stopped, every process it started ends with it, the test
runner's helpers included, and a stopped run fails and writes no record: a report of several specs writes all of
them or none. A run killed outright (`kill -9`) can't end anything, as nothing can catch that signal
(CLEAR 0.5, PROC-13).

Every run also keeps within two ceilings, read once a second while a program it started runs: 64 processes under it at
once, and 4 GB of disk filled, or `CLEAR_MAX_PROCESSES` and `CLEAR_MAX_DISK_GB`. A cold build of the units reaches 20
processes and 0.8 GB. A run that passes one is stopped like one past its time limit, and says which.

A run that writes a record, or builds and runs the evidence, takes its checkout's lock: `evidence`, `report`, `check-pr`,
`selftest`, `approve`, `handcheck`, `renew`, `sign` and `worktree`. A second one in the same worktree waits a minute
(`CLEAR_LOCK_WAIT`), saying for what, then refuses and names the run that holds it. The other subcommands run beside it,
and the runs a run starts itself share its lock. `report` writes nothing, and `check-pr` fails `clear/evidence`, when the
files they judge change while they run. Each run gives what it starts a temporary folder of its own as `TMPDIR`, and
removes it when it ends; a run killed outright leaves it behind (CLEAR 0.8, PROC-21).

`clear/bin/clear capabilities` prints, as JSON, the CLEAR version and the command's, its subcommands, by the names CLEAR
gives them, and its checks, with those that only report named again apart, so that a tool outside the repository, such
as CLEARView, can ask it before it relies on a subcommand. `clear/interface` holds the command to CLEAR's interface:
every subcommand it requires is there, every one `capabilities` lists runs, and every one that runs is listed.
`clear/bin/clear selftest`, in a clone with a copy of the records, shows each check passing a good change and rejecting
a bad one, as `check-pr` runs it, and runs `evidence`, `report` and `check-pr` past their limit, and `check-pr` against
a copy of itself, failing if anything is left running. The toolsmith runs it for every change to the command (CLEAR 0.5,
PROC-13).

`clear/bin/clear matrix --release <tag>` prints a release's traceability, a table for each spec and a row for each live
clause at the tag: the tests that cite it, and its result in the newest report on `clear-records` for the tag's files;
the files that implement it; the deltas that made it, each with the commit that added it and the approvals recorded for
its ticket; its last hand check; and the commits since the release before that changed any of those files, with those
that changed only `clear-` tag lines listed apart. `--json` prints the same as data (format 1). It works in a worktree
of the tag, which it removes however the run ends, so every file it reads is the release's; a tag from before CLEAR has
nothing to trace and is refused. This project names no hazards or controls, so the chain starts at the clause.
`selftest` runs it on the newest release, whole and past its limit, and fails if it leaves a worktree or a process
behind (CLEAR 0.5, PROC-15).

Every change to the command is the toolsmith's, with a process delta that says what was compared: the old and new
command run on the same inputs, in a copy of the repository, so that the trial writes no real record. A change that
could alter a verdict takes a new command version, which makes every report stale.

## Where this project departs from CLEAR 0.8

- There is no CI. `check-pr` runs locally before every merge and `report` after it, and `approve`, `handcheck`,
  `renew` and `sign` write a person's records. Nothing signs a report or a commit, so `clear/provenance` reads the
  trailers as they are written. `todo` writes `clear/todo.json` for CLEARView's Tasks section (PROC-11, PROC-12).
- Of the twelve checks CLEAR requires, `check-pr` runs `clear/ids`, `clear/deltas`, `clear/roles`,
  `clear/evidence`, `clear/docs`, `clear/hygiene` and `clear/interface` under those names, and each fails it.
  `clear/approvals` is in two parts. The process owner's approval of a process change is `clear/process`, which
  fails it. The spec gates are `clear/approvals`, a report only, as 0.5 lets a check start: at Tier 2 and 3 a
  delta needn't be approved before it is built, so a change is checked before its gates are given, and
  `clear todo` lists those still to give. `clear/provenance` is a report only (the owner's decision of 10 December
  2026). `clear/currency` is `clear status` at a release rather than a check on each change, as a change's report
  is written after it is committed. `clear/radius` isn't checked: each delta states its expected radius, and
  `clear radius` prints a spec's, but nothing compares them yet. `clear/budgets` has nothing to check, as no clause
  sets a budget. This project adds `clear/tags`, which fails it, and `clear/size`, a report only of the specs past
  40 live clauses.
- Of CLEAR's named subcommands, `examples` and `qualify` are left out (the owner's decision of 10 December 2026).
  `examples` needs each Example written so that a program can run it, and the spec's oracles callable from the
  command; until then the person checks each Example against the other clauses before Gate 1 (Gates). `qualify`
  runs candidate auditor models against a qualification set, but the command calls no model and there is no such
  set here: the process owner approves a model in `clear/models.yaml`, with a signed process delta. `ids` has no
  `--renumber`, as there is no CI to settle a clash between two changes. `tags` is this project's own.
- Checks the auditor observes on the built product are left out for now (the owner's brief of 10 December 2026). A
  person makes every check on the built product, as before, and `clear status` counts them (Tests). Nothing here
  keeps an `observed/` folder, an observation's key or the Tier 2 sample yet.
- The command is a script in `clear/bin/` with the project's facts in it, not one installed and pinned (PROC-21).
- `check-pr` and `report` build and run in the checkout they are started in, not in a copy made for the run, which would
  build the units from nothing each time. A run whose files change doesn't count instead (The command) (PROC-21).
- The disk ceiling counts the volume's free space, so another program that fills it counts too (PROC-21).
- `clear/deltas` doesn't check how a new clause is worded (EARS). The drafter follows it, and Gate 1 reads it (PROC-21).
- Nothing drives the built app yet, so its checks are made by hand (Deltas) (PROC-20).
- The evidence written so far makes its files under `FileManager.default.temporaryDirectory`, which ignores `TMPDIR`, so
  they go in the person's own temporary folder, each under a name of its own, and each test removes them. The auditor uses
  the run's folder in what it next writes (`clear/roles/auditor-evidence.md`) (PROC-21).
- The context budgets are counted by `status`, and nothing fails on them (PROC-21).
- The process deltas PROC-12 to PROC-21 say what else departs, each where it began.

## Context budgets

`clear/models.yaml` sets two, in tokens of four characters (CLEAR 0.8, PROC-21). The unit budget is what changing a unit
takes in one pass: its specs' clauses, its contract and its evidence. The regeneration budget is what regenerating a file
takes: the file, the clauses it implements, its contract and the evidence that cites them. `clear/bin/clear status` names
the units over the first, which are to be split, and counts the files over the second, which are patched and never
regenerated; `status <spec>` names each of the spec's files over it.

## Auditing without CI

The auditor works in a sandbox made by `clear/bin/clear worktree auditor <spec…> --export <dir>`: its role file,
`clear/environment.md`, `units/Package.swift`, every spec and delta, every contract and the named specs' existing
evidence, never the implementation. Its tests can't be built there, so a coordinating agent copies the evidence
back, runs it with `clear/bin/clear evidence` and returns only the results. The backward check is a fresh auditor
session on a full, read-only checkout.

## Project docs

User-visible changes still follow the documentation rules in `CLAUDE.md` (version history, guide, Help menu,
README). The user docs are Derived: the builder writes them, and they never count as evidence. A delta marked
`visible: true` needs `README.md` and `units/help/src/VersionHistory.swift` to change in the same change, which
`clear/docs` checks.
