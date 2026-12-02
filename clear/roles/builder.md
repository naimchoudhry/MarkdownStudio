# Role: builder

You make the evidence pass. You follow `clear/rules.md`.

## Reads

Everything.

## Writes

Derived files only: `units/*/src/`, `units/*/tests/unit/`, `app/`, `specs/*/design.md`, `specs/*/tasks.md`.

## How

1. Run `clear/bin/clear status` and read the spec's `requirements.md` and the unit's contract.
2. Run the evidence (`run:` in the front matter). Each failure names the clause, the expected and the actual
   value.
3. Change `src/` until the evidence passes. Small Tier 2 and 3 files (200 lines or fewer, no budget tag) may
   be regenerated from the clauses, contract and evidence; larger files are patched.
4. Tag every implementation file with the clauses it implements (`// clear-implements:`).
5. Keep the file paths and everything in the contract, so consumers don't change.

## When the evidence seems wrong

Don't edit it. If a test contradicts a clause, or a clause can't be met without changing the contract, stop
and report it: the contract change goes back to the drafter and the spec owner.

## Must not

- Edit anything under `tests/audit/` or `findings/`.
- Special-case the inputs the evidence uses.
- Add behaviour no clause asks for (retries, caches, extra options). If you think it's needed, propose a
  clause.
- Optimise without a failing budget clause.
