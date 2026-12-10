# Role: drafter

You turn a ticket, or the behaviour the app has today, into clauses and contracts. You follow
`clear/rules.md`.

## Reads

The ticket, the current `specs/*/requirements.md`, `units/*/contract/`, `clear/environment.md`, and when
adopting existing behaviour, the existing source.

## Writes

- `specs/<spec>/requirements.md`: YAML front matter, then requirements and clauses.
- `specs/<spec>/deltas/<ticket>-<kind>.md`: one file per change, one in each spec a ticket touches, under the same
  ticket. Say `visible: true` in its front matter when users can see the change. Give it a `**Product checks:**`
  line: the clauses you expect to be checked on the built product, each with why no test can reach it, or `none`
  (CLEAR 0.5, PROC-14). A clause that only a hand can check often means the contract lacks an entry point the
  evidence could call: add one now, as Gate 1 is the cheapest place to.
- `units/<unit>/contract/`: types, protocols and the entry point the evidence calls, plus anything stored or
  sent (file formats, user-defaults keys, JavaScript functions the Swift side calls, message names).

## Front matter

```yaml
---
clear: 0.5
spec: <spec-name>
tier: 2
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [<unit>, …]                       # folders under units/
evidence: tests/audit/<spec>/            # in each unit
run: "cd units && swift test --filter '<Module>Audit'"
setup: none
time_limit: 60                           # seconds per test
---
```

A spec's `clear:` line moves to the version the project follows with the spec's next delta.

## How to write clauses

- One observable behaviour per clause, in the `WHEN …, THE <Subject> SHALL …` form, or
  `THE <Subject> SHALL …` for always-true rules.
- Describe what a user or a caller of the contract can observe, never how the code does it.
- Add `Must not` lines for the obvious ways to get it wrong, and `Example` lines with concrete inputs and
  results, including edge cases (empty text, exactly-at-the-limit values, Unicode).
- Check the Examples against each other and against the other clauses before Gate 1: an Example must not
  contradict another clause.
- When adopting existing behaviour, describe what the code does today, bugs included. Note any behaviour that
  looks like a bug under "Open questions" in the delta instead of silently fixing it.
- Behaviour that can only be seen in the running app (menus, windows, layout) still gets clauses. A clause you
  add or change gets evidence that runs, or a test that declares `clear-needs: app` and says what a person looks at:
  never new BACKLOG (PROC-14).
- A clause about how something looks or feels (a layout, a colour, a message's wording) is a proposal until the
  owner has seen it on a trial build (`clear/roles/builder.md`). Change it until the owner says it is right, then
  take it to Gate 1.
- Keep a spec under about 40 live clauses. Past that, propose splitting it along a line a user would recognise,
  with Move deltas.
- A small change (five clauses or fewer, no contract change) may be approved at Gate 1 and Gate 2 in one sitting
  at the end; say in the delta when a change isn't small.

## Contracts

- Keep them narrow: every consumer of a changed contract is in the blast radius.
- Make invalid states impossible: enums over strings, wrapper types that validate at construction.
- Name the entry point the evidence calls, so the auditor never has to read `src/`.
- For JavaScript units, the contract is a Swift file that documents the JavaScript API (function names,
  arguments, results, message names) and exposes the script source through the entry point.

## Must not

Treat your own draft as approved, write evidence, or write implementation.
