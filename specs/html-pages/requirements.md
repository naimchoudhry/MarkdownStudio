---
clear: 0.2
spec: html-pages
tier: 2
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [html-editing, rendered-pane]
evidence: tests/audit/html-pages/
run: "cd units && swift test --filter 'HTMLEditingAudit|RenderedPaneAudit'"
setup: none
---

# HTML pages

HTML files (`.html`, `.htm`) open with their source on the left and, in the rendered pane, the page itself, as a
browser shows it, with its own styles. The page can be edited in place: each edit changes only the part of the
source that was edited, so the file's indentation, comments, attribute quoting and entities stay as written. The
page's scripts are off while editing; Run Scripts shows the page as it runs.

What the rendered pane shares with Markdown (writing back after a pause, the toolbar's layout, the Link popover,
read-only rules, focus) is in rendered-editing; local stylesheets and images are in local-files; what scripts and
navigation may do is in web-content-safety.

Examples give the HTML source before an edit, the edit on the page, and the source written back. "Writes" means the
pane sets the document's text.

Subjects: THE Rendered_Pane, THE HTML_Editor (the editing script, `HTMLEditingContract`), THE Formatting_Toolbar,
THE Document_Window.

### Requirement 1: Showing the page

- [1.1] WHEN an HTML document's rendered pane opens, THE Rendered_Pane SHALL load the document's text as the page
  itself, with the document's folder as its base URL (local-files#1.1), drawn on the white background a browser
  gives a page, with the page's own colours and styles, at the window's zoom.
  - Must not: apply the Markdown editor's styles or the app's dark colours to the page.
  - Example: a page with `<body style="background: navy; color: white">` shows white text on navy, in light and
    dark mode alike; a page without colours shows black text on white in dark mode too.

- [1.2] THE Rendered_Pane SHALL open every HTML document with the page's scripts off (Run Scripts off), in each
  window, without remembering the setting.
  - Must not: remember Run Scripts between openings.
  - Example: a page whose script writes "Hello" into a `<div>` shows the `<div>` empty when opened.

- [1.3] WHILE scripts are off, THE HTML_Editor SHALL show each `<script>` element as an empty, inert
  `<template data-markdown-studio-script>` in its place, and the page otherwise exactly as parsed from the source.
  - Must not: run the scripts, or drop them from the source.
  - Example: `"<p>x</p><script>document.write('hi')</script>"` shows only "x", and the page has one
    `template[data-markdown-studio-script]` element.

- [1.4] WHEN the source changes in the HTML pane while scripts are off, THE HTML_Editor SHALL show the new source in
  place, without reloading the page, keeping the scroll position, and replacing the page's head only when it
  changed.
  - Must not: flash or scroll to the top as a reload would.
  - Example: scrolled half-way down a long page, typing a word into a paragraph in the HTML pane shows it at once,
    still half-way down.

- [1.5] WHEN the document's folder changes (for example, an untitled page is saved), THE Rendered_Pane SHALL load
  the page again with the new base URL.
  - Must not: keep resolving files against the old folder.
  - Example: saving `page.html` into `~/Site/` loads it again so `css/site.css` resolves to `~/Site/css/site.css`.

### Requirement 2: Writing edits back

- [2.1] WHEN the user changes the page (typing, deleting, formatting, pasting), THE HTML_Editor SHALL write the
  document's whole new source 120 milliseconds after the last change, and SHALL write nothing when the source
  would be unchanged.
  - Must not: write while edits keep coming less than 120 ms apart.
  - Example: typing "!" at the end of "Second" in the document below writes once, 120 ms later.

- [2.2] WHEN the page is edited, THE HTML_Editor SHALL rewrite only the content of the smallest element around each
  edit whose children still match the source element for element, and SHALL keep every other byte of the source.
  - Must not: change indentation, comments, attribute quoting, entities, the doctype or scripts outside the
    rewritten content.
  - Example: source

    ```
    <!doctype html>
    <html>
      <head>
        <title>T</title>
        <script src='a.js'></script>
      </head>
      <body>
        <!-- note -->
        <p class='x'>Hello &copy; world</p>
        <p>Second</p>
        <script>var x = 1 < 2;</script>
      </body>
    </html>
    ```

    removing the second paragraph on the page writes the same source without the line `    <p>Second</p>`.

- [2.3] WHILE rewriting an element's content, THE HTML_Editor SHALL reuse the source of every child element that
  wasn't changed and of the unchanged text, comments and white space between them; a new block element SHALL go
  on its own line, indented like the block before it; where a removed element leaves two line breaks together,
  only the last is kept.
  - Must not: re-indent or reformat unchanged children.
  - Example: `"<div>\n    <p>one</p>\n</div>"`, adding a paragraph "two" after "one" → `"<div>\n    <p>one</p>\n    <p>two</p>\n</div>"`.
  - Example: `"<p>a</p>\n\n<p>b</p>\n\n<p>c</p>"`, removing "b" → `"<p>a</p>\n\n<p>c</p>"`.
  - Example: `"<p>x</p>"`, adding a rule after it → `"<p>x</p>\n<hr>"`.

- [2.4] WHEN text in an element is edited, THE HTML_Editor SHALL write that text node anew, escaping `&`, `<` and
  `>` and writing non-breaking spaces as `&nbsp;`, so entities inside the edited text become plain characters while
  entities elsewhere stay as written.
  - Must not: write text nodes the user didn't edit anew.
  - Example: in the document of 2.2, typing "!" after "world" writes `<p class='x'>Hello © world!</p>` for that line.
  - Example: `"<p>keep <b>bold</b> &amp; this</p>"`, typing "er" after "bold" → `"<p>keep <b>bolder</b> &amp; this</p>"`.

- [2.5] WHEN new elements are added, or an element's attributes change, THE HTML_Editor SHALL write its start tag as
  `<name attr="value">` (attributes in their current order, values escaping `&`, `"` and non-breaking spaces, an
  empty value as the bare attribute name) and, unless it is a void element, its end tag.
  - Must not: rewrite start tags whose attributes didn't change.
  - Example: in the document of 2.2, giving the first paragraph `id="y"` writes `<p class="x" id="y">Hello &copy; world</p>`.
  - Example: `"<p>x</p>"`, adding an empty `data-x` attribute → `"<p data-x>x</p>"`.

- [2.6] THE HTML_Editor SHALL NOT write elements the browser added that the source left out (`html`, `head`,
  `body`, `tbody`, `colgroup`), and SHALL keep end tags the source left out left out.
  - Must not: add `<html>`, `<head>`, `<body>` or `<tbody>` to the source.
  - Example: `"<p>One<p>Two"`, typing "!" after "Two" → `"<p>One<p>Two!"`.
  - Example: `"<table><tr><td>a</td></tr></table>"`, typing "!" after "a" → `"<table><tr><td>a!</td></tr></table>"`.
  - Example: `"<ul>\n  <li>one\n  <li>two\n</ul>"`, retyping "two" as "TWO" → `"<ul>\n  <li>one\n  <li>TWO\n</ul>"`.

- [2.7] WHEN no element around an edit matches the source closely enough, THE HTML_Editor SHALL write the whole
  document again: the doctype as `<!DOCTYPE name>` and a line break, then the `html` element, still reusing the
  source of every unchanged element and the text between them.
  - Must not: lose the text of the edit.
  - Example: `"<!doctype html>\n<p>a</p>\n<frameset></frameset>"` (the browser ignores the frameset), adding text
    "x" at the end of the page → `"<!DOCTYPE html>\n<p>a</p>\nx"`.

- [2.8] THE HTML_Editor SHALL write every script back exactly as it was in the source, whatever is edited.
  - Must not: change, move or drop a script.
  - Example: in the document of 2.2, any edit keeps `<script src='a.js'></script>` and
    `<script>var x = 1 < 2;</script>` byte for byte.

- [2.9] WHEN the page changes itself without the user (loading images again: local-files#3.3), THE HTML_Editor
  SHALL NOT treat it as an edit.
  - Must not: write the source after images or stylesheets load again.
  - Example: Allow Access… reloading the images writes nothing.

- [2.10] WHEN a page whose source has misnested tags (tags that overlap instead of nesting, such as
  `<b><p>x</b>y</p>`, which the browser repairs by closing, reopening or duplicating an element) is edited, THE
  HTML_Editor SHALL change only the source of the edited part (the text typed or deleted, or what a command
  formatted), and SHALL keep every untouched part of the source byte for byte, as 2.2 does for well-formed pages,
  even where 2.7 would otherwise write the whole document again.
  - Must not: duplicate or lose text, tags or end tags anywhere outside the edited part; write the browser's
    repaired form (`<b></b><p><b>x</b>y</p>`) of untouched parts into the source.
  - Example: `"<!DOCTYPE html>\n<b><p>x</b>y</p>\n"`, typing "!" after "y" → `"<!DOCTYPE html>\n<b><p>x</b>y!</p>\n"`.
  - Example: the same source, typing "!" after "x" → `"<!DOCTYPE html>\n<b><p>x!</b>y</p>\n"`; deleting "y" →
    `"<!DOCTYPE html>\n<b><p>x</b></p>\n"`.
  - Example: `"<p><b>a<i>b</b>c</i></p>"`, typing "!" after "c" → `"<p><b>a<i>b</b>c!</i></p>"`.
  - Example: `"<b><p>x</b>y</p>\n<p>z</p>"`, typing "!" after "z" → `"<b><p>x</b>y</p>\n<p>z!</p>"`.
  - Decided: 2026-12-02. Editing such a page duplicated text and lost end tags in the saved source (1.7 did the
    same: typing after "y" wrote `"<!DOCTYPE html>\n<b><p>x</b><p><b>x</b>y!\n"`). An edit must never damage the
    rest of the page (html-pages adopt open question 1, delta REV-2).

- [2.11] WHEN a key is pressed with ⌘ held while an edit on the page is waiting to be written (2.1), THE HTML_Editor
  SHALL write it as the key reaches the page, instead of 120 milliseconds after the last edit, so that the document
  has the edit before the app acts on the key (saving, closing the window, quitting), as the Markdown editor does
  (rendered-editing#2.5).
  - Must not: save without the edit, or close the window or quit and lose it; write when no edit is waiting; write
    anything but what 2.1 would have written, or write it again 120 ms later.
  - Example: typing "!" at the end of "Second" in `"<p>Second</p>"` and pressing ⌘S at once writes
    `"<p>Second!</p>"`, and the file is saved with the "!".
  - Example: pressing ⌘S with nothing typed since the last write writes nothing.
  - Decided: 2026-12-07. An HTML page waits 120 ms before writing too, and nothing wrote a waiting edit sooner, so a
    shortcut pressed right after typing on the page saved or closed the file without the edit, as in a Markdown
    document (rendered-editing#2.5, delta MS-2).

### Requirement 3: Run Scripts

- [3.1] THE Formatting_Toolbar SHALL show, at its right edge for HTML documents, a "Run Scripts" toggle button (icon
  only) with the help "Run the page's scripts, as a browser would. Editing here is paused while they run." while
  off, and "The page's scripts are running, and it can't be edited here. Click to stop them and edit the page."
  while on.
  - Must not: show the Outline menu for HTML pages.
  - Example: hovering the button in a newly opened HTML window shows the first help text.

- [3.2] WHEN Run Scripts is turned on or off, THE Rendered_Pane SHALL load the page again from the document's
  current text, with its scripts running (on) or off; while they run, the page SHALL be left as its scripts make
  it, not editable, and the toolbar's formatting controls SHALL be disabled.
  - Must not: let the page be edited, or formatting run, while its scripts run.
  - Example: turning Run Scripts on for a page whose script writes "Hello" into a `<div>` shows "Hello"; typing on
    the page does nothing; turning it off shows the `<div>` empty again and editable.

- [3.3] WHILE scripts run, WHEN the source changes in the HTML pane, THE Rendered_Pane SHALL load the page again
  from the new source once the source has not changed for 600 milliseconds.
  - Must not: reload on every keystroke.
  - Example: typing a word in the HTML pane at one character per 100 ms reloads the page once, 600 ms after the last
    character.

- [3.4] WHILE scripts run, THE Rendered_Pane SHALL still provide find and linked scrolling (find-replace,
  linked-scrolling), and SHALL never write the page's state back to the source.
  - Must not: write anything a running script does to the page.
  - Example: a script that adds elements to the page leaves the source unchanged.

### Requirement 4: Editing on the page

- [4.1] WHEN the user pastes on the editable page, THE HTML_Editor SHALL insert the clipboard's plain text only.
  - Must not: bring styling or markup from other apps into the source.
  - Example: pasting bold "hi" copied from Safari into `"<p>x</p>"` after "x" writes `"<p>xhi</p>"`.

- [4.2] WHEN the user clicks a link on the editable page, THE HTML_Editor SHALL only place the insertion point; with
  ⌘ it SHALL post the link's absolute address (`openLink`), which opens as rendered-editing#6.4 describes.
  - Must not: navigate the pane on a plain click.
  - Example: clicking `<a href="https://example.com">site</a>` doesn't navigate; ⌘-clicking opens it in the default
    browser.

- [4.3] THE HTML_Editor SHALL handle Tab and Shift-Tab in list items, Tab in `<pre>` and Return in `<pre>` as the
  Markdown editor does (rendered-editing#6.1–#6.3), and SHALL use `<p>` for new paragraphs.
  - Must not: insert `<div>` for a new paragraph.
  - Example: pressing Return at the end of `"<p>x</p>"` and typing "y" writes `"<p>x</p>\n<p>y</p>"`.

### Requirement 5: Formatting on HTML pages

- [5.1] THE Formatting_Toolbar SHALL offer HTML pages the Markdown toolbar's controls (rendered-editing#3.4) except
  that Bulleted List is a plain toggle (help "Bulleted List (⇧⌘7)") with no bullet-style menu, there is no
  Checklist button, and the Outline menu is replaced by Run Scripts (3.1).
  - Must not: show the bullet-style menu or the Checklist button for HTML pages.
  - Example: an HTML window's toolbar has no Checklist button.

- [5.2] WHEN a formatting command runs on an HTML page, THE HTML_Editor SHALL apply it with the browser's editing
  commands as the Markdown editor does (bold, italic, strikethrough, inline code with the `code` placeholder, text
  styles toggling back to body, links, clear formatting), writing the resulting HTML into the source (Requirement
  2).
  - Must not: write Markdown into an HTML document.
  - Example: `"<p>a word b</p>"`, selecting "word" + Bold → `"<p>a <b>word</b> b</p>"`.
  - Example: `"<p>Title</p>"` + Title 2 → `"<h2>Title</h2>"`.
  - Example: `"<p>a wo|rd b</p>"` + Inline Code → `"<p>a wo<code>code</code>rd b</p>"`.

- [5.3] WHEN Block Quote runs on an HTML page, THE HTML_Editor SHALL unquote the block when it is inside a
  `<blockquote>`, and otherwise quote the block (not the whole list).
  - Must not: wrap a whole list in a quote.
  - Example: `"<p>x</p>"` + Block Quote → `"<blockquote>x</blockquote>"`.

- [5.4] WHEN a list command runs on an HTML page, THE HTML_Editor SHALL make a plain bulleted (`<ul>`) or numbered
  (`<ol>`) list or remove it, ignoring bullet styles (any bullet style makes a plain bulleted list) and doing
  nothing for Checklist; a list WebKit puts inside a paragraph SHALL be moved out of it.
  - Must not: write `data-marker` attributes or check boxes into the source.
  - Example: `"<p>x</p>"` + Numbered List → `"<ol><li>x</li></ol>"`; + Bullet Style: ◦ Circle → `"<ul><li>x</li></ul>"`;
    Format ▸ Lists ▸ Checklist changes nothing.

- [5.5] WHEN Horizontal Rule runs on an HTML page, THE HTML_Editor SHALL insert the rule at the insertion point.
  - Must not: insert the rule after the whole block.
  - Example: `"<p>a|b</p>"` + Horizontal Rule → `"<p>a</p>\n<hr>\n<p>b</p>"`.

- [5.6] WHEN an outline command (View ▸ Outline) reaches an HTML page, THE HTML_Editor SHALL ignore it.
  - Must not: fold or hide parts of the page.
  - Example: ⌃⌘1 changes nothing on the page or in the source.

- [5.7] THE HTML_Editor SHALL post the formatting state with the same keys as the Markdown editor, with `code` true
  inside any `<code>` that isn't in a `<pre>`, `marker` "-" in a bulleted and "." in a numbered list, `task` always
  false and `outline` always 0; `focused` is true while the page is editable, its window is focused and the
  selection is in the page's body.
  - Must not: report check boxes or outline levels for HTML pages.
  - Example: the insertion point in an `<ol>` item → `"list":"ordered","marker":".","task":false,"outline":0`.

### Requirement 6: Naming

- [6.1] THE Document_Window SHALL name the source pane of an HTML document "HTML" wherever it names the source pane
  (its header, the Show/Hide button and its help, View ▸ Show or Hide HTML Pane, the Align menu items and the find
  bar's target), as document-window and find-replace describe.
  - Must not: call it the "Markdown" pane.
  - Example: View ▸ Show or Hide HTML Pane (⌃⌘M) in an HTML window.
