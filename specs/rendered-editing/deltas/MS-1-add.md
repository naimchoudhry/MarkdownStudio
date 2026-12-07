---
kind: add
ticket: MS-1
clauses: { add: ["1.9"] }
tier: 2
emergency: false
---

**Why:** Markdown Studio 2.1. The converter now keeps a document's front matter as one raw block that lists its
fields (markdown-conversion#15.1–15.4, delta MS-1); 1.9 says how the editor shows it: a quiet bordered panel above
the document, names beside values, not editable, changed in the source pane. The owner chose the look from a preview
on 2026-12-07 (light and dark, on CLEARView's specs and deltas and a blog post). The spec's front matter moves to
`clear: 0.2` (PROC-3).

**Expected radius:** `markdown-editing`: the editor page's styles (`editor.html`), which also make the panel's text
unselectable, and its paste (`editor.js`), which drops the empty paragraph a paste into an empty document leaves
above a pasted panel. The panel is a `div.md-raw`, so
the editor's existing raw-block handling (not editable, skipped by Replace and Replace All) covers the rest. Folding (outline-folding) hides blocks only inside a heading's section, and the panel comes before the
first heading, so folding never hides it. Pasting plain text (7.5) reads it with `toHTML`, so a pasted document
brings its front matter block with it; 1.9's last Example covers pasting a whole document into an empty one. No
contract change.

**The backward check** (`findings/MS-1.md`), answered by the drafter:
- *Flag, no clause for the paste tidy-up (`editor.js`):* 1.9 now says it: after a paste that brings a front matter
  block, empty paragraphs above it are removed when nothing else is above it. The script now does this only after
  such a paste, not after every paste of several blocks.
- *Flags, `typingNeverChangesPanel` (`B2RenderedEditingFrontMatter.swift:236–266`, with the check at :243 that
  can't fail):* the auditor makes each case check what is written.
- *Open, how Dark Mode reaches the page:* View ▸ Dark Mode sets the rendered pages' `prefers-color-scheme`
  (view-options#4.1), which picks the dark colours, as for 1.7.
- *Open, 12.75 points:* 1.7 sets the page in a 15-point font; 0.85 of it is 12.75.
- *Open, front matter pasted alone:* 1.9's last Example now shows it.

**Select All** (found from the evidence on 2026-12-07): with a non-editable block first, the page's Select All
collapsed into the block, and a selection over the whole page edited only at its end, so in a document with front
matter, Select All then typing or Delete did nothing useful. Making the panel's text unselectable (`user-select:
none`) lets Select All take the text from the first paragraph to the last, and typing or Delete over it replace that
text and keep the front matter, which 1.9 now says, with an Example. The panel's text can't be copied from the
rendered pane any more; it is copied from the Markdown pane. A document that starts with a raw HTML block (1.8) has
the same Select All problem; this change leaves raw HTML blocks as they are.

**The second backward review** (`findings/MS-1-2.md`), answered by the drafter:
- *Flag, the paste tidy-up acts on the first panel, and a regex on the pasted HTML starts it (`editor.js`):* the
  script now compares the panels before and after the paste and tidies only above the panel the paste added, so a
  panel already in the document, or a raw HTML block that mentions the class, never starts it.
- *Flag, `typingAtStart` accepts the unchanged document:* 1.9 now says where the text goes, and the auditor checks
  that one result.
- *Open, Select All in the tests is `execCommand('selectAll')`:* Edit ▸ Select All sends `selectAll:` to the web
  view, which runs the same editing command; the check in the installed app covers the menu.
- *Open, copying the panel's text:* 1.9's "can't be selected" covers it; the guide and the release notes now say the
  text is copied from the Markdown pane.
- *Open, Dark Mode and 12.75 points:* the same answers as the first review; the evidence measures both in the page.

**The auditor's open questions** (evidence phase, 2026-12-07), answered by the drafter:
1. *How is the insertion point kept out of the panel?* The panel is `contenteditable="false"`
   (markdown-conversion#15.1), so the page can't put the insertion point inside it. The evidence checks the
   outcome (typing, Backspace, selecting across it and Replace never change it), which is what 1.9 asks.
2. *How is the panel laid out?* 1.9 states what is seen: a name column as wide as the widest name, 16 points before
   the values. Measuring that with element rectangles is the intended check, whatever CSS draws it.
3. *What is "no panel"?* Nothing shown: no element, `display: none` or no height all meet it.
4. *Where does text typed at the very start of the page, above the panel, land?* At the start of the first paragraph
   after the panel: the panel's text can't be selected, so the page has no insertion point before it. 1.9 now has
   an Example (and the second review's flag on `typingAtStart` asked for exactly this).
5. *Is a pasted panel written first when the document had no front matter?* Yes, by markdown-conversion#15.3: text
   that shows above it in the pane is written after it.
6. *May tests build empty paragraphs by script?* Yes: Markdown can't describe them, and the editor's own empty
   document is one.
