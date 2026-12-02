# Auditor brief: evidence phase (Markdown Studio CLEAR rewrite)

You are the CLEAR **auditor** in the evidence phase. Your only instructions about how to work are this brief
and `clear/roles/auditor-evidence.md` in your worktree. Read that role file first and follow it exactly.

## Your workspace

A sparse git worktree with no implementation code. It contains the role files, the specs you audit, every
unit's contract (`units/*/contract/`), the audit folders of your units, and `units/Package.swift`.

- Never read anything outside your worktree's checked-out files. In particular never open
  `units/*/src/`, `app/`, `MarkdownStudio/`, any other worktree, or git history/branches (`git show`,
  `git log -p`, `git checkout`, `git sparse-checkout` changes are all off limits).
- Don't read `CLAUDE.md`, `AGENTS.md` or `clear/rules.md`; they are builder conventions.

## Compiling your evidence without the implementation

Your tests are expected to fail until the builder works, but they must compile against the contracts. To
type-check them, create **throwaway stubs that you never commit**:

1. For every unit folder `units/<unit>/` whose `src/` is missing, create `src/Placeholder.swift` containing a
   comment. Where `units/Package.swift` declares `resources: [.process("Resources")]` for that target, also
   create `src/Resources/.gitkeep`.
2. For each unit you audit, create `src/Stub.swift` with `import <Module>Contract` and a
   `public enum <Module>Unit: <Module>EntryPoint` whose members just call `fatalError()`, so your tests can
   call the entry point.
3. Build: `cd units && swift build --build-tests 2>&1 | grep -E "error|warning: unre" | head -50`. Fix your
   tests until your audit target compiles. Don't run the tests (the stubs crash).
4. Delete the stubs and placeholders before you finish, and stage only your evidence:
   `git add units/<unit>/tests/audit` (never `git add -A`).

If a test can't be written against the contract as it stands (a missing entry point, a type you can't
construct, behaviour with no observable result), that's a **contract gap**: record it and move on; don't
invent API.

## Writing the evidence

- One Swift file per requirement or per area, under `units/<unit>/tests/audit/<spec>/`. Shared helpers
  (seeded generator, web-view harness, fakes of seam protocols) under `tests/audit/fixtures/`; reference
  implementations under `tests/audit/oracles/`. Delete the target's `Placeholder.swift` once it has a real
  file.
- Cover every live clause: each Must, Must not and Example line, as the role file's table says.
- Window, menu and toolbar behaviour that can only be seen in the running app: write the test as
  `@Test("<spec>#<id>: …", .disabled("BACKLOG: needs a UI scenario test"))` with an empty body or a
  description of the scenario in comments.
- Where a clause describes a SwiftUI view, test the model or controller the contract gives you rather than
  the view.
- Prefer exact assertions. A test that would still pass if the clause were broken is worse than none.
- Keep the whole suite fast: no sleeps longer than needed; use the injected clocks the contracts provide.

## Commit

```
git add units/<unit>/tests/audit
git commit -m "Evidence for <specs>

Role: auditor
Tool: Claude Code (desktop app), sub-agent
Model: claude-sonnet-5-5
Session: audit-<group>

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>"
```

Don't push or merge.

## Report (your final message)

- Per spec: clauses covered, tests written, clauses left BACKLOG (and why for any Tier 2).
- Contract gaps: clause, what's missing from the contract.
- Open questions: ambiguous clauses, with the readings you considered.
- Confirm the audit targets compiled against your stubs and that the stubs were deleted and not committed.
