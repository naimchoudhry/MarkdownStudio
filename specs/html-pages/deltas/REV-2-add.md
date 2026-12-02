---
kind: add
ticket: REV-2
clauses: { add: ["2.10"] }
tier: 2
emergency: false
---

**Why:** a bug fix (possible data loss), decided by the spec owner from the rebuild review (2026-12-02): adopt open
question 1. Editing a page with misnested tags duplicated text and lost end tags in the saved source:
`"<!DOCTYPE html>\n<b><p>x</b>y</p>\n"`, typing "!" after "y", wrote `"<!DOCTYPE html>\n<b><p>x</b><p><b>x</b>y!\n"`.
The browser repairs the overlap (here into `<b></b><p><b>x</b>y</p>`), and the editor wrote that repaired form
back. New rule (2.10): editing one part of such a page changes only that part; every untouched part of the source
is kept byte for byte, as 2.2 already requires for well-formed pages, even where 2.7 would write the whole document
again. The regression test cites 2.10 and the violated 2.2.

**Expected radius:** `html-editing` (the editing script that writes edits back). No contract change.
