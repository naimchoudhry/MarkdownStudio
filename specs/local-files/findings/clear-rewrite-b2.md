# Findings: clear-rewrite-backward-2 · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| local-files/src/LocalImages.swift:118-128 | Base URL `localfile://file` + standardized, composed folder path with trailing `/`; `""` for no document | local-files#1.1 |
| markdown-editing/Resources/editor.js:365-370, RenderedEditorView.swift:150, 308 | `<base href>` set or removed; image `src` untouched | local-files#1.2 |
| RenderedEditorView.swift:143-152, 217 | HTML page loaded with the base URL; reloaded when the folder changes | local-files#1.3, html-pages#1.5 |
| LocalImages.swift:135-140 | `load`: not local file / blocked / unreadable / file+MIME | local-files#1.4 |
| LocalFilesUnit.swift:26-28 | MIME from UTType of the lower-cased extension, else octet-stream | local-files#1.5 |
| LocalImages.swift:130-133 | `localfile:` URL to percent-decoded path, others nil | local-files#1.6 |
| LocalImages.swift:26-41, 98-100 | Inside-folder test (`/` or prefix + `/`), session set first | local-files#2.1, #2.2 |
| LocalImages.swift:30-40, 56-61 | Resolve stored bookmark, start access, remember for the run; drop broken entries; refresh stale ones | local-files#2.3, #2.4, #2.5 |
| LocalImages.swift:44-54, 87-106 | Open panel, one folder, prompt/message, sheet or modal; allow and store on OK, nothing on cancel | local-files#2.6 |
| LocalImages.swift:12-24, LocalFilesUnit.swift:8-19 | One `FolderAccess` made by the app, shared | local-files#2.7 |
| LocalImages.swift:148-179 | Scheme handler answers a request by `load`, calls `onBlocked` only for `.blocked` | local-files#1.4, #3.1 |
| rendered-pane/src/EditorController.swift:77-83, ImageAccessBar.swift | Bar shown once per block; Not Now hides; Allow Access starts at the document's folder (home if untitled), reloads images on success | local-files#3.1, #3.2, #3.3 |
| editor.js:373-378, htmleditor.js:206-209 | Images (and stylesheet links) replaced by copies to load again; not counted as an edit | local-files#3.3, html-pages#2.9 |
| RenderedPaneUnit.swift:44-52 | `localfile:` link opens the file; `#fragment` of own folder does nothing | local-files#4.1 |
| RenderedEditorView.swift:276-278 | ⌘-click of a local-file link ignored (`linkToOpen`) | local-files#4.2 |
| RenderedEditorView.swift:410-427 | Read-only views: `NoLocalFileServer`, every `localfile:` request fails with `badURL` | no clause |

## Flags
- FLAG (no clause) `units/rendered-pane/src/RenderedEditorView.swift:88, 410-427`: a view made without local files (the read-only Help and Version History views) gets a placeholder file server that fails every `localfile:` request. No clause says read-only views serve no local files. Suggest: add a clause (rendered-editing#9.1) or remove the stand-in.
- FLAG (no clause) `units/local-files/src/LocalImages.swift:130-133`: `fileURL(for:)` accepts any host (`localfile://anything/...`) and ignores query and fragment. 1.6 says "a `localfile:` URL" without naming the host. Suggest: add an example or require host `file`.

## Open
- 2.1 and 1.4 compare the standardized path only; symlinks inside an allowed folder that point outside it are followed by `readFile`. The sandbox may stop this; is it intended?
- 2.4 says the loop goes on after a broken bookmark; `canRead` also rewrites user defaults while iterating `stored` (a copy), which is as clause 2.4 reads, but the clause's "if it was tried first" leaves the order of trial open (dictionary order here).
- A `readable` folder is the stored key, not the resolved URL's path (`LocalImages.swift:37`); the same unless a folder was moved.
