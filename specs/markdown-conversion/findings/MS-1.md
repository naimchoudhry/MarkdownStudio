# Findings: MS-1 · 2026-12-07
Auditor: Claude Sonnet 5.5 in Claude Code, fresh session

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| units/markdown-format/src/Resources/markdown.js:41-44,51,66-67 | `toHTML` splits the raw lines first, finds the front matter's closing line, skips those lines when collecting reference definitions and body (line numbers kept), puts the block before the rest | markdown-conversion#15.1 |
| markdown.js:71-74 `frontMatterEnd` | Front matter only when line 0 is `---` plus trailing spaces/tabs; ends at first later `---` or `...` (same trailing rule); none without a closing line | markdown-conversion#15.1 |
| markdown.js:78-96 `frontMatterHTML` | Writes `div.md-raw.md-front-matter` with `data-line="0"`, `contenteditable="false"`, `data-raw` = exact source lines (attribute-escaped, tabs kept) | markdown-conversion#15.1 |
| markdown.js:80-93 | Lists fields as one `<dl>`: name/value split at first `:` followed by space, tab or end; indented or `-` lines join the entry before; other lines are own entries; blank lines skipped; common indent removed character by character; empty first line left out; text escaped only (`&`, `<`, `>`) | markdown-conversion#15.2 |
| markdown.js:425-429 `fromDOM` | Finds the first `.md-front-matter` among the root's children, writes it first as its source, then the rest | markdown-conversion#15.3 |
| markdown.js:437-447 `blocks(container, skip)` | The first front matter block is skipped in place; any other is written as a raw block where it stands | markdown-conversion#15.3, #11.10 |
| markdown.js (whole) | Front matter then one blank line then rest; byte for byte | markdown-conversion#15.4 |
| markdown.js:7 | Tag line `clear-implements: markdown-conversion#15.1..15.4` | all four cited clauses are implemented by this file |
| units/markdown-format/contract/MarkdownFormatContract.swift | `MarkdownHTMLClass.frontMatter = "md-front-matter"`; doc comments for `toHTML`, `fromDOM`, `rawSource`, `rawHTMLBlock` | markdown-conversion#15.1-15.3 |
| units/markdown-format/tests/audit/fixtures/b1/B1DocGenerator.swift:185-187 | The random document never starts with a rule | markdown-conversion#15.1 (evidence adjusted) |
| tests/audit/fixtures/b1/B1FrontMatterFixtures.swift, oracles/b1/B1FrontMatterOracle.swift, markdown-conversion/B1Conversion8FrontMatterTests.swift | New evidence for 15.1-15.4; every test carries `clear-clause:`, none cites a superseded clause | 15.1-15.4 |

## Flags
- FLAG (evidence weaker than clause) `units/markdown-format/tests/audit/fixtures/b1/B1DocGenerator.swift:187`: the generator now turns every leading block of kind "rule" (`---`, `***`, `___`, `- - -`) into a paragraph. A document that starts with a rule and has no later `---`/`...` line is still read as a rule (15.1's `"---\nno end"` Example), and 2.2, 2.5, 10.1 and 13.2's properties no longer generate it, so a regression there (a lone leading rule read as front matter, or lost) would pass those properties. Only `noFrontMatterExamples`/`detectionProperty` (15.1) cover it. Suggest: only avoid a leading `---` rule when a later closing line exists, or add a case of a leading rule that stays a rule to the 2.2/13.2 evidence.
- FLAG (evidence weaker than clause) `units/markdown-format/tests/audit/markdown-conversion/B1Conversion8FrontMatterTests.swift` (`fieldsProperty`): the random check of 15.2 uses `plain: true`, so tabs, trailing blanks and non-ASCII whitespace never reach the oracle; the "trimmed" and `.trim()` behaviour (see Open) is checked only by hand-written examples. Suggest: leave, or add an Example with tabs around a value and NBSP.

## Open
- 15.2 says a value is "trimmed" and a blank line is "empty or holds only spaces and tabs". `markdown.js:83,85` use JavaScript `trim()`, which also strips non-breaking space, U+2003 and other Unicode white space at the ends of a value or a text-only entry. A line of only NBSP is not blank (it is listed, not dropped), but `a:\u00A0` gives an empty value. Does "trimmed" mean spaces and tabs only (as the oracle's `trimmed` does)?
- 2.2 and 2.5 (a first line `---` is a rule; a `---` under text is a heading's underline) are unchanged and contradict 15.1 for documents with a later `---`; the delta raises this for Gate 1. The Open item is whether 15.1 should cite or supersede them.
- `fromDOM` finds the block by class `md-front-matter` alone (`markdown.js:426`); `block()` writes `data-raw` only when the element also has `md-raw` (`markdown.js:457`). 15.3 names `div.md-front-matter`; an element with `md-front-matter` and no `md-raw` is moved first but written by the general path. Does 15.3 mean to require both classes?
- 15.4's Example on random documents asks for "at least 100 documents"; the property runs 300. Fine, only noting.
