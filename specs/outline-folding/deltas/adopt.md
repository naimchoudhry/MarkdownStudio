---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 3
emergency: false
---

**Why:** adopting the existing folding and outline behaviour of the rendered Markdown pane (release 1.7) under
CLEAR: the "Collapsible sections" part of `MarkdownStudio/Editor/editor.js` and its CSS in `editor.html`, the
toolbar's Outline menu in `FormattingToolbar.swift`, and the Outline submenu of `ScrollCommands` in
`AppCommands.swift`. The examples were checked by driving the 1.7 page in a `WKWebView` during drafting.

**Expected radius:** `markdown-editing` (the folding classes `MarkdownFoldingClass`, the `outline` command and state
in `MarkdownEditingContract`) and `rendered-pane` (`OutlineChoice`, `OutlineState`, `EditorCommand.outline`,
`.collapseAllSections`, `RenderedPaneMenus.outline`). Consumers: `app/` builds View ▸ Outline from
`RenderedPaneMenus.outline`; find-replace (group D) relies on the page revealing a folded match (4.1).

**Open questions:**

1. **Title 1 Only and Collapse All Sections look the same** (2.3, 2.5) but report different states (1 and -1), so
   the Outline menu has "Title 1 Only" checked after one and nothing checked after the other. Intended?
2. **At Titles 1–N, level-N titles look folded** (grey, arrow pointing right), the same as a section folded by hand.
   The guide's table describes a grey title as "folded", which matches, but users may not expect the deepest shown
   titles to be grey.
3. **Renaming a folded heading opens only that heading** (3.1); its sub-sections keep their own fold state. The guide
   says "its section opens again", which is only partly true when it has folded sub-sections.
4. **View ▸ Outline is always enabled**, including for HTML pages and text files, where it does nothing (2.9).
5. **The reported outline level can go stale:** after choosing Titles 1–2, a Title 3 added by editing starts open and
   shows its text, but the state still says 2 and the menu still shows "Titles 1–2" checked.
