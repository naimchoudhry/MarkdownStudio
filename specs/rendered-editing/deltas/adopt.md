---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 2
emergency: false
---

**Why:** adopting the existing behaviour of the rendered pane for Markdown (release 1.7) under CLEAR:
`MarkdownStudio/Editor/editor.html` and `editor.js` (the page), `RenderedEditorView.swift`, `EditorController.swift`,
`FormattingToolbar.swift`, `FormatCommands` in `AppCommands.swift`, and how `ContentView.swift` composes the pane.
Most command examples were checked by driving the 1.7 page in a `WKWebView` during drafting (selection set by
script, commands called through `editorCommand`, keys and clipboard events dispatched by script).

**Expected radius:** `markdown-editing` (new `MarkdownEditingContract`) and `rendered-pane` (new
`RenderedPaneContract`). Consumers: `app/` (builds the Format menu from `RenderedPaneMenus.format`, resolves the
front window's `EditorControlling`, injects `RenderedPageResources`), `help` (uses `makeReadOnlyView`), and
`document-window` (passes its Show Source Pane button as the toolbar's leading accessory).

**Open questions:**

The first five were seen when driving the page by script; they need checking in the running app before deciding
whether the clause (which states the behaviour the guide promises) or the code is wrong.

1. **Inline Code doesn't toggle off (5.2).** With the insertion point inside inline code, the script selects the
   `<code>` element and inserts its text, but WebKit kept the code formatting: `"a `word` b"` stayed as it was.
   The guide says "Click it again inside code to remove the code formatting".
2. **Code Block back to Body becomes inline code (5.3).** `"```\ncode here\n```"` + Code Block gave
   `"`code here`\n"` rather than `"code here\n"`: WebKit kept the monospace font as a style, which the converter
   reads as a code span (markdown-conversion#12.1).
3. **Return in a code block (6.3)** split the block into two code blocks (`"```\na\n```\n\n```\nb\n```\n"`) when
   the key was dispatched by script. The guide says Return starts a new line in the code block.
4. **Shift-Tab on a nested item from the Markdown (6.1).** After Tab, Shift-Tab outdents again; but for a nested
   list that came from the Markdown (`"- a\n  - b"`), Shift-Tab on "b" left WebKit with `<li>a<li>b</li></li>` and
   the Markdown unchanged.
5. **Inline paste loses the leading space (7.5).** Pasting `" **hi** "` at `"x| y"` gave `"x**hi** y\n"`: the
   trailing space survived as a non-breaking space, the leading one didn't.
6. **A link inserted with no selection runs into the text before it.** At `"See|"`, applying `https://example.com`
   gives `"Seehttps://example.com\n"`, which reads back as plain text, not a link (the bare-URL form needs
   whitespace before it).
7. **A pending edit is discarded (1.3)** when the document changes from outside within 120 ms of typing in the
   rendered pane. Unlikely in practice; described as is.
8. **Text style on a list item** wraps the list in the heading (`<h2><ul>…</ul></h2>`), writing `"## a"` and
   splitting the list. Not written as a clause; is a defined behaviour wanted?
9. **Guide text is out of date:** Tips & Limitations still says images with relative paths aren't shown (they are,
   since 1.3: local-files), and "How syncing works" says "about a tenth of a second" (it's 120 ms; fine as prose).
10. **Seam note:** `EditorState` from 1.7 is split into the wire format (`MarkdownEditorState`,
    `HTMLEditorState`) and the app-facing `FormattingState` with enums. Same information, no stored state.
