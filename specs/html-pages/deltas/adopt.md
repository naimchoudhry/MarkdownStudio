---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 2
emergency: false
---

**Why:** adopting the existing HTML page editing of release 1.7 under CLEAR: `MarkdownStudio/Editor/htmleditor.js`,
the HTML parts of `RenderedEditorView.swift`, `EditorController.runsScripts`, the HTML variant of
`FormattingToolbar.swift`, and `DocumentFormat`'s "HTML" name. The source-preserving examples (Requirement 2) and
the formatting examples (Requirement 5) were checked by loading pages in a `WKWebView` with the 1.7 script during
drafting and changing them by script.

**Expected radius:** `html-editing` (new `HTMLEditingContract`) and `rendered-pane` (`RenderedContent.html`,
`EditorControlling.runsScripts`, `RenderedEditorHosting.setContent`). 6.1 is satisfied by `document-window` and
`find-replace` (other groups), which name the source pane from the document's format.

**Open questions:**

1. **Misnested tags can corrupt the source (looks like a data-loss bug).** For
   `"<!DOCTYPE html>\n<b><p>x</b>y</p>\n"` (the browser repairs the overlap by duplicating `<b>`), typing "!" after
   "y" wrote `"<!DOCTYPE html>\n<b><p>x</b><p><b>x</b>y!\n"`: "x" is duplicated and the end tags are lost. No
   clause describes this; it should become an Add (bug fix) with its own clause, for example "an edit never
   duplicates or loses content outside the edited text".
2. **Inline Code on an HTML page wrote no `<code>`.** With no selection, `"<p>a wo|rd b</p>"` + Inline Code wrote
   `"<p>a wocoderd b</p>"`: WebKit inserted the placeholder text without the element. 5.2 states the behaviour the
   guide promises; check in the app.
3. **Whole-document fallback (2.7)** writes the doctype as `<!DOCTYPE html>` whatever its original case and form,
   and drops anything outside the `html` element that the browser didn't keep (comments before `<html>`, an ignored
   `<frameset>`).
4. **Entities in edited text become characters** (2.4): typing in `Hello &copy; world` writes `Hello © world…`. The
   guide says entities like `&copy;` "stay exactly as you wrote" them, which holds only outside the edited text.
5. **Changing an attribute rewrites that tag's quoting** (2.5): `<p class='x'>` becomes `<p class="x" id="y">`.
6. **⌘-click on a link to a local file does nothing** on an editable page: `openLink` only opens `http`, `https` and
   `mailto` (web-content-safety#2.5). With Run Scripts on, a plain click opens local files (local-files#4.1).
7. **Format ▸ Lists ▸ Bullet Style and Checklist stay enabled for HTML pages**, where a bullet style just makes a
   plain bulleted list and Checklist does nothing (5.4).
8. **Run Scripts isn't remembered** per document or window (1.2); every opening starts with scripts off.
