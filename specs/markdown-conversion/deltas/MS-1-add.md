---
kind: add
ticket: MS-1
clauses: { add: ["15.1", "15.2", "15.3", "15.4"] }
tier: 2
emergency: false
---

**Why:** Markdown Studio 2.1. YAML front matter (CLEAR's specs and deltas, Jekyll and Hugo pages, notes) was read
as Markdown: the opening `---` became a rule, and the fields with the closing `---` a level 2 heading. An edit
anywhere in the rendered pane then wrote that heading back (rendered-editing#2.1, #2.4), and the front matter was
lost: a round trip of CLEARView's `clear/deltas/PROC-1-adopt.md` gave `"---\n\n## kind: process ticket: PROC-1
approved_by: process owner (pending)\n\n…"`, which no tool reads as front matter. Found on 2026-12-07 from CLEARView,
which shows documents with this converter; the owner asked for the fix to start here.

- **15.1:** front matter (a first line `---` to the next `---` or `...`) becomes one raw block,
  `div.md-raw.md-front-matter`, holding its exact source, so the editor treats it as it treats raw HTML: shown,
  not editable, written back unchanged.
- **15.2:** the block lists the fields as a `<dl>`: each name beside its value, nested and `-` lines under the
  entry before them, all text as written.
- **15.3:** `fromDOM` writes the front matter's source first, wherever the block ended up among the others; any
  other front matter block is written where it stands, as raw blocks are (11.10).
- **15.4:** a document with front matter round-trips with its front matter byte for byte.
- The spec's front matter moves to `clear: 0.2` (PROC-3), and its introduction mentions front matter and says what a
  blank line is.

**The auditor's open questions** (evidence phase, 2026-12-07), answered by the drafter:
1. *What is a blank line (15.2)?* One that is empty or holds only spaces and tabs, as everywhere in this spec: the
   introduction now says so.
2. *Is common indentation counted in characters, a tab equal to a space?* Character by character: an entry's added
   lines lose only the leading spaces and tabs they all start with. 15.2 now says so.
3. *What does `roundTrip` give for front matter with nothing after it?* The front matter alone, as 15.4's third
   Example shows; 15.4 now says the blank line comes only when something follows.
4. *What happens to a second front matter block?* `toHTML` makes at most one per call, but the rendered pane reads
   pasted plain text with `toHTML` (rendered-editing#7.5), so pasting a document that starts with front matter
   brings a block with it. The second block is a raw block like any other, written where it stands as its exact
   source (11.10); 15.3 now says so, with an Example.

**The backward check** (`findings/MS-1.md`), answered by the drafter:
- *Flag, `B1DocGenerator.swift:187`, no leading rule:* the auditor lets a generated document start with a rule again
  whenever no later line is `---` or `...`, so the properties still meet a lone leading rule.
- *Flag, `fieldsProperty` uses only the plain generator:* the auditor runs the 15.2 property over the wild one too
  (tabs, trailing spaces, other white space).
- *Open, "trimmed":* spaces and tabs only, at both ends, as YAML trims; 15.2 now says so, and `markdown.js` trims
  only those (it used JavaScript's `trim()`, which also removes no-break spaces).
- *Open, 2.2 and 2.5:* stays a Gate 1 question (below).
- *Open, which classes make the block:* both. 15.3 now names `div.md-raw.md-front-matter`, the block 15.1 makes,
  and `fromDOM` looks for both classes.

**The second backward review** (`findings/MS-1-2.md`), answered by the drafter:
- *Flag, `whitespaceOnlyLines` and `commonIndentationByCharacter` were removed:* by mistake, in a rewrite of the
  file; the auditor restores both.
- *Open, the wild property expects `&nbsp;` for U+00A0:* it reads the fields back from the page, whose HTML writes a
  no-break space as `&nbsp;`; the clause is about the text, which keeps U+00A0.
- *Open, 2.2 and 2.5:* still the Gate 1 question below.

**Expected radius:** `markdown-format` (`markdown.js`). Contract (`MarkdownFormatContract.swift`):
`MarkdownHTMLClass` gains `frontMatter = "md-front-matter"`; the docs of `MarkdownScriptAPI.toHTML` and `fromDOM`,
`MarkdownHTMLAttribute.rawSource` and `MarkdownHTMLClass.rawHTMLBlock` cover front matter. No Swift code uses the
class list outside the unit. Consumers of the HTML: the editor page (`markdown-editing`, rendered-editing#1.9), and
CLEARView, which vendors `markdown.js` unmodified and takes this version through its own delta.

**Open questions for Gate 1:**
- 2.2 and 2.5 still read as if a first line `---` were a rule and a later `---` a heading's underline. 15.1 takes
  front matter out of Markdown ("none of those requirements reads them") instead of superseding them.
- A document that starts with a rule and has a later `---` line now shows that part as front matter, kept exactly.
  Jekyll reads it the same way. The evidence's random documents did exactly this (10.1's property failed with seed
  216688952034368, a document starting with a `---` rule and with a later `---` rule), so the auditor brought the
  older evidence in line with 15.1.
- 15.2 shows values as written, quotes, comments and brackets included, rather than reading them as YAML.
- CLEARView's file summaries (viewer-window#14.3) also accept fence lines with spaces before them; 15.1 doesn't,
  because YAML's markers start their line. CLEARView can align them when it takes this converter.
- Text typed above the panel is written after the front matter (15.3); the pane shows it above the panel until the
  document is shown again.
- A document pasted as plain text into the rendered pane keeps its front matter as a block where it lands (7.5). In a
  document with no front matter yet it becomes the front matter, written first, which is what pasting a whole
  document into an empty one needs; in one that has front matter it is written as its exact text where it was
  pasted, and reads as a rule and a heading the next time the document is shown, as it would in the Markdown pane.
