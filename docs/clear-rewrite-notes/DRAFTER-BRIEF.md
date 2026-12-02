# Drafter brief: Markdown Studio CLEAR rewrite (shared by all four drafter groups)

You are the CLEAR **drafter** for part of Markdown Studio, a SwiftUI document-based macOS app (split Markdown
source / editable rendered WKWebView pane, find & replace, linked scrolling, outline folding, zoom, dark mode,
text and code files, HTML pages, JSON folding, help guide). The app is being rebuilt under CLEAR 1.2.
"Rebuilt" means restructured into CLEAR's form; the builder will later copy and adapt the original code.

## Read first

1. `clear/rules.md` and `clear/roles/drafter.md` in your worktree. Follow them exactly.
2. The CLEAR reference, sections "The principles" (C, L, E), "Clause IDs" and "Tests that prove intent":
   `CLEAR-Code-Principles.html` (the CLEAR 1.2 reference) (large HTML; skim with grep/sed).
3. The original app source in your worktree's `MarkdownStudio/` folder (Swift, and JavaScript in
   `MarkdownStudio/Editor/`). This is the behaviour you describe. Also `README.md` and
   `MarkdownStudio/Guide/GuideContent.swift` / `VersionHistory.swift` for what users were promised.
4. The existing contracts in `units/*/contract/`, especially the **seam contracts**, which you must not edit:
   `units/find-replace/contract/FindReplaceContract.swift`, `units/linked-scrolling/contract/LinkedScrollingContract.swift`,
   `units/syntax-colouring/contract/SyntaxColouringContract.swift`, `units/json-folding/contract/JSONFoldingContract.swift`.
   (Group D owns find-replace and linked-scrolling and may *add* to those two files but not change what's there;
   group C may add to syntax-colouring and json-folding in the same way.)
5. `units/Package.swift`: the units, their module names and which contracts each may import. Don't edit it. If a
   contract needs a dependency that isn't listed, say so in your report.

## What you write

For each spec in your group:
- `specs/<spec>/requirements.md` (policy specs: `specs/policies/<spec>/requirements.md`): YAML front matter as in
  the drafter role, then `### Requirement N: <title>` sections with written-out clause IDs `[N.M]`.
- `specs/<spec>/deltas/adopt.md`: front matter `kind: adopt`, `ticket: adopt`, `clauses: { add: [all] }`, `tier`,
  `emergency: false`; then **Why** (adopting existing behaviour), **Expected radius**, and **Open questions**:
  behaviour that looks like a bug or is ambiguous. Describe today's behaviour in the clauses even where it looks
  wrong, and raise it here.

For each unit in your group, the contract in `units/<unit>/contract/` (delete its `Placeholder.swift`):
- Public types, protocols and values other units or the evidence use. Narrow. Enums over strings.
- **Stored state is contract**: user-defaults keys and their stored values, bookmarks, file encodings, the
  window tabbing identifier. These must stay compatible with release 1.7 (the original code), so a user's
  settings still read after upgrading. Write them as public constants.
- **The entry point**: a protocol `<Module>EntryPoint` with static requirements (factories) that the builder's
  `public enum <Module>Unit: <Module>EntryPoint` in `src/` will implement, so the evidence calls
  `<Module>Unit.make…()` and never needs `src/`. Inject dependencies (clock, `UserDefaults`, text measuring,
  file access) through these factories so the evidence can control them.
- For JavaScript units: a Swift enum documenting the JavaScript API (functions the Swift side calls, their
  arguments and JSON results, messages the page posts, CSS classes or attributes other units rely on), and an
  entry point that returns the script source / page HTML.
- SwiftUI views and AppKit classes a unit provides to the app can be named in the entry point
  (e.g. `static func makeFindBar(...) -> some View` is not allowed in a protocol with `some`; use
  `AnyView` or a concrete public view type declared in the contract only if it has no logic). Prefer: the
  contract describes the model/controller the view drives; views are reached through factories returning
  `AnyView`.
- Every contract file starts with `// clear-contract: <spec>[, <spec>]`.
- It must compile: `cd units && swift build --target <Module>Contract`.
- Swift 6, default MainActor isolation (see `settings` in Package.swift). Mark pure value types `nonisolated`
  and `Sendable` where they cross actors.

## Clause guidance

- Cover every behaviour a user can observe in your area, including menus, shortcuts, toolbar buttons and their
  enabled/disabled rules, help tags only where they carry information (shortcut hints), defaults, and limits.
  Concrete numbers from the code (sizes, delays, thresholds, levels) belong in clauses when a user could notice
  them; pure implementation timing (a 50 ms layout retry) does not.
- Each clause gets `Must not` lines for the obvious failure, and Tier 2 clauses at least one `Example` with
  concrete input and output (Tier 3: Examples where they help). Include edge cases.
- Subjects: `THE Source_Pane`, `THE Rendered_Pane`, `THE Find_Bar`, `THE Markdown_Converter`, etc.
- Keep clauses testable through the contract you write. If a behaviour can only be seen in the running app,
  still write the clause; its evidence may be a UI scenario test (BACKLOG for Tier 3).
- No behaviour the app doesn't have. No new features.

## Commit

In your worktree, commit your files (only `specs/` and `units/*/contract/`) with a message ending in these
trailers, and the co-author line:

```
Role: drafter
Tool: Claude Code (desktop app), sub-agent
Model: claude-opus-5-5
Session: draft-<group>

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```

Don't push, don't merge, don't touch other worktrees.

## Report (your final message)

- Specs written, with tier and clause count each.
- Contract files, and the entry point protocol of each unit.
- Contract gaps or seam changes you'd propose (and why).
- Package.swift dependency changes needed.
- Open questions / suspected bugs (also in adopt.md).
- Anything another group must know (names they must use).
