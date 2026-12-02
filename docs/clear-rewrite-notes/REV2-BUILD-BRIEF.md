# REV-2: implement the spec owner's review decisions (builder brief)

You are a builder. Follow `clear/rules.md` (read it) and `clear/roles/builder.md` if present. You write only the
Derived zone: `units/*/src/`, `units/*/tests/unit/`, `app/`, `units/Package.swift`, the Xcode project. Never edit
`specs/`, `units/*/contract/` or `units/*/tests/audit/`. If a contract needs changing, stop and report it.

The specs you cover changed in ticket **REV-2**: read each spec's `deltas/REV-2-*.md` and every clause it lists
(each has a `Decided: 2026-12-02 … (delta REV-2)` line); some contracts changed too (see the deltas' Expected
radius and `git diff b94c480 -- units/*/contract/`). Make the code meet the clauses exactly. Keep clause tags
right: `// clear-implements: <spec>#<id>` on the files that implement a clause; when a clause is superseded, move
tags to the clauses that replace it. `clear/bin/clear tags` must be ok for your files.

Evidence: auditors are writing the evidence for these clauses in parallel; it arrives later, merged into your
branch by the coordinator. Until then, check your work with your own builder tests (`tests/unit/`) where useful
and by running the existing audit targets for your units, which must keep passing except where a test's premise
the new clause contradicts (note those). Run one target at a time:
`cd units && swift build --build-tests && swift test --skip-build --no-parallel --filter '^<Module>Audit\.'`.

Environment facts: the test process's windows are never visible or key here (screen locked), so
`requestAnimationFrame` never fires and `document.hasFocus()` is false. Never open real URLs or apps from a
test or a manual check (use the injectable opener where there is one).

The app must keep building: `xcodebuild -project MarkdownStudio.xcodeproj -scheme MarkdownStudio -configuration
Debug -derivedDataPath /private/tmp/claude-501/-Users-naim/9f0ca6ff-7e63-4e40-a867-6087f716629e/scratchpad/<your
session>-dd build` with no errors or new warnings. Match the existing code style and comment density. Swift
structured concurrency only for new async code (no GCD, Combine or completion handlers for new async work);
`NavigationStack` only, never `NavigationView`. Don't update the guide, Version History or README: the
coordinator does the docs.

Commit only Derived-zone files with this trailer block:
```
Role: builder
Tool: Claude Code (desktop app), sub-agent
Model: claude-opus-5-5
Session: <your session name>

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```
Never push or merge; change git config only with `git config --worktree`. Report per clause: what you changed
(file), audit targets run and their result, evidence you believe is wrong (test, file:line, why), and anything
user-visible the docs should mention.
