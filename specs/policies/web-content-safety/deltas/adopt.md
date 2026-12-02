---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 2
emergency: false
---

**Why:** adopting the existing web-content rules of release 1.7 under CLEAR, as a policy across the units that show
or produce web content: the navigation delegate and script preferences in `RenderedEditorView.swift`, the
`openLink` handling there, `sanitize` in `markdown.js`, the separate content world for `htmleditor.js`, and the
`localfile:` scheme in `LocalImages.swift`. The sanitising examples were checked against the 1.7 script in a
`WKWebView` during drafting.

**Expected radius:** `rendered-pane` (`allowsContentJavaScript`, `navigationDecision`, `linkToOpen` in
`RenderedPaneEntryPoint`), `markdown-format` (sanitising raw HTML), `html-editing` (`HTMLEditingScript.contentWorldName`),
`local-files` (serving only allowed folders). `clear/tiers.yaml` already sets this spec to Tier 2.

**Open questions:**

1. **Followed links open any scheme (2.4).** ⌘-click is limited to `http`, `https` and `mailto` (2.5), but a link
   that is followed (any click on a read-only page, or on an HTML page with Run Scripts on) is passed to
   `NSWorkspace.open` whatever its scheme: `tel:`, `x-apple.systempreferences:`, or another app's custom scheme. A
   page with scripts running could also trigger this with a scripted click. Should followed links get the same
   scheme limit as ⌘-click (plus local files)?
2. **Markdown link addresses aren't sanitised** (`[x](javascript:alert(1))` gives `href="javascript:…"`). In
   editable panes it can't run (3.4). In a read-only view a plain click follows the link; today only the app's own
   Help and Version History use read-only views, but `makeReadOnlyView` accepts any Markdown.
3. **The Markdown page allows any `file:` navigation (2.2)**, not just its own page. Nothing in a document can
   trigger one today (raw HTML loses scripts, forms, `meta` and `base`), but the rule could be narrowed to the
   page's own URL.
4. **Builder note on 2.2:** the editor page is now assembled from injected script sources
   (`RenderedPageResources.markdownPageHTML`). However it is loaded, its own load must pass 2.2 (for example,
   loaded with a `file:` base URL); if the builder needs another URL form, 2.2 needs a Clarify first.
5. **Tier:** `clear/tiers.yaml` notes this spec as a Tier 1 candidate once a second reviewer exists.
