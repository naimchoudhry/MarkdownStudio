# Findings: clear-rewrite-backward-2 · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

Files: markdown-format/src/{MarkdownFormatUnit.swift, Resources/markdown.js, harness.html}.

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| markdown.js:11, 297, 39-41 | One global `Markdown` (`toHTML`, `fromDOM`, `isInlineCode`); CRLF/CR to LF; leading tabs to 4 spaces | markdown-conversion#1.1-#1.3 |
| markdown.js:82-214 | Block parsing: fences, ATX, hr, quote, list, table, indented code, raw HTML, paragraph and setext | #2.x-#7.1 |
| markdown.js:44-62, 267-286 | Reference definitions | #9.3 |
| markdown.js:303-331 | Inline: code spans, escapes, autolinks, `<br>`, links, images, references, bare URLs | #7.2, #8.x, #9.x |
| markdown.js:86-91, 271 | `data-line` annotations | #10.1 |
| markdown.js:337-540 | DOM to Markdown blocks | #11.x |
| markdown.js:540-596 | DOM to Markdown inline | #12.x |
| markdown.js:283-295 | Raw block sanitising | web-content-safety#3.1, #3.2 |
| MarkdownFormatUnit.swift:20-69 | Offscreen web view runs the harness; script errors become `scriptFailed` | #14.1 |
| harness.html | `harnessToHTML`, `harnessFromHTML`, `harnessRoundTrip` | #14.1 |

## Flags
- FLAG (no clause) `units/markdown-format/src/Resources/markdown.js:305-309`: the placeholder scheme uses the characters U+0001 and U+0002 in the text being converted. A document containing those characters can change the result (an index pointing at a missing or other stash entry).
- FLAG (no clause) `units/markdown-format/src/MarkdownFormatUnit.swift:36, 43`: the converter's web view has no navigation delegate policy and runs scripts that `harnessFromHTML` puts into the page via `innerHTML` (an `<img onerror>` in the input would run). Used by evidence only today; no clause bounds it.

## Open
- 1.5 says conversion must not hang. In `inline` (markdown.js:306-309) `restore` loops while a placeholder remains in the string; a code span whose text is exactly the first placeholder (U+0001, `0`, U+0002 between backticks) makes stash entry 0 contain its own placeholder, which as read here never ends. I could not run the script (no JavaScript engine in the sandbox), so this is from reading. Worth a test with that input.
