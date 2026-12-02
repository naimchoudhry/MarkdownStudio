---
kind: supersede
ticket: REV-2
clauses: { add: ["2.7", "2.8"], clarify: ["2.5", "3.1", "3.4", "4.1"], supersede: ["2.4"] }
tier: 2
emergency: false
---

**Why:** the spec owner's decisions S1, S2, S3, S5 and S6 from the rebuild review (2026-12-02).

- **2.4 → 2.7 (S1):** a followed link (read-only view, or HTML page with Run Scripts on) is always cancelled. Then
  an `http`, `https` or `mailto` address (any case) opens with the system; a `localfile:` address opens the file it
  names as a document in Markdown Studio, never with the system (which could launch an app or run a `.command`
  file); a link that only adds a `#fragment` to the document's folder is still just cancelled; every other scheme
  (`file:`, `javascript:`, `ftp:`, `tel:`, app schemes …) is ignored. 2.4 opened any scheme with the system.
- **2.8 (S6), 2.5 clarified:** every address the pane hands on, followed or ⌘-clicked, goes through one injectable
  opener (`RenderedLinkOpening`) with two cases the caller can tell apart, `.system(url)` and `.document(fileURL)`.
  The default opens `.system` with `NSWorkspace` and `.document` with `NSDocumentController`. This closes the
  evidence gap from the backward check: a plain click on a link inside a raw HTML block in the editable pane is
  now observable (2.8's example; rendered-editing#6.4).
- **3.1 (S3, accepted):** no Content-Security-Policy; remote images, video and styles load. Decided line and an
  example; no behaviour change.
- **3.4 (S5):** a `javascript:` link must not run in any Markdown view, editable or read-only (Help, Version
  History), from a click or a ⌘-click. Example for a read-only host added. In a read-only view the page's own
  JavaScript is on, and WebKit runs a `javascript:` link without asking the navigation delegate, so the decision
  (2.7) alone doesn't stop it.
- **4.1 (S2, accepted):** with Run Scripts on, a page's scripts can read files in allowed folders through
  `localfile:` and send them on. Decided line and an example; no behaviour change.

**Expected radius:** `rendered-pane`. Contract (`RenderedPaneContract.swift`): `RenderedNavigationDecision.cancelAndOpen`
now carries a `RenderedLinkDestination` (`.system(URL)` / `.document(URL)`) instead of a `URL`; new protocol
`RenderedLinkOpening`; new `opener` property (and defaulted init parameter) on `RenderedEditorConfiguration` and
`RenderedPaneConfiguration`; doc comments on `makeReadOnlyView`, `navigationDecision` and `linkToOpen`. The source
(`RenderedPaneUnit.swift`, `RenderedEditorView.swift`) and the evidence citing 2.4 (for example
`tests/audit/web-content-safety/B1NavigationPolicyTests.swift`) must move to 2.7, and the `.cancelAndOpen(URL)`
comparisons change shape. `markdown-editing` may need to stop `javascript:` links in its read-only page (3.4).
`app/` compiles unchanged (the new init parameters default to nil) and gets the default opener; it may pass one.
Related: local-files#4.3 (REV-2) and rendered-editing#9.2 (REV-2).
