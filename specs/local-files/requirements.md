---
clear: 1.2
spec: local-files
tier: 2
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [local-files, rendered-pane, markdown-editing, html-editing]
evidence: tests/audit/local-files/
run: "cd units && swift test --filter 'LocalFilesAudit|RenderedPaneAudit|MarkdownEditingAudit|HTMLEditingAudit'"
setup: none
---

# Local files

Images next to a Markdown document, and stylesheets, images and other files next to an HTML page, are shown in the
rendered pane through relative paths such as `images/photo.png`. The app is sandboxed: it may read only the
document the user opened, so it asks once for access to the folder holding the other files and remembers the
answer with a security-scoped bookmark. The rendered pane asks for local files with `localfile:` URLs, which the app
serves.

Examples use the folder `/Users/me/Docs` and the document `/Users/me/Docs/note.md`.

Subjects: THE File_Server (`LocalFileServing`), THE Folder_Access (`FolderAccessing`), THE Rendered_Pane, THE
Access_Bar (the bar above the rendered pane).

### Requirement 1: Serving local files

- [1.1] THE File_Server SHALL give a document's base URL as `localfile://file` followed by the standardized path of
  the document's folder, percent-encoded, ending in `/`; and the empty string for an untitled document.
  - Must not: leave out the trailing slash, or use the document's own path instead of its folder.
  - Example: `/Users/me/Docs/note.md` → `"localfile://file/Users/me/Docs/"`.
  - Example: `/Users/me/My Docs/é/a.md` → `"localfile://file/Users/me/My%20Docs/%C3%A9/"`; nil → `""`.

- [1.2] WHILE showing a Markdown document, THE Rendered_Pane SHALL resolve relative image paths against the
  document's base URL (the page's `<base>`), and SHALL remove the base for an untitled document, without changing
  any `src` in the page or the Markdown.
  - Must not: rewrite image `src` attributes or the Markdown.
  - Example: `![p](images/photo.png)` in `/Users/me/Docs/note.md` loads
    `localfile://file/Users/me/Docs/images/photo.png`; the Markdown still reads `images/photo.png`.

- [1.3] WHILE showing an HTML page, THE Rendered_Pane SHALL load the page with the document's base URL, so its
  relative stylesheets, images and other files resolve against the document's folder; files on the web load as in
  a browser.
  - Must not: load the HTML page from its `file:` URL.
  - Example: `<link rel="stylesheet" href="css/site.css">` in `/Users/me/Docs/page.html` loads
    `localfile://file/Users/me/Docs/css/site.css`.

- [1.4] WHEN the page requests a `localfile:` URL, THE File_Server SHALL answer with the file's contents and MIME
  type when the file is inside an allowed folder (Requirement 2) and readable; fail as blocked (calling the
  handler's `onBlocked`) when it isn't inside an allowed folder; fail as unreadable when it can't be read; and fail
  as not a local file for any other URL.
  - Must not: read a file outside the allowed folders, or call `onBlocked` for a missing file in an allowed folder.
  - Example: with `/Users/me/Docs` allowed, `localfile://file/Users/me/Docs/a.png` (a PNG of 1,024 bytes) →
    `.file(data: <1,024 bytes>, mimeType: "image/png")`.
  - Example: with nothing allowed → `.blocked`; with `/Users/me/Docs` allowed but no `b.png` there → `.unreadable`;
    `https://example.com/a.png` → `.notLocalFile`.

- [1.5] THE File_Server SHALL serve each file with the preferred MIME type of its extension (as
  `UTType(filenameExtension:)` gives it, ignoring case), or `application/octet-stream` when there is none.
  - Must not: guess a MIME type from the file's contents.
  - Example: `png` → `image/png`; `JPG` → `image/jpeg`; `css` → `text/css`; `svg` → `image/svg+xml`; `js` →
    `text/javascript`.
  - Example: `xyz123` → `application/octet-stream`; `""` → `application/octet-stream`.

- [1.6] THE File_Server SHALL map a `localfile:` URL to the file at its percent-decoded path, and any other URL to
  nil.
  - Must not: map URLs of other schemes, such as `file:` or `https:`, to files.
  - Example: `localfile://file/Users/me/My%20Docs/a.png` → `/Users/me/My Docs/a.png`;
    `file:///Users/me/a.png` → nil.

### Requirement 2: Folder access

- [2.1] THE Folder_Access SHALL count a file as inside an allowed folder when the folder is `/` or the file's real
  path starts with the folder's real path followed by `/`. A real path is the absolute path with each symbolic link
  replaced by where it leads and each `..` applied after that, for the file (as far as its enclosing folders exist,
  when the file itself doesn't) and for the allowed folder alike.
  - Must not: count `/Users/me/Docs2/a.png` as inside `/Users/me/Docs`; count a file reached through a link inside
    an allowed folder that leads outside it as inside.
  - Example: `/Users/me/Docs/images/a.png` is inside `/Users/me/Docs`; `/Users/me/Docs` itself is not.
  - Example: with a symbolic link `/Users/me/Docs/out → /etc` and `/Users/me/Docs` allowed,
    `/Users/me/Docs/out/hosts` is not inside (its real path is `/private/etc/hosts`):
    `load(localfile://file/Users/me/Docs/out/hosts)` → `.blocked`; `/Users/me/Docs/out/missing.png` → `.blocked`
    too, not `.unreadable`.
  - Example: with that link, `/Users/me/Docs/out/../secret.txt` is not inside: `..` applies after the link, giving
    `/private/secret.txt`.
  - Example: with a link `/Users/me/Docs/latest → /Users/me/Docs/v2`, `/Users/me/Docs/latest/a.png` is inside
    `/Users/me/Docs`.
  - Example: with `/tmp/Docs` allowed (`/tmp` is a link to `/private/tmp`), both `/tmp/Docs/a.png` and
    `/private/tmp/Docs/a.png` are inside it.
  - Decided: 2026-12-02. Links and `..` are resolved in both paths before deciding, so a link inside an allowed
    folder can't reach outside it. The keys stored under `ImageFolderBookmarks` stay standardized paths, as
    release 1.7 wrote them (2.3); only the comparison resolves links (S4, delta REV-2).

- [2.2] WHEN a file is inside a folder allowed earlier in this run of the app, THE Folder_Access SHALL allow it
  without reading the stored bookmarks.
  - Must not: ask again for a folder already allowed in this run.
  - Example: after allowing `/Users/me/Docs`, every image under it loads in every window.

- [2.3] WHEN a file is inside a folder stored in user defaults under `ImageFolderBookmarks` (a dictionary from each
  folder's standardized path to a security-scoped bookmark), THE Folder_Access SHALL resolve that bookmark, start
  access to it, and allow the folder for the rest of the run.
  - Must not: allow files outside the bookmarked folder.
  - Example: defaults hold `{"/Users/me/Docs": <bookmark>}` written by release 1.7 → images under
    `/Users/me/Docs` load after relaunching, without asking.

- [2.4] WHEN a stored bookmark can't be resolved or its access can't be started, THE Folder_Access SHALL remove that
  entry from user defaults, keep the others, and go on looking.
  - Must not: remove entries whose bookmarks still resolve and start.
  - Example: defaults hold only a broken bookmark for `/Users/me/Docs` → asking about `/Users/me/Docs/a.png` removes
    the entry and answers not allowed.
  - Example: defaults hold a broken bookmark for `/Users/me/Docs` and a good one for `/Users/me` →
    `/Users/me/Docs/a.png` is allowed (the broken entry is removed if it was tried first).

- [2.5] WHEN a stored bookmark resolves but is stale, THE Folder_Access SHALL allow the folder and store a fresh
  bookmark under the resolved folder's standardized path.
  - Must not: deny access because a bookmark is stale.
  - Example: a stale bookmark for `/Users/me/Docs` that resolves to `/Users/me/Docs` is replaced by a fresh one under
    the same key.

- [2.6] WHEN asked to request access, THE Folder_Access SHALL show an Open panel choosing exactly one folder, starting
  at the given folder, with the prompt "Allow" and the message "Allow Markdown Studio to show images from this
  folder and the folders inside it. If the document's images are elsewhere, choose a folder that contains them.",
  as a sheet on the window (or a modal panel without one). WHEN the user chooses a folder, it SHALL allow it at
  once and store its bookmark; WHEN the user cancels, it SHALL store nothing and report false.
  - Must not: store a bookmark, or allow a folder, when the user cancels.
  - Example: choosing `/Users/me` → returns true, `/Users/me/Docs/a.png` is allowed, and defaults gain
    `"/Users/me": <bookmark>`.

- [2.7] THE Folder_Access SHALL be one for the whole app: a folder allowed in one window is allowed in all, and
  stays allowed in later runs.
  - Must not: keep a separate list of allowed folders per window.
  - Example: allowing `/Users/me/Docs` from `note.md` also shows images in `other.md` from the same folder.

### Requirement 3: The access bar

- [3.1] WHEN a request for a local file is blocked and the access bar isn't showing, THE Access_Bar SHALL appear
  between the formatting toolbar and the page, 34 points high: an image-warning icon, the text "Allow access to show
  this document's images." (Markdown) or "Allow access to show this page's images and styles." (HTML), and the
  buttons "Not Now" and "Allow Access…".
  - Must not: show the bar twice, or for files that are missing.
  - Example: opening `/Users/me/Docs/note.md` with `![p](images/photo.png)` and nothing allowed shows the bar.

- [3.2] WHEN the user clicks Not Now, THE Access_Bar SHALL hide, and SHALL appear again the next time a request is
  blocked.
  - Must not: remember Not Now beyond the next blocked request.
  - Example: Not Now, then editing the document so its images load again, shows the bar again.

- [3.3] WHEN the user clicks Allow Access…, THE Access_Bar SHALL ask for access starting at the document's folder
  (the home folder for an untitled document); WHEN access is given it SHALL hide and the page SHALL load its images
  again (and an HTML page its stylesheet links), without counting that as an edit; WHEN the user cancels, the bar
  SHALL stay.
  - Must not: change the document, or hide the bar when the user cancels.
  - Example: Allow Access…, choosing `/Users/me/Docs` → the bar hides and `photo.png` appears; the document isn't
    changed.

### Requirement 4: Links to local files

- [4.1] SUPERSEDED by 4.3 on 2026-12-02 (delta REV-2)

- [4.2] WHEN the user ⌘-clicks a link to a local file in an editable pane, THE Rendered_Pane SHALL NOT open it
  (web-content-safety#2.5).
  - Must not: navigate the pane to the file.
  - Example: ⌘-clicking `[next](other.md)` in `note.md` does nothing.

- [4.3] WHEN a link to a `localfile:` URL is followed (a click on a read-only page or on an HTML page whose scripts
  are running), THE Rendered_Pane SHALL open the file it names as a document in Markdown Studio, by handing
  `.document(<the file's URL>)` to the opener (web-content-safety#2.7, #2.8), unless the link only adds a
  `#fragment` to the document's folder (a link within this page), which does nothing; the pane SHALL stay on its
  page.
  - Must not: load the linked file in the rendered pane; hand it to the system to run or to open in another app.
  - Example: on `/Users/me/Docs/page.html` with scripts running, clicking `<a href="other.html">` hands
    `.document(file:///Users/me/Docs/other.html)` to the opener; with the default opener, `other.html` opens in a
    Markdown Studio window, as File ▸ Open would open it.
  - Example: clicking `<a href="notes.md#part">` hands `.document(file:///Users/me/Docs/notes.md)` to the opener.
  - Example: clicking `<a href="tools/run.command">` hands `.document(file:///Users/me/Docs/tools/run.command)` to
    the opener; the default opener asks `NSDocumentController` for it, so it is never run or opened in another app.
  - Example: clicking `<a href="#intro">` does nothing, and nothing is handed to the opener.
  - Decided: 2026-12-02. A link to a local file opens in Markdown Studio, never with the system, which could run
    an app or a `.command` file (S1, delta REV-2).
