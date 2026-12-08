# CLEAR rules for Markdown Studio

Markdown Studio follows CLEAR 0.2 (Clause-anchored contracts, Ledgered change, Explicit local units,
Audited independently, Regenerable not repaired). Every agent except the auditor follows this file. The
auditor follows only its role file in `clear/roles/`.

Run `clear/bin/clear status` at the start of a session. If a spec is current, start from its
`requirements.md` instead of re-reading source.

## Zones

| Zone | Paths | Written by | Changed by |
|---|---|---|---|
| Source | `specs/*/requirements.md`, `specs/*/deltas/`, `units/*/contract/` | Drafter or a person | A delta that the spec owner approves |
| Evidence | `units/*/tests/audit/`, `specs/*/findings/` | Auditor only | The auditor, from the spec and contracts alone |
| Derived | `units/*/src/`, `units/*/tests/unit/`, `app/`, `specs/*/design.md`, `specs/*/tasks.md` | Builder or a person | Anything that passes the evidence |
| Process | `clear/`, `.githooks/`, `AGENTS.md`, `CLAUDE.md` | A person | The process owner, with a delta in `clear/deltas/` |
| Records | the `clear-records` branch | `clear/bin/clear report` only | Never rewritten |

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

## Clauses

```
- [2.4] WHEN <trigger>, THE <Subject> SHALL <behaviour>.
  - Must not: <what must never happen>
  - Example: <concrete input> → <concrete result>
  - Decided: 2026-12-01. <why>
```

- IDs are written out and permanent once cited. Never renumber, reuse or insert; append the next free ID.
- A removed clause stays as a tombstone: `- [2.1] SUPERSEDED by 2.4 on <date> (delta <ticket>)`, `RETIRED`, or
  `MOVED to <spec>#<id>`.
- Every Tier 2 clause has at least one Example. Tier 3 clauses should.
- Cross-spec references carry the spec: `find-replace#3.2`.
- Quote IDs in YAML: `"2.10"`.

## Deltas

Every change to clauses is a file `specs/<spec>/deltas/<ticket>-<kind>.md`, kind one of add, supersede,
clarify, retire, move. A bug fix is an Add whose regression test cites the new clause and the violated one.
A change with no delta (a refactor) must pass the existing evidence unchanged. A revert takes its delta with
it. New third-party dependencies need a delta.

## Tags

- Contract files start with `// clear-contract: <spec>[, <spec>…]`.
- Implementation files (Swift, JavaScript, HTML/CSS) list the clauses they implement near the top:
  `// clear-implements: <spec>#<id>, <spec>#<id>`. Every file in `src/` carries at least one tag.
- Each audit test is preceded by `// clear-clause: <spec>#<id>[, …]` and its name starts `<spec>#<id>:`.
- Code shaped by a performance budget carries `// clear-budget: <spec>#<id>`. There are no budgets yet, so
  there is no optimised code: readable first.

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
  `git config --worktree clear.role <person|drafter|builder|auditor>`, `git config --worktree clear.tool …` and
  `git config --worktree clear.model …`. Never set `clear.*` or `core.hooksPath` without `--worktree`: every other
  checkout would inherit them.
- `git worktree add` copies these settings from the checkout it runs in, so a worktree made from a person's
  checkout starts as `person`, and the roles check lets `person` write anything. Before a new worktree's first
  commit, set its own `clear.role`, `clear.tool` and `clear.model`, or give the role with each commit:
  `git -c clear.role=<role> commit`.
- One role per commit. The builder never commits under `tests/audit/` or `findings/`.

## Checks

`clear/bin/clear check-pr` runs every required check locally: ids, deltas, tags, roles, evidence, radius.
It also lists, as a report only, the process deltas in `clear/deltas/` that the process owner hasn't signed.
Run it before asking for review. Only reports written by `clear/bin/clear report` to `clear-records` count.

## Project docs

User-visible changes still follow the documentation rules in `CLAUDE.md` (version history, guide, Help menu,
README).
