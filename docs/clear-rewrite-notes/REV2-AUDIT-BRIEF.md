# REV-2: evidence for the spec owner's review decisions (auditor brief)

You are an auditor (evidence phase). Your only instructions on how to work are `clear/roles/auditor-evidence.md`
in your worktree: read it first and follow it. You work from the specs and contracts only; never read
`units/*/src/`, `app/` or `tests/unit/`.

The specs you cover changed in ticket **REV-2**: read each spec's `deltas/REV-2-*.md`, then the clauses it lists
(each carries a `Decided: 2026-12-02 … (delta REV-2)` line). For every added or changed clause, write or update
evidence so it matches the clause exactly: Must, Must not and every Example, as your role file says. A clause
marked SUPERSEDED is a tombstone: move its evidence to the clauses that replace it (re-tag and rename the tests),
and delete tests whose premise the new clauses contradict. Don't touch evidence for clauses that didn't change.

Environment facts:
- The test process's windows are never visible or key here (screen locked): `requestAnimationFrame` never fires
  and `document.hasFocus()` is false. Never wait on a frame or a key window without a time limit; behaviour that
  genuinely needs one is `.disabled("BACKLOG: needs a key, visible window")` (Tier 3), or test the end state.
- Pixel colours: read them through an sRGB-tagged bitmap you create (`NSBitmapImageRep(... colorSpaceName:
  .deviceRGB ...).retagging(with: .sRGB)` then `view.cacheDisplay(in:to:)`); `bitmapImageRepForCachingDisplay`
  inside a window misreads colours.
- Your sparse worktree has no `src`, so the package doesn't build there. To compile and run: `git archive HEAD`
  of branch `clear-rewrite` into a fresh scratch folder, copy your `tests/audit` changes over it, and run there
  (`cd units && swift build --build-tests && swift test --skip-build --no-parallel --filter '^<Module>Audit\.'`).
  Don't open or read anything under `src/` in that copy. The implementation may not yet meet the new clauses
  (and may not compile where a contract gained a member): new tests failing for that reason is expected. Make sure
  your tests compile against the contracts.

Commit only under `units/*/tests/audit/` (and `specs/*/findings/` if you write findings) with this trailer block:
```
Role: auditor
Tool: Claude Code (desktop app), sub-agent
Model: claude-sonnet-5-5
Session: <your session name>

Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>
```
Never push or merge; change git config only with `git config --worktree`. Report: tests added, changed, moved or
deleted (names), which you expect to fail until the code changes and why, contract gaps and open questions.
