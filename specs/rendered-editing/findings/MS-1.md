# Findings: MS-1 · 2026-12-07
Auditor: Claude Sonnet 5.5 in Claude Code, fresh session

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| units/markdown-editing/src/Resources/editor.html:1 | Tag adds `rendered-editing#1.9` | rendered-editing#1.9 |
| editor.html:79-91 `.md-front-matter` | 1 px `--border` box, 6 px radius, 8 x 14 padding, 0.85em text, line-height 1.5 | 1.9 |
| editor.html:87 | `:has(> dl:empty)` hides a panel with no fields | 1.9 ("no fields shows no panel") |
| editor.html:88-93 | `dl` as a two-column grid, `max-content` names, 16 px gap | 1.9 |
| editor.html:94 | Names in `--muted` | 1.9 |
| editor.html:95-100 | Values in `ui-monospace`, text colour (inherited), `pre-wrap`, `overflow-wrap: anywhere` | 1.9 |
| units/markdown-editing/src/Resources/editor.js:1 | Tag adds `rendered-editing#1.9` | 1.9 |
| editor.js:436,442-453 `keepFrontMatterAtTop` | After a multi-block paste, if the page has a front matter panel at the root and everything above it is empty text or empty `<p>`/`<br>`, removes those nodes | 1.9 (last Example: paste into an empty document) |
| units/markdown-editing/tests/audit/rendered-editing/B2RenderedEditingFrontMatter.swift | Evidence for 1.9: examples, light/dark colours, box metrics, column layout, wrapping, no-fields, paste, typing never changes the panel, folding, `...` closing | 1.9 |

## Flags
- FLAG (no clause) `units/markdown-editing/src/Resources/editor.js:442-453`: `keepFrontMatterAtTop` runs after every paste that isn't a single paragraph (`editor.js:436`) and removes empty paragraphs/text above the first panel whenever any panel exists, wherever the paste landed and whatever was pasted (HTML or Markdown text). 1.9 asks only that pasting a whole document into an empty document gives the panel first. In a document that already has a panel and an empty paragraph typed above it, pasting elsewhere deletes that paragraph on screen. Suggest: add a clause (or a Must not) saying when the empty paragraphs go, or restrict the function to the case where the paste put the panel there (empty document before the paste).
- FLAG (evidence weaker than clause) `units/markdown-editing/tests/audit/rendered-editing/B2RenderedEditingFrontMatter.swift:243`: `!atStart.hasPrefix("---\nkind: add\n---\n\nWhy") || atStart.contains("Z") || atStart == md` is true for almost any result (it is false only when the output starts with the original text, has no Z and differs from the document), so it cannot fail for the reason it states. The `hasPrefix` on line 242 carries the check. Suggest: replace with an exact expectation for typing at the start (where "Z" lands) or remove it.
- FLAG (evidence weaker than clause) `B2RenderedEditingFrontMatter.swift:236-266` (`typingNeverChangesPanel`): for the cases with the insertion point "inside" the panel, over its value, and Backspace below it, the test passes if the result starts with the original front matter, so it also passes if the panel text is unchanged only because nothing was written (`page.result(after:)` may return the last write). It does not check `contenteditable="false"` effects directly (the first test does, line 9). Suggest: also read the panel's `dt`/`dd` text after each key, as the first case does for `dt`.
- No flag for the editor.js and editor.html tags: both cite `rendered-editing#1.9`, which the changes implement; no tombstoned clause is cited.

## Open
- 1.9's colours cite `--border` and `--muted` values, which exist in `editor.html:9-20`. The dark variant is read through `prefers-color-scheme` at `:18-21`; the Example says "with View ▸ Dark Mode set to On". The test uses `B2EditorPage.make(dark: true)`; I did not check how the page reaches the dark variables (view-options#4.1), so whether "Dark Mode On" and the system dark scheme both give `#3d444d` is not shown by this diff.
- 1.9 says the page's size is 15 (the test expects 12.75 px for 0.85 of 15 points); the spec text says "0.85 of the page's size" without the number. Confirm the editor body size is 15 px.
- The paste branch only calls `keepFrontMatterAtTop` for non-single-paragraph pastes. A paste of only front matter with no body (`"---\na: 1\n---"`) is one block that isn't a `<p>`, so it takes this branch; fine, but 1.9's Examples don't show it.
