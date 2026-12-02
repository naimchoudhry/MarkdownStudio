# Builder brief: Markdown Studio CLEAR rewrite

You are the CLEAR **builder** for some units of Markdown Studio. Read `clear/rules.md` and
`clear/roles/builder.md` in your worktree and follow them.

## The job

Write each unit's implementation in `units/<unit>/src/` so that it satisfies its contract and its spec
(`specs/<spec>/requirements.md`), **reusing the original app's code**: the original source is in your
worktree's `MarkdownStudio/` folder (Swift, and JavaScript in `MarkdownStudio/Editor/`). Copy, move and adapt
it; don't rewrite working code for its own sake. Keep the original style and comment density.

- Implement the entry point: `public enum <Module>Unit: <Module>EntryPoint` with exactly the contract's
  signatures. Delete the unit's `src/Placeholder.swift`.
- A unit's `src/` imports its own contract and the **contracts** of other units only (see
  `units/Package.swift`), never another unit's implementation. Where the original code reached across
  (e.g. `ActiveDocument.shared`, `ViewZoom.isPinching`, `FolderAccess.shared`), take the dependency as an
  injected parameter, as the contract says.
- No global mutable state: inject `UserDefaults`, clocks, measuring functions and window environments as the
  contract's factories specify. Static constants are fine.
- JavaScript and HTML go in `src/Resources/` (delete the `.gitkeep`) and are read with `Bundle.module`.
- Tag every file in `src/` (Swift, JS, HTML, CSS) near the top with the clauses it implements:
  `// clear-implements: <spec>#<id>, <spec>#<id>` (HTML: `<!-- clear-implements: … -->`). Cite live clause IDs
  only. `clear/bin/clear tags` checks them.
- Implement what the clauses describe, including behaviour the drafter flagged as a suspected bug: today's
  behaviour is the spec until the owner changes it. Add nothing no clause asks for.
- Swift 6 with default MainActor isolation (the package sets it). Structured concurrency only.

## Evidence

The auditors are writing evidence in `units/<unit>/tests/audit/` on other branches; it isn't in your
worktree yet. You **never edit** anything under `tests/audit/`. Until it arrives:

1. Make your targets build: `cd units && swift build --target <Module>` for each unit.
2. You may write builder tests in `units/<unit>/tests/unit/` (add a `<Module>UnitTests` test target to
   `units/Package.swift` only if you do), but they never count as evidence.

When I merge the evidence into your branch, I'll tell you. Then run it with
`cd units && swift test --filter '<Module>Audit'` (or `clear/bin/clear evidence <spec>`) and change `src/`
until it passes. If a test contradicts a clause or the contract, don't edit it: report it.

Build with `swift build` normally; `units/.build/` is git-ignored.

## Contract problems

If a contract can't be implemented as written (a signature that can't work, a missing dependency), stop and
report it rather than changing the contract. Changing `units/*/contract/` or `specs/` is not your role. A
`units/Package.swift` change that only adds a unit-test target or resources is fine; one that changes which
contracts a target imports needs approval, so report it.

## Commit

Commit only `units/*/src/`, `units/*/tests/unit/` and (if needed) `units/Package.swift`, with:

```
Role: builder
Tool: Claude Code (desktop app), sub-agent
Model: claude-opus-5-5
Session: build-<group>

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

Don't push or merge.

## Report (final message)

Per unit: what was copied from where, what was adapted, entry point done, build status, evidence status (if
merged), any contract problems, any clause you couldn't meet, and anything app/ must wire.
