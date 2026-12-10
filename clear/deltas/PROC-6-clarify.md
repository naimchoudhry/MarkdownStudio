---
kind: clarify
ticket: PROC-6
clauses: {}
emergency: false
approved_by: Naim Choudhry 2026-12-10
---

**Why:** when PROC-5 was committed (7 December 2026), its new worktree turned out to hold the owner's role settings,
though nobody had set them there. `git worktree add` copies the `config.worktree` of the checkout it runs in into the
new worktree (seen with git 2.54). So a worktree made from the owner's checkout starts with the hook on and
`clear.role person`, and with the owner's tool and model. An agent that works there without setting its own role
commits as `person`, and the roles check lets `person` write anything: it couldn't catch, say, a builder's commit
under `tests/audit/`.

The auditor's role file had a gap of its own: it said `git config clear.role auditor`, without `--worktree`. That
writes the shared config, which every checkout would inherit (PROC-4 removed a `clear.role auditor` from there). In a
worktree holding a copied `clear.role person` it changes nothing either, because a checkout's own setting wins.

- `clear/rules.md` now says, under Commits, that a new worktree starts with the settings of the checkout it was made
  from. Before its first commit, an agent sets the worktree's own role, tool and model, or gives the role with each
  commit as `git -c clear.role=<role> commit`.
- `clear/roles/auditor-evidence.md` now says `git config --worktree clear.role auditor`.

**Expected radius:** process files only; no clause, contract or evidence changes.
