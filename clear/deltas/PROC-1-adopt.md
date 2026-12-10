---
kind: process
ticket: PROC-1
approved_by: Naim Choudhry 2026-12-10
---
Why: Markdown Studio is rebuilt under CLEAR 1.2, on branch `clear-rewrite` (from `develop`), reusing the
original code where it fits.

What this adds:
- `clear/` with the rules, role files, tiers, models and dependency policy, and the `clear` command.
- One Swift package, `units/`, with a contract, implementation and audit target per unit, and `app/` as the
  composition root.
- AGENTS.md and a line at the top of CLAUDE.md pointing every agent tool at `clear/rules.md`.
- `.githooks/prepare-commit-msg` for role trailers.

Known gaps, accepted for now (one-person team, Tier 2 and 3 only):
- Builder and auditor are different models from the same vendor (Opus and Sonnet). CLEAR prefers another
  vendor.
- Auditor isolation is a sparse worktree and a separate sub-agent session: a convention, not a boundary.
- No auditor qualification set yet (`clear/qualification/`), so the auditor's catch rate is unmeasured.
- No CI: `clear/bin/clear` runs the checks locally and writes reports to a local `clear-records` branch.
- No signing identities per role; role is recorded in commit trailers only.
