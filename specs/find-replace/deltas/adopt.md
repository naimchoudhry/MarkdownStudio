---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 2
emergency: false
---
**Why:** adopting existing behaviour. Markdown Studio is rebuilt under CLEAR 1.2; these clauses describe find &
replace as release 1.7 does it (`FindController.swift`, `FindBar.swift`, `FindCommands` in `AppCommands.swift`, the
find parts of `SourceEditorView.swift`, `RenderedEditorView.swift`, `Editor/editor.js` and `Editor/htmleditor.js`,
and the target rules in `ContentView.swift`), bugs included.

One seam change is already decided and is described here, not a behaviour change: `FindEngine.replaceMatch` and
`replaceAll` now receive the raw Replace text, and each pane expands `$n` itself (in 1.7 the find controller turned
the text into an `NSRegularExpression` template for the source pane). The user-visible rules (9.8 for the source
pane, 9.9 for the rendered pane) are unchanged.

**Expected radius:** find-replace (contract additions: `FindMode.title`, `FindCommand`, `FindShortcut`,
`FindShortcutModifiers`, `FindMenuEntry`, `FindControlling`, `FindReplaceEntryPoint`), source-pane (FindEngine and
TextMatching use, highlights, reveal), markdown-editing and html-editing (the pages' find scripts behind
`RenderedFindScriptAPI`), rendered-pane (the rendered FindEngine, the `find` message, focus reporting), and `app/`
(menu, toolbar button, target rules when the source pane hides or the document has one pane).

**Open questions:**

1. `^` and `$` (9.5). Neither pane uses the multi-line option, so `^` and `$` match only at the start and end of the
   whole text. The in-app guide says they match "the start / end of a line (Markdown pane)" and gives the examples
   `^#{3} ` → `## ` and `\s+$` → removing trailing spaces, which don't work as described today (the first only
   changes a heading on line 1, the second only trailing space at the very end). Likely a bug: should both panes
   turn on multi-line matching?
2. Replace doesn't move on when the replacement still matches (6.1). The guide says Replace replaces the current
   match "and move[s] to the next one"; the code keeps the index, which moves on only because the replaced text no
   longer matches. Replacing "a" with "aa" replaces the same place again on every click.
3. Replacement rules differ between panes (9.8, 9.9): `$$` gives "$$" in the source pane and "$" in the rendered
   pane; `$12` with two groups gives "a2" in one and "" in the other; `$01` gives "whole match + 1" in one and group 1
   in the other; backslashes are escapes in the source pane and literal in the rendered pane. Should one rule be
   chosen for both?
4. Regular-expression dialects differ (9.6): ICU in the source pane, JavaScript with the `u` flag in the rendered
   pane, so `a\_b` or `(?i)` work in one pane only. The error text differs too (4.6): "Invalid regular expression"
   versus WebKit's longer message.
5. Use Selection for Find with the query the bar already holds, while the bar is hidden (7.3), shows the bar but
   doesn't search, so nothing is highlighted and the count may be stale from before the bar closed. Likely a bug.
6. ⌘F after closing a Find and Replace session shows the replace row again (1.1): `close()` keeps `showsReplace`.
   Intended?
7. Replace on a match inside an embedded HTML block in the Markdown rendered pane (11.4) does nothing and gives no
   feedback (no beep), and the current match stays on it, so repeated Replace clicks do nothing.
8. After Replace All the rendered pane makes match 1 current, while the source pane goes to the first match after
   the insertion point (11.7). Harmless but inconsistent.
9. A regular expression containing `\n` can match across blocks in the rendered pane (11.1); replacing such a match
   deletes across block boundaries and merges content. Unchecked edge.
10. Undo of a rendered-pane replacement is not specified: the page replaces text outside the browser's undo
    stack, so ⌘Z in the rendered pane may not undo it, though the guide says replacements can be undone with ⌘Z.
    Needs checking in the running app before a clause is written.
11. The match count and current index aren't reset when the bar closes (only the panes' highlights are). Not visible
    today, because Previous/Next and the counts are only shown while the bar is showing.
