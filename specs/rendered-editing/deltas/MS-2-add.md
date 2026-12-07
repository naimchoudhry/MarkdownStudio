---
kind: add
ticket: MS-2
clauses: { add: ["2.5"] }
tier: 2
emergency: false
---

**Why:** a bug fix (lost edits), part of release 2.1, as the owner decided on 2026-12-07. The pane writes an edit 120
ms after the last change (2.1), and nothing wrote a waiting edit sooner. Seen in the installed 2.1 (10) with demo
documents, typing "!" at the end of a paragraph in the rendered pane and pressing a shortcut at once:

- ⌘S saved the file without the "!". The document stayed changed, and the next save wrote it.
- ⌘W closed the window without asking and wrote the file without the "!": the edit was lost.
- ⌘Q quit without asking and wrote the file without the "!": the edit was lost.

Closing and quitting still wrote the file, so the document already counted as changed, but its text didn't have the
edit yet. Opening a document and closing it without typing leaves its file untouched.

No clause was broken: 2.1 wrote the edit 120 ms later, as it says, and document-files#2.1 saved the text the document
had. Nothing said a waiting edit had to reach the document before a save, so this is an Add, and its regression
tests cite 2.5.

2.5 is the one exception to 2.1's wait. While the pane has keyboard focus, WebKit gives every key to the page first,
⌘ keys included, and hands a key back to the app's menus only after the page has had it. So a page that writes its
waiting edit when a ⌘ key reaches it gets the edit to the document before a save, close or quit runs. Every save,
close and quit shortcut has ⌘ (⌘S, ⇧⌘S, ⌘W, ⌥⌘W, ⌘Q), and reaching them with the mouse takes far longer than 120 ms.
Other ⌘ keys (⌘C, ⌘B, ⌘Z) write the waiting edit a little early: what the pane would have written had the user paused
before pressing them.

**Expected radius:** `markdown-editing` (`editor.js`: a key pressed with ⌘ writes the waiting edit). The rendered
pane already sets the document's text whenever the page writes, so `rendered-pane` doesn't change. No contract change.
HTML pages wait the same way (html-pages#2.1); html-pages#2.11 (delta MS-2) fixes them. Outside the spec's units,
for this fix and html-pages#2.11 together, as the project's `CLAUDE.md` asks for every user-visible change: `help`'s
`VersionHistory.swift` (a line in 2.1's section) and `GuideContent.swift` (a sentence in "How syncing works"), and
`README.md` (What's new, and How it works). No help clause changes: help#4.4 already names 2.1 (10), and the guide's
prose is content (help's introduction). No version change: MS-2 is part of 2.1.

**For the evidence:** a key pressed with ⌘ is a `keydown` event with `metaKey` true reaching the page, as for 4.3's
⌘B. "As the key reaches the page" means the write comes at once, well before 120 ms.

**The auditor's open questions** (evidence phase, 2026-12-07), answered by the drafter, for html-pages#2.11 too:
1. *Does a key with ⌘ and also Shift, Option or Control count?* Yes: 2.5 says "a key is pressed with ⌘ held", and
   the other modifiers don't change that. ⇧⌘S and ⌥⌘W are such keys.
2. *Does a key with Shift, Option or Control but no ⌘ write early?* No: 2.1's wait stays.
3. *May the property tests leave out ⌘B, ⌘I and ⌘Z?* Yes: those keys change the page themselves (4.3, undo), so what
   they write depends on more than the waiting edit.

**The builder's report on the evidence** (2026-12-07): the first draft's `unchangedEditNotWritten` expected no write
after "!" and Backspace. Those are two changes, so 2.1 writes `"Hello\n"` 120 ms after them and 2.5 moves that write
to the key. Leaving the document alone when the text is unchanged is the Rendered_Pane's (2.2), evidenced in
`rendered-pane`. The test failed with and without the fix; the auditor replaced it with
`typedAndDeletedWritesAtCommandS`, which fails without the fix and passes with it.

**The backward check** (`findings/MS-2.md`), answered by the drafter:
- *Flag, evidence weaker than clause (the file saved, the window closed, the app quit):* those outcomes happen only in
  the running app, so the two tests stay BACKLOG, in view at the gate, until a UI scenario test exists. Checked by
  hand on 2026-12-07 in the installed 2.1 (10) with this fix, using demo documents: typing "!" at the end of a
  paragraph in the rendered pane and pressing ⌘S at once saved the file with the "!" and left the document unchanged;
  ⌘W closed the tab without asking, with the "!" in the file; ⌘Q quit without asking, with the "!" in the file. The
  same steps before the fix are in Why.
- *Flag, outside the radius (help and the README):* declared above, as MS-1's review asked.
- *Open, ⌘ pressed on its own:* a `keydown` for the ⌘ key itself has `metaKey` true, so it is a key pressed with ⌘
  held and writes the waiting edit: what 2.1 would have written, a little sooner.
- *Open, ⌘B and the other formatting commands write first:* intended, as Why says: the waiting edit is written, then
  the command changes the page and 2.1 writes that.
- *Open, the order (the page before the app's menus) is in Why, not in a clause:* it's how WebKit hands keys to the
  app, not something the editor does, and 2.5's "so that" names it as the purpose. The checks by hand above show it
  holds in the installed app.

**The help review** (`specs/help/findings/MS-2.md`), answered by the drafter here, as help has no MS-2 delta:
- *Flag, outside the radius, no help delta:* no help clause changes, so help has no delta; this delta names its two
  files.
- *Open, "keeps what you typed" rests on BACKLOG tests:* the same answer as the backward check's first flag: checked
  by hand in the installed app, for Markdown documents and HTML pages.
- *Open, the guide names Save, Close and Quit, but every ⌘ key writes:* the guide names the shortcuts whose timing
  matters to the user; other ⌘ keys writing a little early makes no difference they can see.
