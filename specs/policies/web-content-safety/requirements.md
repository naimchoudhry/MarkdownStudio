---
clear: 1.2
spec: web-content-safety
tier: 2
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [rendered-pane, markdown-format, markdown-editing, html-editing, local-files]
evidence: tests/audit/web-content-safety/
run: "cd units && swift test --filter 'RenderedPaneAudit|MarkdownFormatAudit|MarkdownEditingAudit|HTMLEditingAudit|LocalFilesAudit'"
setup: none
---

# Web content safety (policy)

What web content shown in the app may do. The rendered pane is a `WKWebView`: for Markdown it shows the app's own
editor page, with raw HTML from the document inside it; for HTML documents it shows the document itself, which may
contain scripts, frames, forms and links written by anyone. This policy keeps that content from running scripts the
user didn't ask for, from taking the pane somewhere else, from reaching the app's editing script, and from reading
files the user didn't allow.

Navigation decisions are given by `RenderedPaneEntryPoint.navigationDecision(for:in:baseURL:isLoadingPage:localFiles:)`;
examples write a navigation as (URL, frame, link activation or not) with the base URL
`localfile://file/Users/me/Docs/`. Every address the pane opens is handed to the opener in its configuration
(`RenderedLinkOpening`); examples with a "recording opener" list the `RenderedLinkDestination`s it was handed.

Subjects: THE Rendered_Pane, THE Markdown_Converter, THE HTML_Editor, THE File_Server.

### Requirement 1: Scripts

- [1.1] THE Rendered_Pane SHALL turn off JavaScript for every frame of an HTML page unless Run Scripts is on
  (html-pages, Requirement 3).
  - Must not: run any of the page's scripts, inline or in files, in the main frame or in frames, while Run Scripts
    is off.
  - Example: `allowsContentJavaScript(in: .html(runsScripts: false))` → false; `(.html(runsScripts: true))` → true.
  - Example: with Run Scripts off, `<iframe src="https://example.com/widget">` loads with its scripts off.

- [1.2] THE Rendered_Pane SHALL allow JavaScript in the Markdown editor page, which is the app's own page; content
  from the document reaches it only as converted, escaped or sanitised HTML (Requirement 3,
  markdown-conversion#7.2).
  - Must not: show document content in the editor page any other way.
  - Example: `allowsContentJavaScript(in: .markdown)` → true.

- [1.3] THE Rendered_Pane SHALL run the HTML editing script in its own content world, named "MarkdownStudio", and
  register its message handlers only in that world, so the page's own scripts can neither call its functions nor
  post its messages.
  - Must not: install the HTML editing script or its handlers in the page's world.
  - Example: with Run Scripts on, a page script finds `window.adoptSource` and `window.editorCommand` undefined, and
    `window.webkit.messageHandlers.markdown` undefined.

### Requirement 2: Navigation and links

- [2.1] WHILE showing an HTML page, THE Rendered_Pane SHALL allow a main-frame navigation only when it loads the page
  from the document's text, and SHALL cancel every other main-frame navigation that isn't a followed link (a
  script setting `location`, a form submission, a meta refresh).
  - Must not: let a page's script replace the page with another one.
  - Example: (`localfile://file/Users/me/Docs/`, main, not a link) while loading the page → `.allow`.
  - Example: (`https://evil.example/`, main, not a link) after the page loaded → `.cancel`.

- [2.2] WHILE showing a Markdown document, THE Rendered_Pane SHALL allow navigations that aren't followed links only
  to `file:` URLs (the app's own editor page), and SHALL cancel all others.
  - Must not: navigate the Markdown pane to a web address.
  - Example: (`file:///Applications/Markdown%20Studio.app/Contents/Resources/editor.html`, main, not a link) →
    `.allow`; (`https://example.com/`, main, not a link) → `.cancel`.

- [2.3] WHILE showing an HTML page, THE Rendered_Pane SHALL let frames inside the page (such as embedded videos)
  load and navigate as they would in a browser.
  - Must not: apply 2.1 to frames inside the page.
  - Example: (`https://www.youtube.com/embed/x`, sub, not a link) → `.allow`; (`https://example.com/`, sub, link)
    → `.allow`.

- [2.4] SUPERSEDED by 2.7 on 2026-12-02 (delta REV-2)

- [2.5] WHEN the user ⌘-clicks a link in an editable pane, THE Rendered_Pane SHALL hand its address to the opener
  to open with the system (`.system`, 2.8) only when its scheme is `http`, `https` or `mailto` (in any case), and
  ignore it otherwise.
  - Must not: open `javascript:`, `file:`, `localfile:` or other schemes from a ⌘-click.
  - Example: `linkToOpen(fromMessage: "HTTPS://Example.com/a")` → that URL; `"mailto:me@example.com"` → that URL.
  - Example: `"javascript:alert(1)"`, `"localfile://file/Users/me/Docs/a.md"`, `"ftp://example.com/f"` and
    `"file:///etc/hosts"` → nil.
  - Example: in an editable Markdown host with a recording opener, ⌘-clicking `[docs](https://example.com/docs)`
    records `[.system(https://example.com/docs)]`; ⌘-clicking `[x](file:///etc/hosts)` records nothing.
  - Decided: 2026-12-02. A ⌘-clicked address goes to the injectable opener like every other hand-off, so the
    evidence can observe it (S6, delta REV-2).

- [2.6] THE Rendered_Pane SHALL never open a new window or tab for web content.
  - Must not: create a window, tab or panel for a page.
  - Example: a page script calling `window.open("https://example.com")` with Run Scripts on opens nothing.

- [2.7] WHEN a link is followed (a click on a read-only page, or on an HTML page whose scripts are running), THE
  Rendered_Pane SHALL cancel the navigation, and then: hand an `http`, `https` or `mailto` address (scheme in any
  case) to the opener to open with the system (`.system`); hand a `localfile:` address to the opener to open as a
  document in Markdown Studio (`.document` with the file it names, local-files#4.3), except a link that only adds a
  `#fragment` to the document's folder (a link within this page), which is only cancelled; and ignore every other
  scheme.
  - Must not: navigate the pane away from its page; hand on a `file:`, `javascript:`, `ftp:`, `tel:`, `data:` or
    app-scheme address; hand a local file to the system to run or to open in another app.
  - Example: (`https://example.com/docs`, main, link) → `.cancelAndOpen(.system(https://example.com/docs))`;
    (`MAILTO:me@example.com`, main, link) → `.cancelAndOpen(.system(MAILTO:me@example.com))`.
  - Example: (`localfile://file/Users/me/Docs/other.html`, main, link) →
    `.cancelAndOpen(.document(file:///Users/me/Docs/other.html))`; (`localfile://file/Users/me/Docs/other.md#part`,
    main, link) → `.cancelAndOpen(.document(file:///Users/me/Docs/other.md))`;
    (`localfile://file/Users/me/Docs/#intro`, main, link) → `.cancel`.
  - Example: (`file:///Applications/Calculator.app`, main, link), (`file:///Users/me/Docs/run.command`, main, link),
    (`javascript:alert(1)`, main, link), (`ftp://example.com/f`, main, link), (`tel:123`, main, link) and
    (`x-apple.systempreferences:`, main, link) → `.cancel`.
  - Example: (`https://example.com/`, new window, link), as from `target="_blank"` →
    `.cancelAndOpen(.system(https://example.com/))`; (`file:///etc/hosts`, new window, link) → `.cancel`.
  - Example: in `.markdown` content (a read-only view), (`HTTPS://Example.com/a`, main, link) →
    `.cancelAndOpen(.system(HTTPS://Example.com/a))`.
  - Decided: 2026-12-02. Followed links get the same scheme limit as ⌘-click, and a link to a local file opens in
    Markdown Studio instead of being handed to the system, which could run an app or a `.command` file (S1, delta
    REV-2).

- [2.8] THE Rendered_Pane SHALL hand every address it opens (followed links, 2.7; ⌘-clicked links, 2.5) to the
  opener in its configuration (`RenderedEditorConfiguration.opener`, `RenderedPaneConfiguration.opener`), once per
  click, as `.system(url)` or `.document(fileURL)`, and SHALL open nothing any other way. With no opener given, it
  SHALL open `.system` addresses with the system (`NSWorkspace`, in the default app) and `.document` files with
  `NSDocumentController`, as File ▸ Open does.
  - Must not: open an address without going through the opener; hand anything on for a navigation decided
    `.allow` or `.cancel`.
  - Example: a host for `/Users/me/Docs/page.html` with Run Scripts on and a recording opener: clicking
    `<a href="https://example.com/">` records `[.system(https://example.com/)]`; clicking `<a href="other.md">`
    records `[.document(file:///Users/me/Docs/other.md)]`; clicking `<a href="file:///etc/hosts">` records nothing.
  - Example: a read-only host (`isEditable: false`) showing `[site](https://example.com)` with a recording opener:
    clicking the link records `[.system(https://example.com)]`.
  - Example: an editable Markdown host showing the raw HTML block `<div><a href="https://example.com">x</a></div>`
    with a recording opener: a plain click on the link records nothing (rendered-editing#6.4).
  - Example: with no opener, on `page.html` with scripts running, clicking `<a href="other.md">` opens
    `/Users/me/Docs/other.md` in a Markdown Studio window.
  - Decided: 2026-12-02. One injectable opener, with two cases the caller can tell apart, carries every hand-off so
    the evidence can observe it; the default opens web and mail addresses as before and files in Markdown Studio
    (S6, delta REV-2).

### Requirement 3: Raw HTML in Markdown

- [3.1] WHEN a raw HTML block in a Markdown document is shown, THE Markdown_Converter SHALL remove from it every
  `script`, `iframe`, `object`, `embed`, `style`, `link`, `meta`, `base` and `form` element, with its content.
  - Must not: show the removed elements' content.
  - Example: `toHTML("<div><iframe src=x></iframe><form><input></form><style>p{}</style><a href=' JavaScript:x'>a</a><p onClick=x>p</p></div>")`
    shows `<div><a>a</a><p>p</p></div>`.
  - Example: `toHTML("<div><img src='https://example.com/a.png'><video src='https://example.com/v.mp4'></video></div>")`
    keeps the `img` and the `video`, and both load from the web when shown.
  - Decided: 2026-12-02. Accepted: there is no Content-Security-Policy, on the editor page or on HTML pages. Remote
    images, video and styles load (style attributes in raw HTML; stylesheets, images and video in HTML pages,
    local-files#1.3); only the elements listed here are removed (S3, delta REV-2).

- [3.2] WHEN a raw HTML block is shown, THE Markdown_Converter SHALL remove every attribute whose name starts with
  `on` (in any case) and every attribute whose value starts, after any white space, with `javascript:` (in any
  case).
  - Must not: keep an event-handler attribute in any case (`onClick`, `ONLOAD`).
  - Example: `toHTML("<img src=x onerror=alert(1)>")` shows `<img src="x">`.
  - Example: `<a href=' JavaScript:x'>a</a>` shows `<a>a</a>`.

- [3.3] THE Markdown_Converter SHALL keep the raw HTML block's source unchanged in the document; only what is shown is
  sanitised (markdown-conversion#7.1, #11.10).
  - Must not: write the sanitised HTML into the document.
  - Example: editing elsewhere in a document with `<img src=x onerror=alert(1)>` writes that line back unchanged.

- [3.4] WHEN a Markdown link's address is a `javascript:` URL, THE Rendered_Pane SHALL NOT run it when the user
  clicks or ⌘-clicks the link, in any Markdown view: the editable pane or a read-only view (Help, Version History).
  - Must not: run the script in the app's page, or hand the address to the opener.
  - Example: `[x](javascript:alert(1))` in the editable pane: clicking places the insertion point; ⌘-clicking does
    nothing (2.5).
  - Example: a read-only host (`isEditable: false`, as `makeReadOnlyView` makes for Help and Version History) with a
    recording opener, showing `[x](javascript:document.title='ran')`: clicking the link, and ⌘-clicking it, leaves
    the page's `document.title` as it was, the page stays, and the opener records nothing.
  - Decided: 2026-12-02. The rule covers every Markdown view, read-only ones included, from a click or a ⌘-click
    (S5, delta REV-2).

### Requirement 4: Local files

- [4.1] THE Rendered_Pane SHALL let pages read the user's files only through the `localfile:` scheme, and THE
  File_Server SHALL serve only files inside folders the user allowed (local-files, Requirement 2).
  - Must not: give a page `file:` access to the user's folders.
  - Example: `<img src="file:///Users/me/Docs/a.png">` in an HTML page doesn't load; `<img src="a.png">` loads once
    `/Users/me/Docs` is allowed.
  - Example: with Run Scripts on and `/Users/me/Docs` allowed, a script on `/Users/me/Docs/page.html` that calls
    `fetch("notes.txt")` reads `/Users/me/Docs/notes.txt`, and may send it on to the web.
  - Decided: 2026-12-02. Accepted: with Run Scripts on, a page's scripts can read files in allowed folders through
    `localfile:` and send them on. Running a page's scripts is the user's choice (html-pages#3.2), and only allowed
    folders are readable (S2, delta REV-2).
