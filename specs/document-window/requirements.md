---
clear: 1.2
spec: document-window
tier: 3
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [document-window]
evidence: tests/audit/document-window/
run: "cd units && swift test --filter 'DocumentWindowAudit'"
setup: none
---

# Document window

The document window as a whole: which panes it shows for each format, their split, hiding and showing the source
pane in each tab, the source pane's header, the toolbar's order, and how menu commands find the document in
front. Entry point: `DocumentWindowUnit` (`DocumentWindowEntryPoint`). The window's SwiftUI composition lives in
app/ as wiring; the controls in it belong to other specs, named in each clause. Here the "source pane" is the
Markdown or HTML source of a two-pane document, or the only pane of any other text file.

### Requirement 1: Panes

- [1.1] WHEN a Markdown or HTML document is shown (`WindowContentKind.markdown` or `.html`), THE Document_Window
  SHALL show the source pane on the left, headed by its header (3.1), and the rendered pane on the right, headed by
  the formatting toolbar, side by side with a divider the user can drag.
  - Must not: put the rendered pane on the left, or show only one pane for Markdown or HTML.
  - Example: `notes.md` → Markdown source left, formatted document right.
  - Example: `page.html` → HTML source left, the page right.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.2] WHEN any other text file is shown (`.json` or `.text`), THE Document_Window SHALL show only the source pane,
  headed by its header, filling the window.
  - Must not: show a rendered pane, a formatting toolbar or a hide-pane button for it.
  - Example: `main.swift` → one pane headed "Swift".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.3] THE Document_Window SHALL open new document windows at 1,100 × 720 points, and keep the source pane at
  least 280 points wide and the rendered pane at least 360 points wide.
  - Must not: let the divider squeeze either pane below its minimum.
  - Example: dragging the divider all the way left stops with the source pane 280 points wide.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.4] WHEN a Markdown or HTML document's window has been laid out for the first time, THE Document_Window SHALL
  put the divider so the source pane takes a third of the split's width (less the divider) and the rendered pane
  two thirds.
  - Must not: apply the initial split again after the user has moved the divider.
  - Example: a split 901 points wide with a 1-point divider → source pane 300 points.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.5] THE Document_Window SHALL keep its content below the title bar, toolbar and tab bar.
  - Must not: put the panes, or the divider, under the title bar or toolbar.
  - Example: the find bar or the source header sits just below the toolbar, never behind it.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.6] WHEN a document's format changes because its name changed (document-files#4.6), THE Document_Window SHALL
  show the panes, header and source pane name for the new format.
  - Must not: keep a rendered pane for a document whose new format has none.
  - Example: an untitled document saved as `notes.txt` → the rendered pane goes away; the header reads "Plain
    Text" and counts lines.
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 2: Hiding and showing the source pane

- [2.1] WHEN a Markdown or HTML document's source pane is hidden, THE Document_Window SHALL show only the rendered
  pane, filling the window; WHEN it is shown again, both panes.
  - Must not: hide the source pane of a one-pane document (`toggleSourcePane()` does nothing for it).
  - Example: Markdown, `toggleSourcePane()` → `isSourcePaneVisible` false; again → true.
  - Example: JSON, `toggleSourcePane()` → `isSourcePaneVisible` stays true.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.2] THE Document_Window SHALL keep the source pane's hidden or shown state per tab (window), starting shown in
  every new window, and not remember it after the window closes.
  - Must not: hide the source pane in other tabs.
  - Example: hide it in tab 1 → tab 2 still shows both panes.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.3] THE Document_Window SHALL show the Hide/Show source pane button at the start of the source pane's header
  while the pane is shown (a panel with a left arrow, in the secondary colour, titled "Hide <Name> Pane", help
  "Hide the <Name> pane (⌃⌘M)"), and at the start of the formatting toolbar while it's hidden (a panel with a
  right arrow, in the accent colour, titled "Show <Name> Pane", help "Show the <Name> pane (⌃⌘M)"), where <Name>
  is the source pane's name, the document's format name.
  - Must not: show the button for a one-pane document.
  - Example: Markdown, pane shown → help "Hide the Markdown pane (⌃⌘M)"; hidden → "Show the Markdown pane
    (⌃⌘M)", in the accent colour, at the start of the formatting toolbar.
  - Example: HTML → "Hide HTML Pane".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.4] THE View menu SHALL have "Show or Hide <Name> Pane" (⌃⌘M), named for the front document's source pane
  ("Markdown" when no document window is in front), which hides or shows the front document's source pane, and
  does nothing for a one-pane document.
  - Must not: act on a document other than the front one.
  - Example: an HTML page in front → "Show or Hide HTML Pane".
  - Example: only the guide open → "Show or Hide Markdown Pane", doing nothing.
  - Example: a Swift file in front → "Show or Hide Swift Pane", doing nothing.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.5] WHEN the source pane is hidden, THE Document_Window SHALL remember its share of the split's width; WHEN it
  is shown again, it SHALL come back at that share (a third if it was never measured).
  - Must not: bring the pane back at its minimum width.
  - Example: source pane dragged to half the split, hidden, shown → half again.
  - Example: with a split that isn't laid out, hiding keeps the previous share (`sourceFraction` unchanged).
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.6] WHEN the source pane is shown again, THE Document_Window SHALL bring it to the rendered pane's place in the
  document (linked-scrolling); WHEN it is hidden, Find SHALL search the rendered pane and keyboard focus SHALL move
  to the rendered pane (find-replace).
  - Must not: show the source pane scrolled back to the top.
  - Example: rendered pane at the third heading, show the source pane → the source pane at the third heading.
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 3: The source pane's header

- [3.1] THE source pane's header SHALL be 36 points high on the bar background and show, from the left: the
  Hide/Show button (two-pane documents only, 2.3), the format's name with the `number` symbol, then at the right
  end the Fold All and Unfold All buttons (JSON only, 3.4) and the count (3.2, 3.3).
  - Must not: show the Hide/Show button in a one-pane document's header.
  - Example: `notes.md` → [hide button] "Markdown" … "120 words".
  - Example: `data.json` → "JSON" … [Fold All] [Unfold All] "40 lines".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [3.2] WHEN the document is Markdown, THE header SHALL count words, as runs of characters between whitespace
  (Unicode White_Space, including no-break spaces and newlines), shown as "1 word" for exactly one and "<N> words"
  otherwise (zero included), updated as the text changes.
  - Must not: count words for HTML or any other format, or count Markdown syntax characters joined to a word separately.
  - Must not: say "1 words", or "0 word".
  - Example: "Hello  world\n" → "2 words"; "" → "0 words"; "**bold** text" → "2 words"; "a\u{00A0}b" → "2 words".
  - Example: "one" → "1 word"; "  one\n" → "1 word"; "one two" → "2 words".
  - Example: `headerCountText("one", kind: .markdown)` → "1 word"; `headerCountText("", kind: .markdown)` →
    "0 words".
  - Decided: 2026-12-01. Adopted from release 1.7.
  - Decided: 2026-12-02. Singular for exactly one word, replacing 1.7's "1 words" (delta REV-2).
- [3.3] WHEN the document is anything but Markdown (HTML included), THE header SHALL count lines, shown as "1
  line" for exactly one and "<N> lines" otherwise (zero included), updated as the text changes: none for empty
  text, otherwise the number of line feeds plus one, less one when the text ends with a line feed.
  - Must not: count a final line feed as starting another line.
  - Must not: say "1 lines", or "0 line".
  - Example: "" → "0 lines"; "a" → 1; "a\n" → 1; "a\nb" → 2; "\n" → 1; "a\n\n" → 2.
  - Example: "a\r\nb" → 2; "a\rb" → 1 (a lone carriage return doesn't end a line).
  - Example: `headerCountText("a", kind: .text)` → "1 line"; `headerCountText("\n", kind: .json)` → "1 line";
    `headerCountText("a\nb", kind: .html)` → "2 lines"; `headerCountText("", kind: .text)` → "0 lines".
  - Decided: 2026-12-01. Adopted from release 1.7.
  - Decided: 2026-12-02. Singular for exactly one line, replacing 1.7's "1 lines" (delta REV-2).
- [3.4] WHEN the document is JSON, THE header SHALL show icon buttons Fold All ("Collapse every object and array
  inside the top level") and Unfold All ("Expand every collapsed object and array") before the count, which fold
  and unfold the source (json-folding).
  - Must not: show them for any other format.
  - Example: `data.json` → both buttons; `data.yaml` → neither.
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 4: Toolbar

- [4.1] THE document window's toolbar SHALL hold, in order: Show File Path (file-path-display#3.2), Dark Mode
  (view-options#4.4), Zoom (view-options#2.6), Link Scrolling (two-pane documents only, linked-scrolling) and Find
  (find-replace).
  - Must not: show Link Scrolling for a one-pane document.
  - Example: `notes.md` → five items; `main.swift` → four, with no Link Scrolling.
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 5: The document in front

- [5.1] THE Document_Registry SHALL give menu commands the document of the key window, else of the main window,
  looked up when the command runs; with neither a registered document window, there is none and the command does
  nothing (or beeps where its spec says).
  - Must not: act on a document window that is neither key nor main.
  - Example: key window is the guide, main window `a.md` → `current()` is `a.md`'s entry.
  - Example: no document windows → `current()` is nil.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [5.2] WHEN a document window becomes key, THE Document_Registry SHALL make its document the front one; WHEN a
  document window closes, it SHALL forget it, and if it was the key window there is no front document until
  another becomes key. It SHALL publish a change only when the front document (or 5.4's focus) actually changes,
  through its `objectWillChange`, which is the standard `ObservableObjectPublisher` for every registry the contract
  can return, so menus observe it without a cast.
  - Must not: keep a closed window's document as the front one.
  - Must not: publish changes through any other publisher than `objectWillChange`.
  - Example: register A and B; B becomes key → `front` is B; B closes while key → `front` nil.
  - Example: A becomes key twice → one change published.
  - Example: `let publisher: ObservableObjectPublisher = registry.objectWillChange` on the
    `any DocumentWindowRegistering<Entry>` that `makeRegistry` returns compiles with no cast; a subscriber to it
    receives one value when B becomes key.
  - Decided: 2026-12-01. Adopted from release 1.7.
  - Decided: 2026-12-02. The registry is observable through the contract without a downcast; no behaviour
    change (delta REV-2).
- [5.3] THE Document_Registry SHALL give the frontmost other visible registered document window as the one a new
  document can join as a tab (window-placement#1.3).
  - Must not: return the new window itself, a hidden window, or a window that isn't a document window.
  - Example: windows front to back [new, guide, B (hidden), A] → A.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [5.4] THE Document_Registry SHALL report whether the front document's rendered pane has keyboard focus: taken
  when a window becomes key, and updated when that document's rendered pane gains or loses focus; WHEN a
  document's rendered pane gains focus and it's the current document (5.1) but not yet the front one, it SHALL
  become the front one.
  - Must not: report focus from a document that isn't in front.
  - Example: A in front, B's rendered pane loses focus → unchanged.
  - Example: A in front, A's rendered pane gains focus → `isFrontRenderedPaneFocused` true.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [5.5] WHEN a document window's content appears, THE app SHALL register the window's controllers with the
  Document_Registry; if the window is already key, it becomes the front document at once.
  - Must not: leave an already-key window without a front document until it is clicked.
  - Example: the first document opened at launch is the front document without being clicked.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [5.6] THE View menu SHALL hold the app's items in this order, before the system's toolbar items: Zoom In, Zoom
  Out, Actual Size (view-options#2.5); a divider; Show or Hide <Name> Pane (2.4); Show File Path in Title and Show
  Status Bar (file-path-display#3.3, #4.3); Dark Mode (view-options#4.5); a divider; the linked-scrolling items; a
  divider; Outline; a divider.
  - Must not: place another unit's items between these, or repeat any of them.
  - Example: View menu with `notes.md` in front → Zoom In, Zoom Out, Actual Size, —, Show or Hide Markdown Pane,
    Show File Path in Title, Show Status Bar, Dark Mode ▸, —, …
  - Decided: 2026-12-01. Adopted from release 1.7.
