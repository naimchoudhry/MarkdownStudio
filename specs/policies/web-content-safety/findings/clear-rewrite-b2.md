# Findings: clear-rewrite-backward-2 · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

Scope: `git diff develop...HEAD`, files of units rendered-pane, markdown-format, markdown-editing, html-editing, local-files (Swift, JS, HTML). Rows cover the security-relevant behaviours; the non-security behaviours are mapped in the other findings files of this review.

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| rendered-pane/src/RenderedPaneUnit.swift:34 | JavaScript allowed for Markdown and for HTML with Run Scripts on, off otherwise | web-content-safety#1.1, #1.2 |
| rendered-pane/src/RenderedEditorView.swift:319 | Sets `allowsContentJavaScript` on every navigation action (main frame and frames) | web-content-safety#1.1 |
| rendered-pane/src/RenderedEditorView.swift:95-107 | HTML editing script and all message handlers installed only in world "MarkdownStudio", main frame only | web-content-safety#1.3 |
| html-editing/src/HTMLEditingUnit.swift, Resources/htmleditor.js:16 | Editing script is one closure in its own world; own functions set on that world's `window` | web-content-safety#1.3 |
| htmleditor.js:163-172, 179 | Scripts replaced by inert `<template data-markdown-studio-script>` before the page is shown | html-pages#1.3 (supports #1.1) |
| RenderedEditorView.swift:132, 130 | Markdown editor page loaded from a string under a `file:` base URL | rendered-editing#1.1, web-content-safety#2.2 |
| RenderedPaneUnit.swift:43 | Frames inside an HTML page: every navigation allowed | web-content-safety#2.3 |
| RenderedPaneUnit.swift:44-52 | Followed link: cancel and open; `localfile:` as its file; `#fragment` of own folder does nothing | web-content-safety#2.4, local-files#4.1 |
| RenderedPaneUnit.swift:55 | Non-link new-window request cancelled | web-content-safety#2.6 |
| RenderedPaneUnit.swift:56-60 | HTML: main-frame non-link navigation allowed only while the page is loading from its text | web-content-safety#2.1 |
| RenderedEditorView.swift:214, 330 | `isLoadingPage` set when the page is loaded and cleared by the next main-frame navigation | web-content-safety#2.1 |
| RenderedPaneUnit.swift:61 | Markdown: non-link navigation allowed only to `file:` | web-content-safety#2.2 |
| RenderedEditorView.swift:336-338 | `cancelAndOpen` calls `NSWorkspace.open` and cancels | web-content-safety#2.4 |
| RenderedPaneUnit.swift:64-68 | `linkToOpen`: only http, https, mailto, any case | web-content-safety#2.5 |
| RenderedEditorView.swift:276-278 | `openLink` message opened via `linkToOpen` | web-content-safety#2.5, rendered-editing#6.4 |
| editor.js:90-95, htmleditor.js:277-282 | ⌘-click posts absolute address; HTML page swallows plain clicks | rendered-editing#6.4, html-pages#4.2, web-content-safety#3.4 |
| editor.js:38 (contenteditable) | Markdown links are not followed in the editable page, so `javascript:` hrefs never run | web-content-safety#3.4 |
| markdown.js:283-295 | Raw block sanitiser: removes 9 element kinds with content; removes `on*` and `javascript:` attributes | web-content-safety#3.1, #3.2 |
| markdown.js:194, 93 | `data-raw` keeps source verbatim, `fromDOM` writes it back | web-content-safety#3.3 |
| markdown.js:35, 311 | Inline text and link/image addresses escaped; inline HTML shown literally | markdown-conversion#7.2, #8.4 (supports #1.2) |
| RenderedEditorView.swift:109-112, local-files/src/LocalImages.swift:142-179 | `localfile:` scheme handler is the only file access given to pages | web-content-safety#4.1 |
| LocalImages.swift:26-41, 135-140 | Serve only files inside allowed folders | web-content-safety#4.1, local-files#1.4, #2.1 |
| RenderedEditorView.swift:410-427 | Read-only views answer every `localfile:` request with failure | no clause (see local-files findings) |

## Flags
- FLAG (no clause) `units/markdown-editing/src/Resources/editor.js:90-95` with `units/rendered-pane/src/RenderedPaneUnit.swift:44-52` and `RenderedEditorView.swift:327-338`: in the editable Markdown pane a plain click on a link inside a raw HTML block (`contenteditable="false"`, so WebKit follows it) is not stopped by the click handler (it returns unless ⌘ is held), reaches the navigation delegate as a followed link and is opened with `NSWorkspace.open`, whatever the scheme (`file:`, `data:`, custom). Clauses 2.4 limit this to read-only pages and scripted HTML pages; rendered-editing#6.4 says a click without ⌘ must not open a link; 2.5 says other schemes are ignored. Suggest: add a clause for links in raw blocks, or stop them in the click handler / the decision.
- FLAG (no clause) `units/rendered-pane/src/RenderedPaneUnit.swift:41`: a navigation without a URL is cancelled. Harmless, but no clause names it. Suggest: add an example to 2.1/2.2 or drop the guard.
- FLAG (evidence weaker than clause) 1.1 `units/rendered-pane/tests/audit/web-content-safety/B1NavigationPolicyTests.swift:36-59`: the frame in the test is `srcdoc`, which inherits the parent's setting; it would still pass if the per-navigation `allowsContentJavaScript` were not applied to frames. The clause's example is `<iframe src="https://example.com/widget">`, which is not tested.
- FLAG (evidence weaker than clause) 2.1 `B1NavigationPolicyTests.swift:104-125` and B3: the clause examples (script sets `location`, form submission, meta refresh after load) are checked only on the pure function with `isLoadingPage` given. The host's own handling of that flag (`RenderedEditorView.swift:214, 330`) is not exercised against a real page. A host that never cleared the flag would still pass.
- FLAG (evidence weaker than clause) 3.4 `units/markdown-editing/tests/audit/web-content-safety/B1MarkdownPageSafetyTests.swift:67-69`: the scenario "click places the insertion point, ⌘-click does nothing" is `.disabled` (BACKLOG) and empty. The remaining test dispatches synthetic events at page level, with no navigation delegate; it cannot see a link being opened by the pane.
- FLAG (evidence weaker than clause) 4.1 `units/local-files/tests/audit/web-content-safety/B1LocalFilesSafetyTests.swift`, `rendered-pane/.../B1RenderedLocalFilesTests.swift`: nothing checks the clause's example that `<img src="file:///Users/me/Docs/a.png">` does not load in a real page (neither HTML nor Markdown). Only the file server's answer for `file:` URLs is tested.
- FLAG (evidence weaker than clause) 3.2 `markdown-format/tests/audit/web-content-safety/B1WebContentSafetyConverterTests.swift:74`, `B1MarkdownPageSafetyTests.swift:34-43`: the checks use the same regex as the code (`^\s*javascript:`), so they cannot show that a `javascript:` URL with an embedded tab or line break (see Open) is caught.

## Open
- Clause 3.2 removes a value that starts, after white space, with `javascript:`. `markdown.js:289` tests the parsed attribute value, so `href="java&#9;script:..."` (tab or newline inside the scheme, which browsers ignore when following a link) survives. In a raw block (non-editable, so the link is followable) a plain click could then run script in the editor page, which has the `markdown`, `state`, `find`, `openLink` and `scroll` handlers. Is the clause meant to cover this? 3.4 only speaks of Markdown links.
- Clause 3.1 is a blacklist. Raw blocks still show `img`, `video`, `audio`, `source`, `svg`, `a href="data:..."`, `style` attributes, `button formaction` and so on; remote `src` values load from the network when the document is opened, and `editor.html` has no Content-Security-Policy. Intended?
- Clauses 2.4 and local-files#4.1 open any followed link as it is, including `file:` addresses and localfile links to any file in an allowed folder. `NSWorkspace.open` on an app bundle or a `.command` file launches it. Should 2.4 restrict schemes as 2.5 does?
- With Run Scripts on, a page script can read any file in an allowed folder through `localfile:` and send it to the web (the allowed folder may be `/`). 4.1 allows the read. Is the combination intended?
- 1.1 says "every frame". The code relies on WebKit applying the `decidePolicyFor` preferences to frames; nothing but the srcdoc test checks it.
- `RenderedEditorView.swift:330` clears `isLoadingPage` on any main-frame or new-window navigation, including a cancelled `window.open` from the old page that arrives between `loadPage` and the page's own request; the page would then be cancelled. Not covered by a clause.
- Read-only views (rendered-editing#9.2) do not stop `javascript:` links; 3.4 names only the editable pane. Only app-owned text is shown there today.
