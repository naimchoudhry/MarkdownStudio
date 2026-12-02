---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 3
emergency: false
---
**Why:** adopting existing behaviour. These clauses describe release 1.7's document window: `ContentView.swift`
(panes per format, source header, Hide/Show button, toolbar, window setup), `PaneLayout.swift` (per-tab pane
visibility and the remembered split), `ActiveDocument.swift` (the front document for menus) and the source-pane
item in `ScrollCommands`.

**Expected radius:** document-window. Consumers: app/ (composes the window, registers each window's controllers,
maps `DocumentFormat` to `WindowContentKind`), window-placement (via app/: the front document window to tab onto),
every menu that acts on the front document (find-replace, linked-scrolling, markdown-editing's Format menu,
document-files' Revert to Last Opened).

**Open questions:**

1. **"1 words" (3.2).** The header says "1 words" for a single word (no singular), and likewise "1 lines". Fix
   with a Supersede?
2. **The View menu item for one-pane documents (2.4)** is named for the file's format ("Show or Hide Swift Pane")
   and is enabled, but does nothing. Disable it, or name it "Markdown" as the default?
3. **The hidden-pane state isn't restored** with the window (2.2): a window reopened at launch shows both panes.
4. **Line count (3.3)** counts line feeds only: a file with classic Mac line endings (CR) counts as one line.
5. **Word count (3.2)** counts Markdown syntax that stands alone, such as a list marker "-" or a heading "#", as
   words.
6. **2.6 is wiring between units** (linked-scrolling re-aligns a re-shown source pane; find-replace retargets).
   Its evidence is a UI scenario, BACKLOG for Tier 3.
7. **Contract shape.** `DocumentWindowContract` can't import `DocumentFilesContract` (Package.swift), so the
   window takes its own `WindowContentKind` and format name, mapped by app/. See the drafter's report.
