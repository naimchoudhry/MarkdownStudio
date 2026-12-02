# Findings: clear-rewrite-backward-3 · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

Reviewed: units/find-replace/src/*.swift, and the find engine in units/source-pane/src/SourceEditor.swift (:398-483).

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| FindController.swift:88-117 | Show/toggle/toggle-replace/close, focus request, search on show only when it was hidden, clear status, clear highlights, refocus pane | find-replace#1.1-1.5 |
| FindBar.swift:22-29 | Find/Replace segmented control with help tag | find-replace#1.6 |
| FindBar.swift:150-157; FindReplaceUnit.swift:24 | Toolbar Find button with help tag | find-replace#1.7 |
| FindController.swift:11-17, 26-31 | Per-window defaults: wrap on, contains, source target, nothing persisted | find-replace#1.8 |
| FindBar.swift:128-147 | Options menu, regex symbol swap, help tag | find-replace#2.1, #2.2 |
| FindController.swift:45-54; FindBar.swift:107-111 | Status text and red error | find-replace#2.3 |
| FindBar.swift:114-119, 33-41, 57-58, 100-105 | Clear button, Previous/Next, Done/Escape, Return/Shift-Return | find-replace#2.4, #2.5, #2.7, #1.4 |
| FindBar.swift:43-53 | Search In control | find-replace#2.6 |
| FindBar.swift:62-83 | Replace row, Replace/Replace All enablement, status, regex help tag | find-replace#2.8, #2.9, #2.10 |
| FindReplaceUnit.swift:34-45; FindController.swift:227-238 | Edit > Find menu entries and command routing | find-replace#3.1, #3.3 |
| FindController.swift:11-15, 141-153 | Search as you type; options re-search, wrap doesn't; queued so only the newest result shows | find-replace#4.1, #4.2, #4.5 |
| FindController.swift:56-59, 106-117 | No search while empty or hidden | find-replace#4.3 |
| SourceEditor.swift:402-426 | Current match = first at/after caret, or kept index; invalid regex gives "Invalid regular expression" | find-replace#4.4, #4.6 |
| FindController.swift:167-186 | Next/Previous, wrap, beep, show when hidden | find-replace#5.1-5.5 |
| FindController.swift:188-208; SourceEditor.swift:464-483 | Replace / Replace All, status text, one undoable edit, scroll kept | find-replace#6.1-6.5, #11.7 |
| FindController.swift:210-223; SourceEditor.swift:485-487 | Use Selection for Find | find-replace#7.1-7.3 |
| FindController.swift:121-137, 156-159; SourceEditor.swift:84-86 | Target switching, hidden source pane, result only from the target | find-replace#8.1, #8.2, #8.4, #8.5 |
| FindTextMatcher.swift:8-20 | Literal escaping, case option, word-character look-arounds for modes | find-replace#9.1-9.3 |
| FindTextMatcher.swift:93-97 | Non-empty, non-overlapping matches, no multi-line option | find-replace#9.4, #9.5 |
| FindTextMatcher.swift:15-19, 67-91 | ICU syntax, throws invalidPattern, never throws for literal | find-replace#9.6, #9.10-9.12 |
| FindTextMatcher.swift:24-62 | Literal replacement verbatim; regex expansion $n, $&, backslash | find-replace#9.7, #9.8 |
| SourceEditor.swift:428-439 | Pale yellow 35% for all, solid yellow for current | find-replace#10.1, #10.2 |
| SourceEditor.swift:441-462 | Select, scroll, find indicator, unfold before select | find-replace#10.3 |
| SourceEditor.swift:402-408, 450-455 | Highlights removed when search ends | find-replace#10.5 |
| SourceEditor.swift:209-217 | Re-search on content change keeping index, no reveal | find-replace#12.1 |

## Flags
- FLAG (no clause) `units/find-replace/src/FindTextMatcher.swift:77-79`: `replacementText` re-matches inside the given range and, when no match is found there, silently returns the unexpanded replacement. 9.10 says only that it returns the text replacing the match at that range. Suggest: add a clause for the fallback, or throw/return nil.
- FLAG (evidence weaker than clause) `units/find-replace/tests/audit/find-replace/DFindBarViewBacklog.swift`: find-replace#1.6, #1.7, #2.1-#2.10 (everything FindBar.swift draws: help tags, symbols, disabled states, status colours, Return handling) have only disabled BACKLOG tests; #3.2 and #8.1/#8.3 view parts likewise.

## Open
- FindBar.swift:20-126 sets layout and style not in any clause (field width 220/360/520, callout font, monospaced digits, borderless clear button, `.bar` background, paddings). Presentation only?
- 6.1 / adopt delta open question 2: Replace with a replacement that still matches replaces the same place again; code keeps the index as the clause says.
