# Findings: clear-rewrite-backward-3 · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

Reviewed: units/json-folding/src/{JSONFoldingUnit,JSONFoldModel,JSONFolding}.swift, and the folding hooks in units/source-pane/src/{SourceEditor,SourceTextView}.swift.

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| SourceEditor.swift:123-133 | Attach folding when language is json, detach (unfold all, remove margin) when it stops | json-folding#1.1 |
| JSONFoldModel.swift:30-58 | Block finding: nesting pairs, any closer closes, string/escape aware, multi-line only, depth, ordered by opener | json-folding#1.2 |
| JSONFoldModel.swift:61-69; JSONFolding.swift:229-253 | One chevron per line for the first visible block, down/right symbols, bold 10 pt, secondary colour, 16 pt margin in text background, arrow cursor | json-folding#1.3 |
| JSONFoldModel.swift:73-82; JSONFolding.swift:244-248 | Margin click toggles the line's block | json-folding#2.1 |
| JSONFolding.swift:134-165; JSONFoldModel.swift:121-128 | Hidden text drawn as null glyphs, `…` for the char after the opener, line breaks zero-width | json-folding#2.2 |
| JSONFoldModel.swift:121-128 | Outer fold decides hiding; inner fold remembered | json-folding#2.3 |
| SourceTextView.swift:41-55; JSONFolding.swift:76-80 | Single click on `…` unfolds | json-folding#2.4 |
| JSONFoldingUnit.swift:25-44; JSONFoldModel.swift:85-96 | Fold All (depth >= 1) / Unfold All header buttons | json-folding#2.5 |
| JSONFoldModel.swift:97-119 | Selection moved after the closer when folding hides it; first outermost fold for Fold All | json-folding#2.6 |
| JSONFolding.swift:134-160 | Folding is display-only; text unchanged | json-folding#2.7 |
| JSONFoldModel.swift:134-147 | Folds shifted/kept/unfolded around an edit | json-folding#3.1 |
| JSONFoldModel.swift:149-158; JSONFolding.swift:106-117 | Blocks recomputed after edits; stale folds dropped; chevrons refreshed | json-folding#3.2 |
| JSONFoldModel.swift:99-108; SourceEditor.swift:441-448 | Find unfolds folds hiding a match before selecting it | json-folding#4.1 |

## Flags
- FLAG (evidence weaker than clause) `units/json-folding/tests/audit/json-folding/Requirement1_BlocksAndMargin.swift:157, 161`: json-folding#1.3 chevron size/weight/colour/centring, margin background and arrow cursor are disabled BACKLOG tests.
- FLAG (evidence weaker than clause) `Requirement2_FoldingAndUnfolding.swift:46, 152, 231, 335`: json-folding#2.1 (margin click), #2.4 (double-click must not unfold), #2.5 (header buttons) and #2.7 (not edited, not saved) are disabled BACKLOG tests.
- FLAG (evidence weaker than clause) `Requirement1_BlocksAndMargin.swift:34`: json-folding#1.1 "no margin or buttons for other files" is disabled; only attach/detach is evidenced.

## Open
- JSONFoldingUnit.swift:29-43: the button group's spacing (2), borderless style, secondary colour and 6 pt trailing padding are not in 2.5. Presentation only, or should a clause carry them?
