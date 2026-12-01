---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 3
emergency: false
---
**Why:** adopting existing behaviour. Markdown Studio is rebuilt under CLEAR 1.2; these clauses describe linked
scrolling as release 1.7 does it (`ScrollSync.swift`, `ScrollLinkButton` and the pane show/hide handling in
`ContentView.swift`, the linked-scrolling items of `ScrollCommands` in `AppCommands.swift`, the scroll parts of
`SourceEditorView.swift`, `RenderedEditorView.swift`, `Editor/editor.js` and `Editor/htmleditor.js`), bugs included.

The stored anchor value stays "markdown" for the source pane (also for HTML pages) so that settings from 1.7 still
read; the contract's `StoredScrollAnchor` holds that mapping.

**Expected radius:** linked-scrolling (contract additions: `LinkedScrollingDefaults`, `StoredScrollAnchor`,
`LinkedScrollingCommand`, `LinkedScrollingMenuItem`, `LinkedScrollingControlling`, `LinkedScrollingEntryPoint`),
source-pane (line positions, scroll reports, the hold on edits made elsewhere), markdown-editing and html-editing (the
pages' scroll scripts behind `RenderedScrollScriptAPI`), rendered-pane (scroll-request coalescing, re-render
reports), view-options (`isPinching`, wired by `app/`), and `app/` (toolbar control, View menu, re-shown source pane).

**Open questions:**

1. The guide says "Your choice is remembered for all documents", but each open window keeps the state it read when
   it opened (2.3): linking in one window leaves the other open windows as they were. Should all windows follow?
2. ⌥⌘L in a text or code file's window (1.5) silently changes the stored setting for the next two-pane window.
   Should the View menu items be disabled or hidden for single-pane documents?
3. The View menu says "Align Rendered to Markdown" while the toolbar menu and the guide say "… Now" (1.4). The
   guide says the "Now" items "are also in the View menu".
4. Markdown pages don't skip zero-size elements when measuring anchors (8.1), unlike HTML pages (8.2). An element
   hidden by a folded section measures its top as the current scroll offset, so after scrolling it can become an
   anchor and distort the mapping near the fold. The guide says "Linked scrolling skips over folded sections". Likely
   a bug: should hidden elements be skipped as on HTML pages?
5. The bottom anchor differs: a Markdown page uses its scroll height less 40% of the view (its bottom padding), an
   HTML page its scroll height less the whole view (8.1, 8.2). Intended for the different page layouts, but worth
   confirming.
6. A re-shown source pane is aligned to the rendered pane even when scrolling isn't linked (5.2). The version history
   promises this ("scrolled to the same place as the rendered pane"), so it is described as intended.
