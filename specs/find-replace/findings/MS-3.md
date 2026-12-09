# Findings: MS-3 · 2026-12-09
Auditor: Claude Sonnet 5.5 in Claude Code, fresh session

Scope: find-replace's delta `MS-3-add.md` and everything in the diff outside help. Help's delta, `units/help/` and the release files are in `specs/help/findings/MS-3.md`.

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| units/find-replace/contract/FindReplaceContract.swift:106-107 | New `FindError.tooSlow` case | find-replace#9.15 |
| units/find-replace/contract/FindReplaceContract.swift:40-41 | Doc comment: `FindResult.replaced` is nil, with `error` set, when the pane stopped before replacing | find-replace#6.7 |
| units/find-replace/src/FindTextMatcher.swift:13 | Tag find-replace#9.15 | find-replace#9.15 |
| units/find-replace/src/FindTextMatcher.swift:80-82 | `timeLimit` = 5 s, fixed | find-replace#9.15 |
| units/find-replace/src/FindTextMatcher.swift:83-87 | `matches(of:)` stops with `tooSlow` after 5 s, only when `search.isRegex` | find-replace#9.15, 9.12 |
| units/find-replace/src/FindTextMatcher.swift:91-96 | `replacementText` finds its match through the limited enumerator (regex only), so it can throw `tooSlow` | find-replace#9.15, 9.14 |
| units/find-replace/src/FindTextMatcher.swift:101-110 | `replacingAll` throws `tooSlow` before any text is built, so no partial text or count is returned | find-replace#9.15 |
| units/find-replace/src/FindTextMatcher.swift:113-139 | `enumerate`: ICU `.reportProgress`, deadline check on each callback, `stop` and throw when passed; `firstOnly` stops after the first match | find-replace#9.15 |
| units/find-replace/src/FindController.swift:23 | Tag find-replace#6.7 | find-replace#6.7 |
| units/find-replace/src/FindController.swift:237-239 | After Replace All, a result with `replaced == nil` and an error shows no status message; the error shows through `apply` | find-replace#6.7 (and 2.3) |
| units/source-pane/src/SourceEditor.swift:3,7 | Tags find-replace#4.7, #6.7 | find-replace#4.7, 6.7 |
| units/source-pane/src/SourceEditor.swift:462 | `runSearch`: the error text now depends on the thrown error ("Search took too long" for `tooSlow`, else "Invalid regular expression") | find-replace#4.7, 4.6 |
| units/source-pane/src/SourceEditor.swift:514-527 | `replaceMatch`: a throwing `replacementText` leaves the text, clears matches and highlights, sets the error | find-replace#6.7 |
| units/source-pane/src/SourceEditor.swift:531-541 | `replaceAll`: a throwing `replacingAll` leaves the text, clears matches and highlights, sets the error, returns `replaced` nil | find-replace#6.7 |
| units/source-pane/src/SourceEditor.swift:556-558 | `stopSearch(with:)` and `errorMessage(for:)` helpers | find-replace#4.7, 6.7, 4.6 |
| specs/find-replace/requirements.md | 4.7, 6.7, 9.15 added; front matter `clear: 1.2` to `0.4` | the delta; the front matter is PROC-9 (named in the delta) |
| units/find-replace/tests/audit/find-replace/DTextMatchingTooSlowTests.swift | Real-matcher tests of 9.15's Examples, `replacingAll`, `replacementText`, literal (9.12), invalid pattern (9.11), seed regression | find-replace#9.15, 9.12, 9.11 |
| units/find-replace/tests/audit/find-replace/DFindBarTooSlowTests.swift | Find controller with fake panes: error shown, cleared by the next search, Replace and Replace All | find-replace#4.7, 6.7 |
| units/find-replace/tests/audit/find-replace/DFindBarViewBacklog.swift:88-92 | Disabled BACKLOG test for the red text | find-replace#4.7 |
| units/find-replace/tests/audit/find-replace/DTextMatchingRegexTests.swift | Fuzz test also runs the literal query (9.12) and accepts `tooSlow` for valid patterns, stopping after 3 | find-replace#9.11, 9.12, 9.15 |
| units/source-pane/tests/audit/find-replace/DSourcePaneTooSlowTests.swift | Source pane with a matcher that throws `tooSlow`, and one real 5 s run | find-replace#4.7, 6.7, 6.3, 9.12 |

## Flags
- FLAG (no clause) `units/source-pane/src/SourceEditor.swift:514-527`: `replaceMatch` now routes every error from `replacementText`, not only `tooSlow`, through `stopSearch`. Before, an `invalidPattern` there returned the current result and left the matches alone. Now it clears matches and highlights and sets "Invalid regular expression". 4.6 covers a search that can't compile, and `replacementText` compiles the same pattern the earlier search did, so it should be unreachable, but the changed branch has no clause. Suggest: limit the new handling to `tooSlow`, or say in 6.7 that any error stops the replace the same way.
- FLAG (evidence weaker than clause) `units/find-replace/tests/audit/find-replace/DFindBarViewBacklog.swift:88-92` (4.7): "in red" has no running evidence. The one test for it is `.disabled("BACKLOG")`, and the model tests only check the text and the empty count. A find bar that showed the message in the primary colour would pass. Suggest: leave it on the backlog knowingly (the same as 4.6's red), or add the UI scenario test.
- FLAG (evidence weaker than clause) `units/find-replace/tests/audit/find-replace/DTextMatchingTooSlowTests.swift:530-547` (9.15's "WHILE Regular Expression is on"): `literalNeverTooSlow` uses literal queries that finish at once, so it would pass if the 5-second limit were also applied to literal searches. Only `limited: search.isRegex` in `FindTextMatcher.swift:86,101` keeps that true. Suggest: a test with a stubbed or injectable limit, or accept it as 9.12's evidence (9.12 holds while literals can't run away).
- No flag, tags: `FindTextMatcher.swift`, `FindController.swift` and `SourceEditor.swift` tag only clauses they implement, one per line. `FindController` isn't tagged 4.7, as it isn't for 4.6: it shows whatever `error` the pane returns (2.3, 4.5).
- No flag, tombstone: no test or tag cites a superseded find-replace clause. No find-replace clause is superseded.
- No flag, radius: every changed source file is in a unit the spec lists (find-replace, source-pane). The release files are in help's findings.
- No flag, no clause: the fixed 5 s `timeLimit` with no setting, and no retry, cache or fallback were added; 9.15 names the 5 s.

## Open
- `DTextMatchingTooSlowTests.swift:2` says "4 in all" of the 5-second waits; the file has five real waits (`exampleLazyAnchor`, `exampleBacktracking`, `replacingAllStops`, `replacementTextStops`, the seed regression), and `DSourcePaneTooSlowTests.exampleRealMatcher` adds a sixth. Comment only.
- `regexFuzz` stops after 3 `tooSlow` results (`DTextMatchingRegexTests.swift:214`), so the rest of its 300 cases are skipped on a seed that hits it; 9.11 is then checked on fewer cases. Fine for the seed run, but a person may want to know.
- `FindTextMatcher.swift:116-138`: the 5 seconds is measured at ICU's progress callbacks, not by a timer. 9.15 says "has been matching for 5 seconds"; the evidence shows `^+?é` and `(a+)+b` do report progress, but a pattern that spends long inside one ICU step without a callback would run on. Not judged here.
- `specs/find-replace/requirements.md:2`: `clear: 1.2` becomes `0.4` inside MS-3's diff (named in the delta, and a PROC-9 change). I treated it as out of scope.
- The delta's own Open item (the rendered pane's JavaScript engine may backtrack too) is left for a later ticket, so 4.7 and 9.15 cover the source pane only.
