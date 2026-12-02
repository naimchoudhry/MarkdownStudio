---
kind: add
ticket: REV-2
clauses: { add: ["6.5", "10.3"], clarify: ["9.2"] }
tier: 2
emergency: false
---

**Why:** the spec owner's decisions S6a, S1/S6 and the EditorControlling contract fix from the rebuild review
(2026-12-02).

- **6.5 (S6a):** the rendered pane turns off smart quotes, smart dashes and text replacement, for Markdown and HTML
  pages, so typing `"` stays `"` and nothing typed is substituted in the saved source. 1.7 let WebKit's
  substitutions through.
- **9.2 (S1, S6):** links clicked in a read-only view are handed on through the opener with
  web-content-safety#2.7's scheme limit (was: opened with the system as 2.4 described).
- **10.3 (EditorControlling):** the pane works through the `EditorControlling` protocol alone, so any conforming
  controller works. It downcast to its own controller class and silently made a controller of its own otherwise.

**Expected radius:** `rendered-pane`. Contract (`RenderedPaneContract.swift`): `EditorControlling` gains a settable
`formattingState` and `isImageAccessNeeded` and a new `editor: (any RenderedEditorCommanding)?` property;
`perform(_:)` is documented as `editor?.run(command)`. New protocol `RenderedEditorCommanding` (`run(_:)`,
`reloadLocalFiles()`, `window`), which the pane's editor implements. Consumers: `app/` (holds
`any EditorControlling` per window, calls `perform`, `toggleBulletList`, `toggleNumberedList` and sets
`isEditingLink`: compiles unchanged), the pane's `EditorController`, `FormattingToolbar`, `ImageAccessBar` and
`RenderedEditorView` (no more downcasts), and evidence that drives a controller (for example
`tests/audit/html-pages/B3RenderedControllerTests.swift`). 6.5 touches the pane's web view setup only; its
evidence can read the substitution menu items' state through `RenderedEditorHosting.webView`.
