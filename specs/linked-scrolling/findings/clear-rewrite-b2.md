# Findings: clear-rewrite-backward-2 · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| RenderedEditorView.swift:220-230 | Re-render: tell linked scrolling only when the pane is unfocused | linked-scrolling#6.1, #6.2 |
| RenderedEditorView.swift:299, 311 | Report a re-render when a page finishes loading | #6.3 |
| editor.js:21-33, htmleditor.js:175-190 | Keep the scroll position on re-render | #6.4 |
| editor.js:107-130, htmleditor.js:239-278 | Anchors and interpolation for `currentLine` and `scrollToLine` | #8.1, #8.2, #8.3 |
| editor.js:149-155, htmleditor.js:285-291 | `scroll` message once per animation frame, not within 150 ms of own scroll | #8.4 |
| editor.js:48-62 | Source lines renewed after an edit | #8.5 |
| RenderedEditorView.swift:379-397 | One scroll applied at a time; only the latest further request kept | #9.1 |
| RenderedEditorView.swift:253-256 | `scroll` message passed to the coordinator | #8.4 |

## Flags
- FLAG (no clause) `units/html-editing/src/Resources/htmleditor.js:196-198, 253-254, 273, 292-293`: `anchorCache` caches the anchor list and is cleared on input, resize and load. 8.2/8.3 describe the anchors, not a cache; stale results after layout changes that none of those events cover are possible. Suggest: add a clause, or remove the cache.

## Open
- None.
