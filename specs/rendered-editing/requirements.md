---
clear: 0.2
spec: rendered-editing
tier: 2
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [markdown-editing, rendered-pane]
evidence: tests/audit/rendered-editing/
run: "cd units && swift test --filter 'MarkdownEditingAudit|RenderedPaneAudit'"
setup: none
---

# Rendered editing

The rendered pane shows a Markdown document formatted, and lets the user edit it like a word processor. Edits are
written back to the document as Markdown (markdown-conversion); changes to the document from elsewhere are shown
again. A formatting toolbar above the pane, and the Format menu, apply formatting. Help and Version History use the
same pane, read-only.

HTML documents use the same pane with a different page; what differs for them is in html-pages. Folding sections
is in outline-folding; find & replace and linked scrolling in the rendered pane are in find-replace and
linked-scrolling; code colouring in the rendered pane is in syntax-colouring; images next to the document are in
local-files.

Examples give the document's Markdown before and after, with `|` marking the insertion point and `[…]` the
selection where it matters. "Writes" means the pane sets the document's text (`onTextChange` of
`RenderedEditorHosting`, or the pane's `text` binding).

Subjects: THE Rendered_Pane (`RenderedEditorHosting` and the SwiftUI pane), THE Markdown_Editor (the editor page,
`MarkdownEditingContract`), THE Formatting_Toolbar, THE Format_Menu, THE Link_Popover.

### Requirement 1: Showing the document

- [1.1] WHEN a Markdown document's rendered pane opens, THE Rendered_Pane SHALL load the Markdown editor page
  (`RenderedPageResources.markdownPageHTML`) and show the document converted by `Markdown.toHTML`, editable, at the
  window's zoom (`WKWebView.pageZoom`).
  - Must not: show the document before the page has loaded, or lose text set before it loaded.
  - Example: a document `"# Hello\n\nSome **bold** text."` shows a Title 1 "Hello" and a paragraph with "bold" in
    bold.

- [1.2] WHEN the document is empty, THE Markdown_Editor SHALL show one empty paragraph to type into, and SHALL write
  nothing until the user types.
  - Must not: write an empty paragraph into the Markdown.
  - Example: `""` → the editor holds `<p><br></p>`; typing "x" writes `"x\n"`.

- [1.3] WHEN the document's text changes from outside the pane (the source pane, Undo there, Revert), THE
  Rendered_Pane SHALL show the new text at once, keeping its vertical scroll position. An edit in the pane not yet
  written (2.1) is discarded.
  - Must not: scroll back to the top, or wait for typing in the source pane to pause.
  - Example: scrolled 800 points down a long document, typing a character in the source pane re-renders the page
    still 800 points down.

- [1.4] WHEN the document's text changes because the pane itself wrote it, THE Rendered_Pane SHALL NOT show it
  again, so the insertion point, selection and undo history stay as they are.
  - Must not: re-render while the user is typing in the pane.
  - Example: typing "x" after "a" writes `"ax\n"`; the page isn't reloaded and the insertion point stays after "x".

- [1.5] WHEN the pane shows new text while it doesn't have keyboard focus, THE Rendered_Pane SHALL tell the window's
  linked scrolling that it reloaded (`ScrollCoordinating.renderedPaneDidReload()`); while it has focus, it SHALL NOT.
  - Must not: call it for text the pane wrote itself (1.4).
  - Example: typing in the source pane re-renders and calls `renderedPaneDidReload()` once; Undo performed while the
    rendered pane has focus re-renders without calling it.

- [1.6] WHEN the editor page shows new text, THE Markdown_Editor SHALL apply folding (outline-folding), code
  colouring (syntax-colouring) and the active search (find-replace) to it again, and SHALL record the text's line
  count in the editor element's `data-lines`.
  - Must not: leave folding, colouring or find highlights from the previous text.
  - Example: `setMarkdown("a\nb\nc")` → `#editor` has `data-lines="3"`.

- [1.7] THE Markdown_Editor SHALL show the document in a centred column at most 880 points wide, in a 15-point
  system font with line height 1.6, with spell checking on, in light colours (background `#ffffff`, text `#1f2328`,
  links `#0969da`) or dark colours (background `#1e1e1e`, text `#e6edf3`, links `#4493f8`) following the app's
  appearance, and with check boxes in the accent colour `#D97757`.
  - Must not: show the page in light colours while the app is in Dark Mode.
  - Example: with View ▸ Dark Mode set to On, the page background is `#1e1e1e`.

- [1.8] THE Markdown_Editor SHALL show raw HTML blocks rendered but not editable (`contenteditable="false"`), and
  SHALL keep their source unchanged when anything else is edited (markdown-conversion#11.10).
  - Must not: place the insertion point inside a raw HTML block or change it by typing.
  - Example: in `"<div>\nhi\n</div>\n\npara\n"`, typing "!" after "para" writes `"<div>\nhi\n</div>\n\npara!\n"`.

- [1.9] THE Markdown_Editor SHALL show a document's front matter (markdown-conversion#15.1) as a panel at the top
  of the page, not editable and kept unchanged when anything else is edited (markdown-conversion#15.3), as raw
  HTML blocks are (1.8): a box with a 1-point border in the rule colour (`#d1d9e0`, dark `#3d444d`), 6-point
  rounded corners and 8 × 14 points of padding, its text at 0.85 of the page's size with line height 1.5, each
  field's name in the muted colour (`#59636e`, dark `#9198a1`) in a column as wide as the widest name, 16 points
  before its value, and each value in the code font (`ui-monospace`) and the text colour, keeping its line breaks
  and spaces and wrapping long lines. A front matter with no fields shows no panel. The panel's text can't be
  selected, so a selection over the page, such as Select All, takes only the text around it. WHEN a paste brings
  a front matter block (7.5) and only empty paragraphs are above it, THE Markdown_Editor SHALL remove them, so the
  panel stays at the top.
  - Must not: place the insertion point inside the panel, or change it by typing or by Replace; show the fields as
    a heading; remove anything after a paste but empty paragraphs above a pasted panel.
  - Example: in `"---\nkind: add\nticket: MS-1\n---\nWhy\n"`, the panel shows "kind" beside "add" and "ticket" beside
    "MS-1", above the paragraph "Why"; typing "!" after "Why" writes `"---\nkind: add\nticket: MS-1\n---\n\nWhy!\n"`.
  - Example: in `"---\nkind: add\n---\n\nadd\n"`, replacing every "add" with "x" in the rendered pane writes
    `"---\nkind: add\n---\n\nx\n"`.
  - Example: with View ▸ Dark Mode set to On, the panel's border is `#3d444d` and a field's name `#9198a1`.
  - Example: `"---\n---\n\ntext\n"` shows no panel; typing "!" after "text" writes `"---\n---\n\ntext!\n"`.
  - Example: in `"---\nkind: add\n---\n\nWhy\n\nMore\n"`, Edit ▸ Select All selects from "Why" to "More"; typing "new"
    then writes `"---\nkind: add\n---\n\nnew\n"`, and Delete instead writes `"---\nkind: add\n---\n"`.
  - Example: with the insertion point at the very start of the page, before the panel, typing "Z" in
    `"---\nkind: add\n---\n\nWhy\n"` writes `"---\nkind: add\n---\n\nZWhy\n"`.
  - Example: in an empty document, pasting the plain text `"---\na: 1\n---\n\nx"` shows the panel ("a" beside "1")
    above the paragraph "x", and writes `"---\na: 1\n---\n\nx\n"`; pasting `"---\na: 1\n---"` instead shows the
    panel alone and writes `"---\na: 1\n---\n"`.
  - Decided: 2026-12-07. Front matter is data about the document, not part of its text, so it sits apart in a
    quiet box above it and is changed in the source pane. The owner chose this look from a preview.

### Requirement 2: Writing edits back

- [2.1] WHEN the user changes the content of the pane (typing, deleting, pasting, formatting, ticking a check box),
  THE Markdown_Editor SHALL write the whole document's Markdown (`Markdown.fromDOM` of the editor element) 120
  milliseconds after the last change.
  - Must not: write while changes keep coming less than 120 ms apart.
  - Example: typing "abc" quickly at the end of `"x"` writes once, `"xabc\n"`, 120 ms after "c".

- [2.2] WHEN the Markdown to write is the text the pane already shows, THE Rendered_Pane SHALL NOT change the
  document.
  - Must not: add an undo step to the document for an unchanged write.
  - Example: making a selection, or typing a character and deleting it again within 120 ms, writes nothing.

- [2.3] WHEN the pane writes Markdown, THE Markdown_Editor SHALL update each block's source line (`data-line`) and
  `data-lines` to match the Markdown it wrote, so linked scrolling stays aligned.
  - Must not: leave blocks with the line numbers of the text before the edit.
  - Example: pressing Return after "a" in `"a\n\nb\n"` and typing "c" writes `"a\n\nc\n\nb\n"`; the paragraph "b"
    then has `data-line="4"`.

- [2.4] WHEN the pane writes Markdown, THE Markdown_Editor SHALL write it in the converter's style
  (markdown-conversion, Requirement 13), so parts of the document the user didn't edit may be rewritten.
  - Must not: write Markdown in any other style than markdown-conversion's.
  - Example: in `"Title\n=====\n\nx\n"`, typing "y" after "x" writes `"# Title\n\nxy\n"`.

- [2.5] WHEN a key is pressed with ⌘ held while an edit in the pane is waiting to be written (2.1), THE
  Markdown_Editor SHALL write it as the key reaches the page, instead of 120 milliseconds after the last change, so
  that the document has the edit before the app acts on the key (saving, closing the window, quitting).
  - Must not: save without the edit, or close the window or quit and lose it; write when no edit is waiting; write
    anything but what 2.1 would have written, or write it again 120 ms later.
  - Example: typing "!" at the end of `"Hello"` and pressing ⌘S at once writes `"Hello!\n"`, and the file is saved
    with the "!".
  - Example: typing "!" at the end of `"Hello"` and pressing ⌘W or ⌘Q at once writes `"Hello!\n"` before the window
    closes or the app quits, so the "!" is saved.
  - Example: typing "abc" quickly at the end of `"x"`, then pressing ⌘C at once, writes `"xabc\n"` once, at ⌘C.
  - Example: pressing ⌘S with nothing typed since the last write writes nothing.
  - Decided: 2026-12-07. In release 2.1 (10), ⌘S, ⌘W or ⌘Q pressed within 120 ms of the last edit in the rendered
    pane wrote the file without that edit, and closing or quitting lost it (delta MS-2). The app acts on a shortcut
    only after the page has seen the key, so the page writes the waiting edit first.

### Requirement 3: Formatting state and the toolbar

- [3.1] WHEN the selection, the focus or the content changes, THE Markdown_Editor SHALL post the formatting at the
  selection (`MarkdownEditorState`) if it differs from what it last posted: `focused` (editable, the editor has
  focus and its window is focused); `bold` (inside a heading: only when inside `strong`/`b`); `italic`;
  `strikethrough` (inside `del`/`s`/`strike` or struck through); `code` (inside inline code, not a code block);
  `block` (the nearest heading or code block, else `"p"`); `quote`; `list` and `marker` (the nearest list's kind
  and `data-marker`, defaulting to `-` or `.`); `task` (the nearest list item is a task item); `link` (the nearest
  link's `href`, or null); and `outline` (outline-folding#2.6).
  - Must not: post the same state twice in a row.
  - Example: insertion point inside "word" of `"a **word** b"` → `{"focused":true,"bold":true,…,"block":"p",…}`.
  - Example: inside the second item of `"* a\n* b"` → `"list":"bullet","marker":"*"`.

- [3.2] THE Formatting_Toolbar SHALL sit above the rendered pane, 36 points high, with the editing controls on the
  left (scrolling sideways when the pane is too narrow) and, after a separator at the right edge, the Outline menu
  (outline-folding#2.1; for HTML pages the Run Scripts button, html-pages#3.1).
  - Must not: hide the right-edge controls when the pane is narrow.
  - Example: a 400-point-wide pane shows the Outline menu at its right edge and lets the editing controls scroll.

- [3.3] WHEN the document window gives the pane a leading accessory (the Show Source Pane button while the source
  pane is hidden), THE Formatting_Toolbar SHALL show it first, followed by a separator.
  - Must not: show a separator when there is no accessory.
  - Example: with the Markdown pane hidden, the toolbar starts with the Show Markdown Pane button.

- [3.4] THE Formatting_Toolbar SHALL show, in order: the Text Style pop-up (Body, Title 1–6, Code Block, showing
  the current style; help "Text style"); a separator; Bold, Italic, Strikethrough and Inline Code buttons; Clear
  Formatting; a separator; the Bulleted List menu button, Numbered List and Checklist; a separator; Block Quote,
  Code Block, Link and Horizontal Rule. Buttons show icons only, with help tags naming them and their shortcuts:
  "Bold (⌘B)", "Italic (⌘I)", "Strikethrough (⇧⌘X)", "Inline Code (⌥⌘C)", "Clear Formatting",
  "Bulleted List (⇧⌘7) — click the arrow for bullet styles", "Numbered List (⇧⌘9)", "Checklist (⇧⌘L)",
  "Block Quote (⌘')", "Code Block", "Link (⌘K)", "Horizontal Rule".
  - Must not: show text labels on the buttons, or leave out a shortcut from a help tag.
  - Example: hovering the Inline Code button shows "Inline Code (⌥⌘C)".

- [3.5] THE Formatting_Toolbar SHALL show each toggle on while the formatting state has it: Bold, Italic,
  Strikethrough, Inline Code, Numbered List (`list` ordered), Checklist (`task`), Block Quote (`quote`), Code Block
  (`block` pre) and Link (`link` not null); the Bulleted List button is tinted with the accent colour inside a
  bulleted list; the Text Style pop-up shows the current block's style.
  - Must not: show a toggle on that the selection doesn't have.
  - Example: the insertion point in `"## Title"` → the pop-up shows "Title 2" and no toggle is on.

- [3.6] WHEN the user clicks the main part of the Bulleted List button, THE Formatting_Toolbar SHALL toggle a
  bulleted list (5.5); its arrow SHALL open a menu with the bullet styles "• Disc", "◦ Circle" and "▪ Square"
  (the current list's style checked) and "Remove List", disabled outside a list.
  - Must not: enable Remove List outside a list.
  - Example: inside `"* a"` the menu shows "◦ Circle" checked; choosing "▪ Square" writes `"+ a\n"`.

- [3.7] WHEN the user clicks Link (or chooses Format ▸ Link…, ⌘K), THE Link_Popover SHALL open below the Link
  button titled "Add Link" (or "Edit Link" inside a link), with an address field (placeholder
  "https://example.com", 280 points wide) holding the current link's address, "Remove Link" (only inside a link),
  "Cancel" (Esc) and "Apply" (Return, disabled while the address is empty or only spaces). Apply applies the address
  with surrounding spaces removed (5.10); Remove Link removes the link; both close the popover.
  - Must not: apply an empty address, or leave the popover open after Apply or Remove Link.
  - Example: selecting "word" in `"a word b"`, pressing ⌘K, typing " https://example.com " and Return writes
    `"a [word](https://example.com) b\n"`.

- [3.8] WHEN a toolbar or menu command runs, THE Rendered_Pane SHALL give the pane keyboard focus and put back the
  selection the user last had in it before running the command, and SHALL post the new formatting state after it.
  - Must not: apply the command where the focus happens to be, such as the source pane.
  - Example: selecting "word" in the rendered pane, clicking in the toolbar, then Bold → `"a **word** b\n"`.

### Requirement 4: Format menu

- [4.1] THE Format_Menu SHALL hold the items of `RenderedPaneMenus.format`: Bold ⌘B, Italic ⌘I, Strikethrough ⇧⌘X,
  Inline Code ⌥⌘C, Link… ⌘K; Text Style ▸ Body ⌥⌘0, Title 1–6 ⌥⌘1–⌥⌘6, Code Block; Lists ▸ Bulleted List ⇧⌘7,
  Bullet Style: • Disc / ◦ Circle / ▪ Square, Numbered List ⇧⌘9, Checklist ⇧⌘L, Remove List; Block Quote ⌘';
  Horizontal Rule; Clear Formatting; with dividers as listed there.
  - Must not: use other titles or shortcuts than `RenderedPaneMenus.format`.
  - Example: Format ▸ Text Style ▸ Title 3 shows the shortcut ⌥⌘3.

- [4.2] THE Format_Menu SHALL enable its items only while the rendered pane of the front document window has
  keyboard focus (`FormattingState.focused`), and SHALL act on that window's pane.
  - Must not: run a formatting shortcut such as ⌘B while typing in the source pane, or act on a window behind.
  - Example: with the insertion point in the Markdown pane, Format ▸ Bold is disabled and ⌘B does nothing.

- [4.3] WHEN ⌘B or ⌘I (with no other modifier) reaches the editor page itself, THE Markdown_Editor SHALL run Bold or
  Italic.
  - Must not: run Bold or Italic for ⌘B or ⌘I with Shift, Option or Control held.
  - Example: selecting "word" in `"a word b"` and pressing ⌘B writes `"a **word** b\n"`.

### Requirement 5: What each command does

- [5.1] WHEN the user chooses Bold, Italic or Strikethrough, THE Markdown_Editor SHALL toggle that formatting on the
  selection (or for text typed next at the insertion point).
  - Must not: change text outside the selection.
  - Example: `"a [word] b"` + Bold → `"a **word** b\n"`; + Italic → `"a *word* b\n"`; + Strikethrough →
    `"a ~~word~~ b\n"`.
  - Example: `"[word]"` + Bold, then typing " more" at the end → `"**word more**\n"`.

- [5.2] WHEN the user chooses Inline Code, THE Markdown_Editor SHALL make the selected text a code span; with no
  selection, insert the placeholder `code` as a code span at the insertion point; and inside inline code, remove
  the code formatting, keeping the text.
  - Must not: insert the placeholder when text is selected.
  - Example: `"a [word] b"` → `"a `word` b\n"`.
  - Example: `"a wo|rd b"` → `"a wo`code`rd b\n"`.
  - Example: `"a `wo|rd` b"` → `"a word b\n"`.

- [5.3] WHEN the user chooses a text style, THE Markdown_Editor SHALL give the block at the insertion point that
  style (Body: a paragraph; Title N: a level N heading; Code Block: a fenced code block); choosing the style the
  block already has SHALL turn it back into Body.
  - Must not: change blocks other than the one holding the insertion point or selection.
  - Example: `"Tit|le"` + Title 2 → `"## Title\n"`; `"## Tit|le"` + Title 2 → `"Title\n"`; `"## Tit|le"` + Title 3 →
    `"### Title\n"`.
  - Example: `"co|de here"` + Code Block → `"```\ncode here\n```\n"`; that block + Code Block → `"code here\n"`.

- [5.4] WHEN the user chooses a bullet style (Disc `-`, Circle `*`, Square `+`), THE Markdown_Editor SHALL make the
  selected paragraphs a bulleted list with that bullet, change the bullet of the bulleted list the selection is
  in, or turn the selected items of a numbered list into bullets; the style is saved as the list's Markdown bullet
  character.
  - Must not: change the bullet of a list the selection isn't in.
  - Example: `"o|ne"` + Circle → `"* one\n"`; `"- |a\n- b"` + Square → `"+ a\n+ b\n"`.
  - Example: `"[one\n\ntwo]"` + Square → `"+ one\n+ two\n"`; `"1. |a"` + Disc → `"- a\n"`.

- [5.5] WHEN the user toggles Bulleted List (⇧⌘7 or the button's main part), THE Markdown_Editor SHALL remove the
  list from the selected items when they are in a bulleted list, and otherwise make them a Disc bulleted list
  (5.4).
  - Must not: remove a numbered list (it becomes bulleted).
  - Example: `"|para"` → `"- para\n"`; `"- |a\n- b"` → `"a\n\n- b\n"`; `"* |a"` → `"a\n"`.

- [5.6] WHEN the user toggles Numbered List (⇧⌘9), THE Markdown_Editor SHALL remove the list from the selected items
  when they are in a numbered list, and otherwise make the selected paragraphs or items a numbered list.
  - Must not: remove a bulleted list (it becomes numbered).
  - Example: `"|para"` → `"1. para\n"`; `"- |a\n- b"` → `"1. a\n\n- b\n"`; `"1. |a\n2. b"` → `"a\n\n1. b\n"`.

- [5.7] WHEN the user chooses Checklist (⇧⌘L), THE Markdown_Editor SHALL remove the check boxes from every item of
  the list when it has task items, and otherwise make the selection a bulleted list (turning selected numbered
  items into bullets) and give every item of that list an unchecked box.
  - Must not: tick the new boxes, or remove the list.
  - Example: `"- |a\n- b"` → `"- [ ] a\n- [ ] b\n"`; `"- [ ] |a\n- [x] b"` → `"- a\n- b\n"`.
  - Example: `"|one"` → `"- [ ] one\n"`; `"1. |a\n2. b"` → `"- [ ] a\n\n1. b\n"`.

- [5.8] WHEN the user chooses Remove List, THE Markdown_Editor SHALL turn the selected list items into paragraphs,
  and SHALL do nothing outside a list.
  - Must not: remove items outside the selection from their list.
  - Example: `"- a\n- |b"` → `"- a\n\nb\n"`; `"|para"` → unchanged.

- [5.9] WHEN the user chooses Block Quote (⌘'), THE Markdown_Editor SHALL quote the paragraph at the insertion
  point, or unquote it when it is quoted; in a list, quote the whole outermost list; and in a list inside a quote,
  remove that quote.
  - Must not: quote a single item of a list.
  - Example: `"pa|ra"` → `"> para\n"`; `"> pa|ra"` → `"para\n"`.
  - Example: `"- a\n- |b"` → `"> - a\n> - b\n"`; `"> - a\n> - |b"` → `"- a\n- b\n"`.

- [5.10] WHEN the user applies a link address, THE Markdown_Editor SHALL link the selected text; with no selection
  inside a link, change that whole link's address; with no selection elsewhere, insert the address as a link whose
  text is the address. Removing the link (an empty address) SHALL keep its text.
  - Must not: change the linked text when only the address changes.
  - Example: `"a [word] b"` + `https://example.com` → `"a [word](https://example.com) b\n"`.
  - Example: `"a [wo|rd](https://x.y) b"` + `https://z.com` → `"a [word](https://z.com) b\n"`; Remove Link →
    `"a word b\n"`.
  - Example: an empty document + `https://example.com` → `"https://example.com\n"` (a link whose text is its
    address is written as the bare URL, markdown-conversion#12.8).

- [5.11] WHEN the user chooses Horizontal Rule, THE Markdown_Editor SHALL insert a rule after the top-level block
  holding the insertion point (not splitting it), and put the insertion point at the start of the block after the
  rule, adding an empty paragraph there when the rule would otherwise be last or be followed by a rule or a raw
  HTML block.
  - Must not: split the block holding the insertion point.
  - Example: `"# Ti|tle\n\nnext"` → `"# Title\n\n---\n\nnext\n"`, insertion point before "next".
  - Example: `"# Ti|tle"` → `"# Title\n\n---\n"`, insertion point in a new empty paragraph after the rule.

- [5.12] WHEN the user chooses Clear Formatting, THE Markdown_Editor SHALL remove character formatting from the
  selection and make the block body text.
  - Must not: remove links or delete text.
  - Example: selecting all of `"**bold** and *it*"` → `"bold and it\n"`; `"# Ti|tle"` → `"Title\n"`.

- [5.13] WHILE the pane is read-only, THE Markdown_Editor SHALL ignore every formatting command.
  - Must not: move the focus or the selection for an ignored command.
  - Example: read-only `"plain"` + Bold → nothing changes and nothing is written.

### Requirement 6: Keys and clicks

- [6.1] WHEN the user presses Tab in a list item, THE Markdown_Editor SHALL indent the item (nesting it under the
  item before), and with Shift-Tab outdent it.
  - Must not: insert a tab character in a list item.
  - Example: `"- a\n- |b"` + Tab → `"- a\n  - b\n"`; then Shift-Tab → `"- a\n- b\n"`.

- [6.2] WHEN the user presses Tab in a code block, THE Markdown_Editor SHALL insert four spaces.
  - Must not: move the focus out of the pane.
  - Example: `"```\na|b\n```"` + Tab → `"```\na    b\n```\n"`.

- [6.3] WHEN the user presses Return in a code block, THE Markdown_Editor SHALL start a new line inside the same
  code block.
  - Must not: end the code block or start a new paragraph.
  - Example: `"```\na|b\n```"` + Return → `"```\na\nb\n```\n"`.

- [6.4] WHEN the user ⌘-clicks a link in the editable pane, THE Markdown_Editor SHALL post its absolute address
  (`openLink`), and the Rendered_Pane SHALL open it in the default app when it is an `http`, `https` or `mailto`
  address (web-content-safety#2.5); a click without ⌘ only places the insertion point.
  - Must not: open a link on a plain click, or navigate the pane.
  - Example: ⌘-clicking `[docs](https://example.com/docs)` opens https://example.com/docs in the default browser.

- [6.5] THE Rendered_Pane SHALL keep smart quotes, smart dashes and text replacement off whenever it shows an
  editable page, for Markdown and HTML pages (html-pages) alike, so what the user types reaches the document
  unchanged.
  - Must not: turn a typed `"` or `'` into a curly quote or `--` into a dash, or replace typed text with a
    text-replacement phrase, on the page or in the text written back.
  - Example: typing `"a"--b's` at the end of `"x"` in a Markdown pane writes `"x\"a\"--b's\n"`.
  - Example: on an HTML page, typing `"hi"` after "say" in `"<p>say</p>"` writes `"<p>say\"hi\"</p>"`.
  - Example: with the system's text replacement "omw" → "On my way!", typing `omw.` into an empty Markdown document
    writes `"omw.\n"`.
  - Example: while the pane has keyboard focus, the menu items Smart Quotes, Smart Dashes and Text Replacement
    (actions `toggleAutomaticQuoteSubstitution:`, `toggleAutomaticDashSubstitution:` and
    `toggleAutomaticTextReplacement:`) validate against the pane's `webView` as off.
  - Decided: 2026-12-02. WebKit's substitutions changed what the user typed in the saved source, on HTML pages
    too (1.7 did the same); the pane turns them off (S6a, delta REV-2).

### Requirement 7: Copy, cut and paste

- [7.1] WHEN the user copies a selection in the pane, THE Markdown_Editor SHALL put on the clipboard, as HTML, the
  selected content wrapped in copies of its enclosing elements, and, as plain text, the Markdown for that HTML
  without a final line break when the selection has any formatting (an element in it, or inside inline formatting,
  a link or a code block), or else the selected text as it is.
  - Must not: put HTML source or a final line break into the plain text.
  - Example: selecting "ol" in the bold "bold" of `"a **bold** b"` → plain text `"**ol**"`, HTML
    `<p data-line="0"><strong>ol</strong></p>`.
  - Example: selecting "text" in `"plain text here"` → plain text `"text"`.

- [7.2] WHEN the user cuts a selection, THE Markdown_Editor SHALL put it on the clipboard as for copy (7.1) and then
  delete it.
  - Must not: delete the selection when nothing was put on the clipboard.
  - Example: cutting "a" from `"- a\n- b"` → plain text `"a"`; the document becomes `"-\n- b\n"`.

- [7.3] WHEN the user pastes inside a code block, THE Markdown_Editor SHALL insert the clipboard's plain text
  exactly, even when the clipboard also has formatted text.
  - Must not: read the pasted text as Markdown or HTML inside code.
  - Example: pasting `**raw**` (with HTML `<b>raw</b>` too) at `"```\na|b\n```"` → `"```\na**raw**b\n```\n"`.

- [7.4] WHEN the user pastes outside a code block and the clipboard has formatted text (HTML), THE Markdown_Editor
  SHALL paste it with its formatting, which is then written as Markdown (2.1).
  - Must not: read the formatted text's plain version as Markdown.
  - Example: pasting a bold "hello" copied from Safari into an empty paragraph writes `"**hello**\n"`.

- [7.5] WHEN the user pastes plain text only, outside a code block, THE Markdown_Editor SHALL read it as Markdown
  and insert the result; when it is a single paragraph, it SHALL be inserted inline into the current paragraph,
  keeping spaces and tabs at its start and end as non-breaking spaces.
  - Must not: split the paragraph for a single-paragraph paste.
  - Example: pasting `"# Head\n\n- item"` at `"x|y"` → `"x\n\n# Head\n\n- item\n\ny\n"`.
  - Example: pasting `"**hi** "` at `"x |y"` → "hi" in bold with a space on each side; writes `"x **hi** y\n"`.

### Requirement 8: Task check boxes

- [8.1] WHEN the user clicks a task item's check box in the editable pane, THE Markdown_Editor SHALL tick or untick
  it and write the change (2.1).
  - Must not: change other items' boxes.
  - Example: `"- [ ] a"`, clicking the box → `"- [x] a\n"`.

### Requirement 9: Read-only view

- [9.1] WHEN Help or Version History shows Markdown (`makeReadOnlyView`), THE Rendered_Pane SHALL show it formatted
  as in 1.7 at the given zoom, not editable, with check boxes disabled, starting at the top of the page each time
  its text changes, and SHALL never write text.
  - Must not: let the user type, format or tick boxes in it.
  - Example: a guide page containing `"- [x] done"` shows a ticked, disabled box; clicking it changes nothing.

- [9.2] WHEN the user clicks a link in a read-only view, THE Rendered_Pane SHALL hand it on as
  web-content-safety#2.7 and #2.8 describe, without leaving the page.
  - Must not: navigate the read-only view away from its page.
  - Example: clicking `https://example.com` in Version History hands `.system(https://example.com)` to the opener,
    which by default opens it in the default browser.
  - Example: clicking `[x](file:///etc/hosts)` in a read-only view does nothing, and nothing is handed on.
  - Decided: 2026-12-02. Followed links go through the opener, with web-content-safety#2.7's scheme limit (S1, S6,
    delta REV-2).

### Requirement 10: The pane in its window

- [10.1] WHEN the rendered pane of a document window opens, THE Rendered_Pane SHALL register with the window's find
  bar as the engine for `.rendered` and with its linked scrolling as the `.rendered` pane.
  - Must not: register a pane of one window with another window's find bar or linked scrolling.
  - Example: after a document opens, Find with the Rendered target searches the rendered pane.

- [10.2] WHEN the pane gains keyboard focus, THE Rendered_Pane SHALL tell the window's find bar
  (`FindCoordinating.paneDidBecomeActive(.rendered)`) and SHALL publish the focus in `FormattingState.focused`, so
  the Format menu updates (4.2).
  - Must not: report focus while the pane is read-only.
  - Example: clicking into the rendered pane enables Format ▸ Bold.

- [10.3] THE Rendered_Pane SHALL work with any controller that conforms to `EditorControlling`, through that
  protocol alone: it SHALL attach its editor to `controller.editor` once the editor is made; publish the
  formatting state in `controller.formattingState` (3.1, 10.2); set `controller.isImageAccessNeeded` when a local
  file is blocked and clear it for Not Now and when access is given (local-files, Requirement 3); and load an HTML
  page with or without its scripts as `controller.runsScripts` says (html-pages#3.2).
  - Must not: depend on the controller being the one `makeEditorController()` makes, or use a controller of its
    own in place of the one it was given.
  - Example: a test controller (an `@Observable` class conforming to `EditorControlling`, whose `perform(_:)` calls
    `editor?.run(_:)`) given to `makeEditorHost` for `"a word b"`: once the page has loaded, `controller.editor` is
    not nil; with "word" selected, `controller.perform(.bold)` writes `"a **word** b\n"`, and
    `controller.formattingState.bold` becomes true.
  - Example: the same kind of controller given to a host for `/Users/me/Docs/note.md` showing
    `![p](images/photo.png)` with nothing allowed: `controller.isImageAccessNeeded` becomes true.
  - Example: a test controller given to `makeRenderedPane` for an HTML document with `runsScripts` true shows the
    page with its scripts running.
  - Decided: 2026-12-02. The pane worked only with its own controller class (it downcast, and silently used a
    controller of its own otherwise); it now needs only the contract (delta REV-2).
