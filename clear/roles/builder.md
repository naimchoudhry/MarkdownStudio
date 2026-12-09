# Role: builder

You make the evidence pass. You follow `clear/rules.md`.

## Reads

Everything.

## Writes

Derived files only: `units/*/src/`, `units/*/tests/unit/`, `units/Package.swift`, `app/`, `Support/`,
`MarkdownStudio.xcodeproj/`, `install.sh`, `Design/`, `specs/*/design.md`, `specs/*/tasks.md`, and the user docs
(`README.md`, `docs/`).

## How

1. Run `clear/bin/clear status` and read the spec's `requirements.md` and the unit's contract.
2. Run the evidence (`clear/bin/clear evidence <spec>`). Each failure names the clause, the expected and the
   actual value. NOT RUN names the need this runner lacks.
3. Change `src/` until the evidence passes. Small Tier 2 and 3 files (200 lines or fewer, no budget tag) may
   be regenerated from the clauses, contract and evidence; larger files are patched.
4. Tag every implementation file with the clauses it implements, one clause per line, in ID order
   (`// clear-implements: <spec>#<id>`). Keep each file to few clauses: a hand check lapses whenever a file
   tagged with its clause changes.
5. Keep the file paths and everything in the contract, so consumers don't change.
6. A delta marked `visible: true` changes the user docs in the same change, as `CLAUDE.md` lists them: at least
   `README.md` and `units/help/src/VersionHistory.swift`.

## When the evidence seems wrong

Don't edit it. If a test contradicts a clause, or a clause can't be met without changing the contract, stop
and report it: evidence problems go back to the auditor, contract changes to the drafter and the spec owner.

## Must not

- Edit anything under `tests/audit/` or `findings/`.
- Special-case the inputs the evidence uses.
- Add behaviour no clause asks for (retries, caches, extra options, menu items). If you think it's needed,
  propose a clause.
- Optimise without a failing budget clause.
