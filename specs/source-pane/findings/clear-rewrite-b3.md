# Findings: clear-rewrite-backward-3 · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

Reviewed: units/source-pane/src/{SourceEditor,SourcePaneUnit,SourceTextView}.swift (behaviours that belong to other specs are mapped in those specs' files).

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| SourceEditor.swift:153-159 | Reports the whole text after each user change; nothing when the edit replaced text with identical text (:139-151); nothing for changes applied from elsewhere | source-pane#1.1, #2.2 |
| SourceEditor.swift:67-69 | Plain-text only (isRichText off, no graphics), undo enabled | source-pane#1.2, #1.4 |
| SourceTextView.swift:58-63 | Inserted/pasted text arrives as characters only; U+FFFC removed; an insertion that is only attachments is dropped | source-pane#1.2 |
| SourceEditor.swift:70-73 | Smart quotes, dashes, text replacement, spelling correction off | source-pane#1.3 |
| SourceEditor.swift:98-102, 115-117 | Monospaced regular system font at 13 pt x zoom; zoom change restyles all text and typing attributes | source-pane#1.5 |
| SourceEditor.swift:75-77 | 12 pt / 16 pt insets, zero line-fragment padding | source-pane#1.6 |
| SourceTextView.swift:9-35; SourceEditor.swift:103-105, 119-121 | Paper background: deterministic xorshift grain tile, light 0.965 +-0.035, dark 0.14 +-0.03, 2x resolution, dynamic by appearance; plain = system text background | source-pane#1.7 |
| SourceEditor.swift:94-113 | Zoom/background/language changes applied in place (no view rebuild, selection and undo kept) | source-pane#1.8 |
| SourcePaneUnit.swift:23-38 | minimalReplacement: longest prefix, then non-overlapping suffix, UTF-16; nil when equal | source-pane#2.1 |
| SourceEditor.swift:163-188 | Outside change applied as one replacement of the differing range, surrogate-pair safe; selection kept when the change is wholly after it; undoable; not reported back | source-pane#2.1, #2.2 |
| SourceEditor.swift:209-217 | Outside change re-colours, updates folds, re-runs an active search | source-pane#2.3 |
| SourcePaneUnit.swift:41-57 | lineStarts (LF only) and line(atCharacter:) binary search | source-pane#3.1, #3.2 |
| SourceEditor.swift:363-379 | currentLine(): fractional line from the whole laid-out line height, 0 at top/empty | source-pane#3.3 |
| SourceEditor.swift:381-394 | scroll(toLine:): ignores non-finite, clamps to 0...end, no selection change, flagged programmatic | source-pane#3.4 |
| SourceEditor.swift:309-338; SourceTextView.swift:72-82 | Reports vertical user scrolls only while linked; not programmatic, not resize, not horizontal | source-pane#3.5 |
| SourceEditor.swift:82-86, 320-325; SourceTextView.swift:65-69 | Registers as .source with scroll coordinator and find; tells find bar on focus; weak references released on tear-down | source-pane#3.6 |
| SourceEditor.swift:201-207 | Edit while not first responder holds .rendered as leader for 500 ms | source-pane#3.7 |
| SourcePaneUnit.swift:60-86 | SwiftUI wrapper: binding, coordinator = editor, tear-down | source-pane#1.1 |

## Flags
- FLAG (evidence weaker than clause) `units/source-pane/tests/audit/source-pane/Requirement1_PlainTextEditing.swift:444`: source-pane#1.7 "same every launch" is checked only by comparing panes and redraws inside one process; `paneBackground` is a process-wide static, so a randomly seeded grain (SourceTextView.swift:23) would still pass. Suggest: assert the pixels against a fixed expected value or hash.
- FLAG (evidence weaker than clause) `Requirement1_PlainTextEditing.swift:474`: source-pane#1.7 paper/plain choice by file name has only a disabled BACKLOG test; no live evidence for "Markdown and HTML paper, everything else plain".
- FLAG (evidence weaker than clause) `Requirement1_PlainTextEditing.swift:120`: source-pane#1.1 dragged text being reported is a disabled BACKLOG test.

## Open
- 3.7 / linked-scrolling#4.5 say "while the pane doesn't have keyboard focus". The code (SourceEditor.swift:204) holds the rendered pane for 500 ms for any edit made while the text view isn't first responder, which includes Replace / Replace All pressed in the find bar. Intended?
- 1.7: where does the Markdown/HTML to paper mapping live? Not in the files reviewed and not covered by evidence.
