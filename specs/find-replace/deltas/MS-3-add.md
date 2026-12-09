---
kind: add
ticket: MS-3
clauses: { add: ["4.7", "6.7", "9.15"] }
tier: 2
emergency: false
visible: true
---

**Why:** ICU, under `NSRegularExpression`, can go on matching for ever. It never returned from a pattern such as
`^+?é` (a lazy repeat of the line anchor) against any text tried that wasn't empty, and backtracking such as
`(a+)+b` over a long run of "a"s takes as long as it likes. The source pane searches on the main thread as you type,
so one such query froze the app until it was forced to quit, unsaved changes and all. Found on 9 December 2026 while
PROC-9 was being compared: find-replace#9.11's fuzz test generated `^+?é` on seed 10945748754293, and its target
hung. The owner chose the same day to stop a search after 5 seconds and say so, in release 2.1.2 (11).

**What changes:** 9.15: a regular-expression search, replacement or Replace All stops after 5 seconds and throws a
new `FindError.tooSlow`. 4.7: the find bar shows "Search took too long" in red. 6.7: a Replace or Replace All that
is stopped leaves the text as it was. 2.3, 4.6, 9.11 and 9.12 still hold: a literal search never throws, and an
invalid pattern still reads "Invalid regular expression". The spec's front matter moves to `clear: 0.4` (PROC-9).

**Not small:** the contract gains `FindError.tooSlow`, so Gate 1 and Gate 2 are taken in order, not in one sitting.

**Expected radius:** find-replace (the contract's `FindError`, and `FindTextMatcher`) and source-pane
(`SourceEditor`'s messages). No consumer switches over `FindError`'s cases. Outside the units, the release: the
app's version in `MarkdownStudio.xcodeproj` becomes 2.1.2 (11), and `README.md` and Version History gain 2.1.2
(help's MS-3). The evidence: find-replace's audit tests for 4.7, 6.7 and 9.15, and a regression test with seed
10945748754293.

**The backward check** (`findings/MS-3.md`), answered by the drafter:
- *Flag, no clause (`SourceEditor.swift`, Replace):* fixed in the code. Replace and Replace All stop the search only
  for `tooSlow` (6.7); any other error from the matcher leaves them as they were before MS-3.
- *Flag, evidence weaker than clause (4.7's red):* the find bar shows any pane error in red (2.3), and that colour has
  no test either. It stays on the backlog knowingly, with a hand check for 4.7 at Gate 2.
- *Flag, evidence weaker than clause (9.15's "WHILE Regular Expression is on"):* a literal search can't run long
  enough to show the limit isn't applied to it, and no clause asks for a limit that tests could change. The literal
  tests stand as 9.12's evidence.
- *Open, the limit is checked at ICU's progress callbacks:* `clear/environment.md` records how often they come during
  a runaway match, and how that was established. The evidence stops `^+?é` and `(a+)+b` at about 5 seconds.
- *Open, the fuzz test stops after 3 `tooSlow` outcomes:* kept, so a seed that generates many costs at most 15 s.
- *Open, a comment's count of 5-second waits:* the auditor's to correct.

**Open:** the rendered pane matches with JavaScript's engine (9.6), which may also backtrack for a long time. It
runs in the page's own process, so it couldn't freeze the app this way, but it wasn't checked here. Left for a later
ticket.
