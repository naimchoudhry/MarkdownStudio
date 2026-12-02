---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 3
emergency: false
---

**Why:** adopting JSON folding as it behaves in release 1.7 (`CodeFolding.swift`, the folding hooks in
`SourceEditorView.swift`, and the Fold All / Unfold All buttons in `SourceHeader` in `ContentView.swift`), so it can
be rebuilt under CLEAR. The clauses describe today's behaviour, including the points below.

**Expected radius:** json-folding (contract additions: `JSONFoldingLanguage`, `JSONBlock`, `JSONFold`,
`JSONFoldMarker`, `JSONFoldingAppearance`, `JSONFoldingHeaderButtons`, `JSONFoldModelling`,
`JSONFoldingEntryPoint`; `import SwiftUI` added for `AnyView`; nothing existing changed). Consumers: source-pane
(attaches the controller, forwards edits, clicks and find reveals) and `app/` (creates the folding per window and
puts the header buttons in the JSON pane header).

**Open questions:**

1. **Bracket kinds aren't matched (1.2).** `{` can be closed by `]` and `[` by `}`, so in invalid JSON a block can
   run between mismatched brackets. Should mismatched pairs be ignored?
2. **Comments in JSONC/JSON5 aren't skipped.** Brackets and quotes inside `// …` or `/* … */` comments count, and
   JSON5's single-quoted strings aren't treated as strings, so an apostrophe or bracket in a comment can pair
   brackets wrongly.
3. **Fold All moves the selection out of only the first fold (2.6).** An insertion point inside a later fold ends
   up in hidden text, where typing is invisible (and then unfolds that block, by 3.1).
4. **Only the selection's start is checked (2.6).** A selection that starts before a block and ends inside it is
   left as is when the block folds, so part of it is hidden.
5. **Arrow keys can move the insertion point into hidden text.** Nothing keeps the insertion point out of a fold
   after folding; typing there unfolds the block (3.1), so nothing is lost, but the caret is invisible meanwhile.
6. **Undo doesn't restore folds.** An edit that touched a fold unfolds it, and undoing the edit leaves it unfolded.
7. **Unfold All is enabled with nothing folded, and Fold All with nothing to fold (2.5).** They do nothing then.
8. **Inserting just before a closing bracket unfolds, but just before an opening bracket doesn't (3.1)**: the
   first is inside the block, the second outside. Stated as is.
