---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 2
emergency: false
---

**Why:** adopting the existing behaviour of `MarkdownStudio/Editor/markdown.js` (release 1.7) under CLEAR. The
clauses describe what the converter does today. Examples were checked against the 1.7 script, run in a `WKWebView`
during drafting. The round-trip clauses (Requirement 13) were also checked with a generator of documents in the
converter's own style: of 3,000 generated documents, every difference came from the generator writing a paragraph
line that starts like a list item (`2. …`), which 13.1 excludes.

**Expected radius:** `markdown-format` only (new contract `MarkdownFormatContract`). Consumers of the contract:
`markdown-editing` (the editor page includes the script and relies on `data-line`, `data-marker`, `md-raw`, `task`
and `Markdown.isInlineCode`), and `app/`, which passes `converterScriptSource` to the editor page.

**Open questions:**

1. **Bare URL followed by `&`** (looks like a bug). `toHTML("https://e.com&")` gives
   `<a href="https://e.com&amp">https://e.com&amp</a>;`: the link includes `&amp` and a stray `;` is shown after
   it. URLs with `&` in the middle (`?a=1&b=2`) are fine. Not written as a clause.
2. **Code block language containing a backtick.** A `~~~` fence's language may contain backticks
   (`~~~a`b`). `fromDOM` always writes backtick fences, so it writes "```a`b", which doesn't read back as a fence.
3. **A second round trip can differ from the first** for unusual text, for example a bare URL that runs into `]`,
   `<` or `` ` `` (`https://e.com]<div>`): the first round trip writes `[text](url)` with escaped text, which the
   second reads differently. In a fuzz of random punctuation-heavy text, about 3.5% of inputs weren't stable after
   one round trip. 13.1–13.3 only promise stability for the converter's own style. Should a general rule ("one round
   trip reaches a fixed point") be a goal?
4. **Empty task item gains a trailing space:** `roundTrip("- [ ]\n")` → `"- [ ] \n"`.
5. **Link URLs aren't sanitised.** `[x](javascript:alert(1))` makes `<a href="javascript:alert(1)">`. Only raw HTML
   blocks are sanitised (web-content-safety, Requirement 3). See web-content-safety's adopt delta.
6. **Inline HTML is never rendered** (7.2): `text <b>x</b>` shows the tags as text, unlike CommonMark. The guide's
   Markdown ▸ HTML page should be checked against this; is it intended?
7. **Entities are written back as characters** after an edit in the rendered pane (`&copy;` → `©`, 13.3). Same
   rendering, but the user's source changes.
8. **Paragraph lines that look like list items** are escaped on the way back: a lazy line `2. b` inside a paragraph
   becomes `2\. b`. Correct, but it changes the source on any edit elsewhere in the document.
