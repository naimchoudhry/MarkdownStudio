---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 2
emergency: false
---

**Why:** adopting the existing local-file behaviour of release 1.7 under CLEAR: `MarkdownStudio/LocalImages.swift`
(`FolderAccess`, `LocalFileSchemeHandler`, `ImageAccessBar`), the base-URL and link handling in
`RenderedEditorView.swift`, `setBaseURL`/`reloadImages` in `editor.js` and `reloadImages` in `htmleditor.js`.
MIME types and URL forms in the examples were checked with the macOS 27 SDK during drafting.

**Expected radius:** `local-files` (new `LocalFilesContract`) and `rendered-pane` (uses `FolderAccessing` and
`LocalFileServing` through `RenderedPaneLocalFiles`; shows the access bar). `markdown-editing` and `html-editing`
provide `setBaseURL`/`reloadImages`. Stored state: the `ImageFolderBookmarks` user-defaults dictionary must stay
readable as release 1.7 wrote it (`FolderAccessStorage.bookmarksKey`).

**Open questions:**

1. **Not Now doesn't stick (looks like a bug).** 1.7 has an `isImageAccessDeclined` flag meant to keep the bar
   hidden for the window after Not Now, but nothing ever sets it, so the bar comes back the next time a file is
   blocked (3.2 describes this). The guide doesn't say either way. Fix by an Add, or retire the flag?
2. **⌘-clicking a link to a local file does nothing** in editable panes (4.2): relative links resolve to
   `localfile:` URLs, which `openLink` refuses. Only following a link (read-only pages, HTML with scripts running)
   opens local files. Should ⌘-click open local files too?
3. **A `#fragment` link does nothing** (4.1): it neither opens anything nor scrolls to the heading.
4. **A stale bookmark is refreshed under the resolved path** (2.5). When the folder moved, the old key stays in
   defaults alongside the new one.
5. **Which of two matching bookmarks is tried first is unspecified** (dictionary order, 2.4), so a broken bookmark
   may survive while a good one for an enclosing folder answers first.
6. **The URL's host is ignored** when mapping `localfile:` URLs to files (1.6): `localfile://other/x` maps to `/x`.
7. **Some web fonts get `application/octet-stream`** (`woff2` has no preferred MIME type on macOS 27). WebKit
   accepts them today; noted in case a stricter WebKit doesn't.
8. **Guide is out of date:** Tips & Limitations says relative images aren't shown.
