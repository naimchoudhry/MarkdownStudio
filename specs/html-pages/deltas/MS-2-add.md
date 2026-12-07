---
kind: add
ticket: MS-2
clauses: { add: ["2.11"] }
tier: 2
emergency: false
---

**Why:** the fix of rendered-editing#2.5 (delta MS-2) for HTML pages, part of release 2.1, as the owner decided on
2026-12-07. An HTML page writes an edit 120 ms after the last change too (2.1), and only find and replace writes
sooner, so ⌘S, ⌘W or ⌘Q pressed right after typing on the page saves or closes the file without the edit, as it did
in Markdown documents (seen there in 2.1 (10): ⌘S saved without the edit, and ⌘W and ⌘Q lost it). 2.11 writes the
waiting edit when a key with ⌘ reaches the page, before the app acts on the key. The spec's front matter moves to
`clear: 0.2` (PROC-3).

**Expected radius:** `html-editing` (`htmleditor.js`: a key pressed with ⌘ writes the waiting edit). The rendered pane
already sets the document's text whenever the page writes, so `rendered-pane` doesn't change. No contract change.
The lines in `help` and the README that describe this fix and rendered-editing#2.5 together are named in
rendered-editing's MS-2 delta.

**For the evidence:** a key pressed with ⌘ is a `keydown` event with `metaKey` true reaching the page. "As the key
reaches the page" means the write comes at once, well before 120 ms. The auditor's open questions from the evidence
phase are answered in rendered-editing's MS-2 delta, for both specs.

**The backward check** (`findings/MS-2.md`), answered by the drafter:
- *Flag, evidence weaker than clause (the file saved, the window closed, the app quit):* as for rendered-editing#2.5,
  the two tests stay BACKLOG until a UI scenario test exists. Checked by hand on 2026-12-07 in the installed 2.1 (10)
  with this fix, using demo pages: typing "!" at the end of a paragraph on the page and pressing ⌘S at once saved the
  file with the "!", changing only that line; ⌘W closed the tab without asking, with the "!" in the file. ⌘Q wasn't
  checked by hand on an HTML page: the app quits the same way as for a Markdown document, where it was.
- *Flag, outside the radius (the README and help, named only in rendered-editing's delta):* the expected radius above
  now points there.
- *Open, the listener acts only while the page is editable:* while its scripts run, the page can't be edited (3.2), so
  no edit can be waiting. The check keeps the listener off a running page, as the file's other key handling does.
- *Open, a misnested page at ⌘S:* the write at the key is the one 2.1 would make, which for such a page is 2.10's.
  2.11 changes only when it comes, and 2.10's evidence covers what is written.
- *Open, a ⌘ key during find and replace:* 2.11 applies to every ⌘ key that reaches the page, find's included. A
  replacement is written straight away (find-replace#11.5), so nothing is waiting after one.
- *Open, the `ms2` helper names in both test targets:* separate targets, so nothing to do.
