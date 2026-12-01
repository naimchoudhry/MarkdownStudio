# Findings: clear-rewrite-backward-2 · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

Files: rendered-pane/src/{RenderedPaneUnit,RenderedEditorView,EditorController,FormattingToolbar,ImageAccessBar}.swift, markdown-editing/src/{MarkdownEditingUnit.swift, Resources/editor.html, editor.js}.

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| RenderedEditorView.swift:129-133 | Load the editor page, show the converted document at the window zoom (`pageZoom`) | rendered-editing#1.1 |
| editor.js:21-33, 271 | `setMarkdown`: convert, empty document gives `<p><br></p>`, `data-lines`, refold, recolour, refind; keeps scroll | #1.2, #1.3, #1.6 |
| RenderedEditorView.swift:167-187, 252-263 | Show at once; ignore echo of own write; no document change for same text | #1.3, #1.4, #2.2 |
| RenderedEditorView.swift:228, 311 | Tell linked scrolling of a reload only when unfocused | #1.5 |
| editor.html:8-100 | Column 880pt, 15pt font, light/dark colours, accent | #1.7 |
| markdown.js:189-196, editor.html | Raw HTML blocks `contenteditable=false` | #1.8 |
| editor.js:41-67, 81-87 | Write whole Markdown 120 ms after the last change; renumber `data-line` | #2.1, #2.3, #2.4 |
| editor.js:109-147, RenderedEditorView.swift:264-272 | Post state when it differs | #3.1 |
| FormattingToolbar.swift | Toolbar layout, toggles, bullet menu, link popover | #3.2-#3.7 |
| EditorController.swift:70-85 | Focus the pane and run the command; selection restored in page | #3.8, editor.js:153-161 |
| editor.js:132-158 | Command table: bold, italic, strike, code, block, quote, list, link, rule, clear; ignored when read-only | #5.1-#5.13 |
| editor.js:160-185 | ⌘B/⌘I fallback; Return and Tab in code; Tab/Shift-Tab in lists | #4.3, #6.1-#6.3 |
| editor.js:89-95 | ⌘-click posts the link address | #6.4 |
| editor.js:199-269 | Copy, cut, paste | #7.1-#7.5 |
| editor.js:87, markdown.js:267 | Task check box changes write | #8.1 |
| RenderedPaneUnit.swift:20-28, editor.js:27, 36-39 | Read-only view: disabled boxes, scroll to top, never writes | #9.1 |
| RenderedPaneUnit.swift:44-52 | Followed link in read-only view opens with the system | #9.2 |
| RenderedEditorView.swift:126-127, 252-282 | Register with find and scroll; report focus | #10.1, #10.2 |
| FormattingState init (EditorController.swift:8-23) | Page state mapped to `FormattingState`, unknown values to defaults | #3.1 |

(Outline, find and scroll behaviours of the same files are mapped to outline-folding, find-replace and linked-scrolling; not repeated.)

## Flags
- FLAG (no clause) `units/markdown-editing/src/Resources/editor.js:90-95`: a plain click on a link inside a raw HTML block is not stopped here and ends in `NSWorkspace.open` (see web-content-safety findings). rendered-editing#6.4: "Must not: open a link on a plain click".
- FLAG (no clause) `units/rendered-pane/src/RenderedEditorView.swift:121`: the Markdown web view is made transparent through the private key `drawsBackground`. 1.7 gives the page's colours but no clause asks for a transparent view or for private API.
- FLAG (no clause) `units/rendered-pane/src/RenderedPaneUnit.swift:75-79`: a `fallbackController` is made when the configuration carries none. No clause covers a pane without a window's controller.
- FLAG (no clause) `units/rendered-pane/src/RenderedEditorView.swift:296-298, 330`: after an HTML page loads, a source that changed meanwhile is pushed or the page reloaded. html-pages#1.4/#3.3 name changes while scripts are off/on, not changes during a load.
- FLAG (untagged) `units/rendered-pane/src/RenderedPaneUnit.swift:2`: the file cites web-content-safety#1.1-#2.5 but not #2.6, which `navigationDecision` implements at line 55 (the tag is in RenderedEditorView.swift:6 only).

## Open
- 1.5 and linked-scrolling#6.3 say "a Markdown document": `didFinish` (RenderedEditorView.swift:311) calls `renderedPaneDidReload` only when editable. Is the read-only view meant to be left out?
- 7.4: rich HTML is pasted as WebKit's default paste inserts it; the clause does not say whether links or attributes in it are filtered.
