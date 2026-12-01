# Findings: clear-rewrite-backward-1 (develop...HEAD) · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| app/DocumentWindowView.swift:54-59 | Two panes for Markdown/HTML (source left, rendered right, HSplitView), one pane otherwise | document-window#1.1, #1.2 |
| app/DocumentWindowView.swift:58,128,131; app/MarkdownStudioApp.swift:19 | Default size 1,100x720, pane minimum widths | document-window#1.3 |
| units/document-window/src/PaneLayout.swift:57-71; DocumentWindowView.swift:79 | Initial third/two-thirds split once laid out, only once | document-window#1.4 |
| DocumentWindowUnit.swift:54-56 | Remove full-size content view so content sits under title/tool/tab bars | document-window#1.5 |
| PaneLayout.swift:34-39; DocumentWindowView.swift:84-88,173 | Panes, header and name follow the new format; pane recreated when the kind changes | document-window#1.6 |
| PaneLayout.swift:41-47; DocumentWindowView.swift:126 | Hide/show the source pane; no-op for one-pane documents | document-window#2.1 |
| app/DocumentWindowEntry.swift:33 | One layout per window, starts shown | document-window#2.2 |
| SourceHeader.swift:7-26; DocumentWindowView.swift:170 | Hide/Show button in header or at start of rendered toolbar, symbol, colour, title, help | document-window#2.3 |
| SourceHeader.swift:88-95 | View menu "Show or Hide <Name> Pane" (⌃⌘M) on front layout | document-window#2.4 |
| PaneLayout.swift:43-45,51-53 | Remember and restore source pane share | document-window#2.5 |
| DocumentWindowView.swift:89-107 | On show: restore width, align source to rendered at ~150 ms and ~550 ms; on hide: find moves to rendered | document-window#2.6 (also linked-scrolling#5.2, find-replace#8.4) |
| SourceHeader.swift:38-67 | Header 36 pt on bar background; button, name with symbol, fold buttons, count | document-window#3.1 |
| SourceHeader.swift:72-74,83 | Markdown word count | document-window#3.2 |
| SourceHeader.swift:76-80,83 | Line count for other formats | document-window#3.3 |
| SourceHeader.swift:46-57 | Fold All / Unfold All for JSON only | document-window#3.4 |
| app/DocumentWindowView.swift:67-77 | Toolbar order, Link Scrolling only for two-pane | document-window#4.1 |
| DocumentRegistry.swift:39-44 | current(): key window, else main, looked up on use | document-window#5.1 |
| DocumentRegistry.swift:58-64,76-82 | Front document follows key window; forget on close; publish only on change | document-window#5.2 |
| DocumentRegistry.swift:47-51 | Frontmost other visible registered document window | document-window#5.3 (and window-placement#1.3) |
| DocumentRegistry.swift:62-74; DocumentWindowView.swift:108 | Front document's rendered-pane focus; focus gain makes current doc front | document-window#5.4 |
| DocumentRegistry.swift:53-56; DocumentWindowView.swift:112-120 | Register on appear; already-key window becomes front | document-window#5.5 |
| app/AppCommands.swift:61-90 | View menu items and order | document-window#5.6 |
| app/AppCommands.swift:24-35 | Format menu enabled only while rendered pane focused | rendered-editing#4.1, #4.2 |
| app/AppCommands.swift:37-59 | Edit ▸ Find submenu, always enabled, acts on front | find-replace#3.1, #3.2, #3.3 |
| app/AppCommands.swift:82-86 | View ▸ Outline submenu | outline-folding#2.2 |
| app/AppCommands.swift:77-80 | Linked-scrolling View items, work with no rendered pane | linked-scrolling#1.4, #1.5 |
| app/DocumentWindowEntry.swift:29-37 | Per-window controllers (find, scroll, editor, folding), own find state | find-replace#1.8, linked-scrolling#2.3, #4.3 |
| app/DocumentWindowView.swift:47-50,75,87 | Find bar and toolbar Find button for every document; target forced to source with no rendered pane; picker only with both panes | find-replace#1.7, #2.6, #8.3 |
| app/AppServices.swift:106-121 | Observable wrapper of the registry for menus | document-window#5.1 |
| app/MarkdownStudioApp.swift:16-38 | Document group, guide and Version History windows, command sets | document-window#1.3, help#2.1, help#4.1 |

## Flags
- FLAG (no clause) `app/AppServices.swift:115`: if the registry's publisher is not an `ObservableObjectPublisher`, the observer silently gets a fresh publisher, so menus would never update. Suggest: remove the fallback (make it a precondition) or add a clause.
- FLAG (outside radius) `CLAUDE.md`, `AGENTS.md`, `.gitignore`, `.githooks/prepare-commit-msg`, `clear/**`, `MarkdownStudio.xcodeproj/project.pbxproj`, `MarkdownStudio/Assets.xcassets -> app/Assets.xcassets` (renames): changed outside any unit a spec lists. They look like process and project plumbing for the rewrite, not behaviour; listing them so the people confirm.
- FLAG (evidence weaker than clause) `units/document-window/tests/audit/document-window/Panes.swift:114` (1.5), `HideShow.swift:210` (2.6), `Header.swift:172` (4.1), `Registry.swift:301` (5.6): each has only a disabled BACKLOG test, so no enabled evidence.
- FLAG (evidence weaker than clause) `Panes.swift:21,39,54,145`, `HideShow.swift:56,109,126`, `Header.swift:16,163` (1.1, 1.2, 1.3, 1.6, 2.1, 2.3, 2.4, 3.1, 3.4): the enabled tests cover the model and constants; the on-screen parts (pane sides, minimum widths, button placement, colour, JSON-only buttons) are in disabled tests and would survive their being broken.

## Open
- 5.2: when a non-document window (the guide) becomes key, `windowDidBecomeKey` sets the front document to nil (DocumentRegistry.swift:60). The clause says only "WHEN a document window becomes key". Intended? (5.1's `current()` still falls back to the main window.)
- 2.6 / linked-scrolling#5.2: the app waits 50 ms, then 100 ms, then 400 ms (DocumentWindowView.swift:95-101) to give "about 150 ms and about 550 ms". Confirm the 50 ms width-restore delay is meant to be inside that clause.
- 1.4: initial split polls up to 40 times at 50 ms (PaneLayout.swift:61) and then gives up. The clause says "once laid out" with no limit.
- 3.2: words are counted with `Character.isWhitespace` over grapheme clusters; the clause says Unicode White_Space runs. A space followed by a combining mark differs. Intended?
- 4.1: spec asks for Show File Path in the toolbar for every document; the app also adds it for untitled documents (no path to show). Fine?
