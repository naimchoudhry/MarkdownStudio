<p align="center">
  <img src="docs/images/icon.png" width="128" height="128" alt="Markdown Studio icon">
</p>

<h1 align="center">Markdown Studio</h1>

<p align="center">
  A native Mac app for writing Markdown and HTML, with the source and the formatted document side by side — and both of them editable.
  It's also a quick, coloured editor for plain text, source code and config files.
</p>

![Markdown Studio showing Markdown source on the left and the rendered document on the right](docs/images/main-light.png)

## Demo

https://github.com/user-attachments/assets/e3367b8f-3abf-4afb-ab6a-28edb3d71b8c

An 80-second tour: Markdown edited on either side, outline, find, linked scrolling, appearance and zoom, front matter, then HTML pages (editing the page and running its scripts), Swift code, JSON folding, a shell config file and plain text. ([MP4, 7 MB](docs/videos/demo.mp4))

## What's new

**2.1.4** — December 2026
- **Scripts without an extension are coloured.** A file such as `deploy` or `run-tests` that starts with a `#!` line, like `#!/usr/bin/env python3`, opens in the colours of the language that line names: Python, shell, JavaScript (Node), Ruby or Swift. Before, it opened as plain text.

**2.1.3** — December 2026
- Markdown Studio Guide in the Help menu no longer has a keyboard shortcut: macOS uses ⌘? for its own Show Help menu shortcut, and took it away from the guide the first time the Help menu was opened. Open the guide with Help ▸ Markdown Studio Guide.

**2.1.2** — December 2026
- A regular-expression search in the Markdown pane, an HTML page's source or a text or code file is stopped after 5 seconds, with "Search took too long" in the find bar. Before, some patterns, such as `(a+)+b` over a long run of a's, could search there for ever and freeze the app.

**2.1** — December 2026
- **Front matter.** A document that starts with front matter (`name: value` lines between two `---` lines) shows its fields in a quiet panel at the top of the rendered pane, instead of as a rule and a heading.
- Editing in the rendered pane keeps front matter exactly as it was; before, any edit there could turn its fields into a heading in the saved file.
- Saving, closing or quitting with ⌘S, ⌘W or ⌘Q straight after typing in the rendered pane keeps the last edit; before, it could be left out of the saved file.

**2.0** — December 2026
- **Rebuilt from the ground up.** Every feature is written down as precise rules (`specs/`) and checked by more than 1,400 automatic tests written separately from the code, which found and fixed many small faults along the way.
- **Safer links.** Clicked links in Help and in HTML pages with scripts running open only web and mail links; a link to a file opens it in Markdown Studio, never runs it. `javascript:` links never run, and an image folder you allowed no longer gives access through symbolic links pointing elsewhere.
- Editing an HTML page with overlapping tags no longer duplicates text or loses end tags in the saved file. Smart quotes, dashes and text replacement are off in the rendered pane.
- Files with a byte order mark keep it when saved. In regular-expression find, `^` and `$` match at every line.
- Link Scrolling is one setting for all windows, ⌘= zooms in too, and the header says "1 word".
- Many editing fixes: Code Block → Body, Return in code blocks, ⇧Tab in nested lists, `&quot;` in HTML pages and more (see Help ▸ Version History).

**1.7** — November 2026
- **Edit HTML pages side by side.** `.html` files open with their source (on the Markdown pane's paper-textured gray) next to the page as a browser shows it, and both are editable. Edits on the page change only the part of the source you edited, so indentation, comments and everything else stay as written.
- The formatting toolbar works on HTML pages, and **Run Scripts** shows the page with its scripts running (editing on the page pauses meanwhile).

**1.5** — November 2026
- **Pinch to zoom** on the trackpad, smoothly, snapping to 100% when close.
- **Fold JSON** objects and arrays with arrows in the margin, or Fold All / Unfold All.
- Large code files (over 2 MB) are coloured too, in the background.
- Text and code files have a plain white background; Markdown keeps its paper-textured gray.
- The find bar's Markdown / Rendered switch only appears when both panes are showing.
- Files without an extension, such as `README`, `LICENSE` or an executable script, can be opened from Finder with **Open With ▸ Markdown Studio**, as plain text.

**1.4** — November 2026
- **Status bar** with the document's full path (View ▸ Show Status Bar, ⌘/). The **Revert** menu now lives at its right end, shown once the document has changed.
- The Show/Hide Markdown Pane button points the way the pane will go, and is orange only while the pane is hidden.

**1.3** — November 2026
- **Text and code files.** Open `.txt`, `.swift`, `.py`, `.json`, `.zshrc` and other text files for quick editing, like a Mac-native alternative to `nano` or `vim`. They get a single source pane, coloured in Xcode's colours and headed with the file's format ("Swift", "JSON", "Python"…), and are saved back exactly as they were.
- Open any text file from Terminal with `open -a MarkdownStudio <file>`.
- **Images next to the document** (relative paths like `docs/images/photo.png`) are shown in the rendered pane, after you allow access to their folder once.
- **Revert** from the toolbar (shown once the document has changed) or File ▸ Revert to Last Opened (⌥⌘Z): back to how the document was when opened in that tab, to the last save, or to any earlier version.
- The tab bar's **+** button asks whether to create a new document or open existing ones.
- Markdown documents open with the rendered pane taking two thirds of the window.
- A new path icon for Show File Path, and the Show/Hide Markdown Pane button in the accent colour.
- **Help ▸ Version History** shows what changed in each release.
- Fixed: the tab bar setting is remembered again, showing the Markdown pane again no longer jumps back to the top of the document, and typing or undoing in the rendered pane no longer makes it jump.

**1.2** — November 2026
- **Hideable Markdown pane.** Hide the source to see only the formatted document, with the button in the pane's header, View ▸ Show or Hide Markdown Pane, or ⌃⌘M. Each tab keeps its own layout.
- The Markdown pane has a soft, paper-textured light gray background.

**1.1** — October 2026
- **Syntax colouring** for fenced code blocks in the rendered pane.

## Features

- **Two editable panes.** Type Markdown on the left, or edit the formatted document on the right like a word processor. Each side updates the other as you type. Documents open with the rendered pane taking two thirds of the window.
- **Formatting toolbar.** Text styles (Body, Title 1–6, Code Block), bold, italic, strikethrough, inline code, bulleted lists with bullet styles, numbered lists, checklists, block quotes, links and horizontal rules.
- **HTML pages too.** Open an `.html` file to see its source next to the page itself, with its own styles, and edit either side. Edits on the page change only the source you edited, leaving the rest of the file exactly as written. Scripts stay off while you edit; Run Scripts shows the page as it runs.
- **Copy and paste that understands Markdown.** Copy from the rendered pane and get Markdown as plain text, plus rich text for other apps. Paste plain-text Markdown into the rendered pane and it's formatted.
- **Text and code files too.** Open any text file, such as `.txt`, `.swift`, `.py`, `.json`, `.zshrc` or a file with no extension, for quick editing: it gets a single coloured source pane headed with its format, and is saved back exactly as it was. A script with no extension is coloured by the `#!` line it starts with.
- **Syntax colouring.** Fenced code blocks with a language name are coloured in the rendered pane in Xcode's colours: Swift, Python, JavaScript/TypeScript, JSON, shell, HTML, CSS, C/C++/Objective-C, Java, Kotlin, C#, Go, Rust, Ruby, SQL, YAML and diffs.
- **Find & Replace.** Search either pane, with match case, whole word / starts with / ends with, wrap around, and regular expressions (with `^` and `$` matching at every line) and `$1`-style replacements.
- **Linked scrolling.** Keep both panes aligned as you scroll, line for line, even inside long lists and tables, or scroll them independently. One setting for all windows.
- **Collapsible sections and outline view.** Fold any section from its title, or show only Titles 1–N to see the document's outline.
- **Zoom, Dark Mode and file paths.** Scale the text in both panes (toolbar, ⌘+ or ⌘=, ⌘−, or pinch on the trackpad), choose light, dark or system appearance, and see where each file lives in the window title, tabs and status bar.
- **Hideable Markdown pane.** Hide the source to see only the formatted document, separately in each tab. The Markdown pane has a soft, paper-textured background.
- **Revert and version history.** Go back to the document as it was when opened in each tab, to the last save, or browse every earlier version.
- **Tabs or windows.** Choose whether opened files go in a new tab, a new window, or ask each time. The tab bar's **+** button offers a new document or opening existing ones.
- **Built-in guide.** Help ▸ Markdown Studio Guide covers every feature, with a complete Markdown syntax reference.

Supported Markdown includes CommonMark plus GitHub-Flavored Markdown tables, strikethrough, task lists and automatic links. Embedded HTML blocks are rendered and preserved exactly as written, and front matter at the top of a document is shown as a panel of its fields and kept exactly as written.

## Screenshots

**Front matter**

![A document's front matter shown as a panel of its fields at the top of the rendered pane, next to its source in the Markdown pane](docs/images/front-matter.png)

**HTML pages**

![An HTML page open in Markdown Studio: its source on the left and the styled page on the right, both editable](docs/images/html-page.png)

**Syntax colouring**

![Swift, Python and JSON code blocks coloured in the rendered pane, next to their Markdown source](docs/images/code-colouring.png)

| Find & Replace | Outline view |
| --- | --- |
| ![Find and Replace highlighting every match in the rendered pane](docs/images/find-replace.png) | ![Outline view showing only the document's titles](docs/images/outline.png) |

**Dark Mode**

![Markdown Studio in Dark Mode](docs/images/main-dark.png)

**Text and code files**

![A Swift file open in Markdown Studio: a single pane headed "Swift", coloured in Xcode's colours, with other files in tabs](docs/images/code-file.png)

**Folding JSON**

![A JSON file with some objects folded to {…} and arrows in the margin to fold or unfold each one](docs/images/json-folding.png)

## Requirements

- macOS 15 or later
- To build: Xcode 26 or later (Swift 6)

## Building and installing

Open `MarkdownStudio.xcodeproj` in Xcode and run the **MarkdownStudio** scheme.

Or build an optimised Release copy and install it in `/Applications` from the command line:

```bash
./install.sh
```

The script builds into `build/`, quits the app if it's running, replaces `/Applications/MarkdownStudio.app` and registers it with macOS so Finder and Spotlight pick up the new copy. Run it again after making changes.

> If your account can't write to `/Applications` (for example a standard, non-admin user, or an existing copy owned by another user), the script uses `sudo` for the copy into `/Applications` and asks for an administrator password. Run the script itself without `sudo`, so the `build/` folder stays owned by you.

> The app is signed to run locally ("Sign to Run Locally"). To share a build with others without macOS security warnings, sign it with a Developer ID certificate and notarize it.

## Keyboard shortcuts

| Action | Shortcut |
| --- | --- |
| Bold / Italic / Strikethrough | ⌘B / ⌘I / ⇧⌘X |
| Inline code / Link | ⌥⌘C / ⌘K |
| Body text / Title 1–6 | ⌥⌘0 / ⌥⌘1–⌥⌘6 |
| Bulleted / Numbered list / Checklist | ⇧⌘7 / ⇧⌘9 / ⇧⌘L |
| Block quote | ⌘' |
| Show or hide Find / Find and Replace | ⌘F / ⌥⌘F |
| Find next / previous | ⌘G / ⇧⌘G |
| Zoom in / out / actual size | ⌘+ or ⌘= / ⌘− / ⌘0 |
| Show everything / titles 1–N | ⌃⌘0 / ⌃⌘1–⌃⌘6 |
| Link or unlink scrolling | ⌥⌘L |
| Show or hide the Markdown pane | ⌃⌘M |
| Show or hide the status bar | ⌘/ |
| Open in new tab | ⌥⌘O |
| Revert to last opened | ⌥⌘Z |

## How it works

The left pane is an `NSTextView` holding the source, which is the document that's saved. The right pane is a `WKWebView` running a small, dependency-free Markdown engine (`markdown.js`) that converts Markdown to HTML for display and converts the edited HTML back to Markdown. An edit is written back a tenth of a second after typing stops, or at once when a ⌘ shortcut (Save, Close, Quit) reaches the page, so the document has it before the shortcut acts. Every rendered block records the source line it came from, which is what keeps linked scrolling aligned. Raw HTML blocks and front matter also carry their exact source, which is written back unchanged.

HTML pages are shown as themselves, loaded from the document's text with their scripts off. `htmleditor.js` runs in its own JavaScript world: it tokenizes the source with the position of every element, matches each element on the page to the tag it came from, and watches edits with a `MutationObserver`. After an edit, it writes again only the source of what changed, reusing the original source for every child, gap and comment that didn't, even where the page's tags overlap.

Other files that aren't Markdown open with only the source pane, coloured by the same `syntax.js` tokenizer running in Apple's built-in JavaScriptCore. The text itself is never changed, so files are saved exactly as they were.

### Built under CLEAR

Since 2.0 the app follows the CLEAR process (`clear/rules.md`). Each feature has a spec of numbered clauses (`specs/<feature>/requirements.md`, changed only through deltas in `specs/<feature>/deltas/`), a unit in the `units/` Swift package with a narrow contract, an implementation, and audit tests written from the spec and contract alone. `app/` only wires the units together. `clear/bin/clear` runs the checks and records each spec's verdict in the `clear-records` branch.

```
app/                         App entry, scenes, menus and wiring (no feature logic)
specs/                       One spec per feature: requirements.md (clauses), deltas/, findings/
units/                       Swift package: one folder per feature unit
├── Package.swift
├── markdown-format/         markdown.js: Markdown ⇄ HTML
├── markdown-editing/        editor.html, editor.js: the editable rendered page, outline folding
├── html-editing/            htmleditor.js: editing HTML pages in place
├── rendered-pane/           The WKWebView pane, navigation and link safety
├── source-pane/             The NSTextView source pane
├── syntax-colouring/        syntax.js tokenizer and colours
├── json-folding/            Folding JSON objects and arrays
├── find-replace/            Find bar, matching and replacing in both panes
├── linked-scrolling/        Keeping the panes aligned
├── local-files/             Images next to the document (folder access, localfile: serving)
├── document-files/          Reading, saving and reverting documents
├── document-window/         Window layout, pane header, front-window registry
├── view-options/            Zoom, pinch to zoom, appearance
├── file-path-display/       File paths in titles, tabs and the status bar
├── window-placement/        Tabs or windows for opened files
└── help/                    Guide and Version History
    each unit: contract/ (its API), src/ (the implementation), tests/audit/ (evidence), tests/unit/
clear/                       Rules, roles and the clear command
docs/                        README screenshots, demo video and Demo.md
Design/                      App icon sources
```

Try it with [`docs/Demo.md`](docs/Demo.md) and [`docs/Code Samples.md`](docs/Code%20Samples.md).

To edit any text file from Terminal, use `open -a MarkdownStudio <file>`, for example `open -a MarkdownStudio ~/.zshrc`.
