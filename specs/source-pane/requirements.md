---
clear: 1.2
spec: source-pane
tier: 2
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [source-pane]
evidence: tests/audit/source-pane/
run: "cd units && swift test --filter 'SourcePaneAudit'"
setup: none
---

# Source pane

The plain-text editor that shows a document's source: the Markdown pane and the HTML pane of two-pane documents,
and the only pane of every other text or code file. Contract: `units/source-pane/contract/SourcePaneContract.swift`
(entry point `SourcePaneEntryPoint`, editor `SourceEditorControlling`).

How the pane colours its text is in `syntax-colouring` (Requirement 3), how it folds JSON in `json-folding`, how
searches run in it in `find-replace`, and how its scroll position follows the rendered pane in `linked-scrolling`.
This spec describes the editor itself, how outside changes reach it, and how its scroll position maps to source
lines.

Offsets are UTF-16 units, as `NSString` counts them. Lines count from 0.

### Requirement 1: Plain-text editing

- [1.1] WHEN the user changes the text in THE Source_Pane (typing, pasting, deleting, dragging text, Undo, Redo, or
  a replacement made by find & replace in this pane), THE Source_Pane SHALL report the pane's whole new text to the
  document after each change (the text binding, or `onTextChange` of `makeSourceEditor`).
  - Must not: report text that lags behind the pane, or skip a change, so that saving would lose an edit.
  - Must not: report anything when nothing changed.
  - Example: text `ab` with the insertion point at 2; the user types `c` → the document text is `abc`.
  - Example: the user then presses ⌘Z → the document text is `ab` again.

- [1.2] THE Source_Pane SHALL hold plain text only: pasted or dropped rich text arrives as its characters alone, in
  the pane's own font, and images or other attachments can't be inserted.
  - Must not: keep a pasted font, size, colour or link; insert an attachment character (U+FFFC).
  - Example: pasting bold red 24 pt `Hi` copied from a web page → the text gains `Hi`, shown in the pane's
    monospaced font and colour, and the document text gains exactly `Hi`.

- [1.3] THE Source_Pane SHALL keep what the user types exactly as typed: smart quotes, smart dashes, text
  replacement and automatic spelling correction are all off.
  - Must not: turn `"` or `'` into curly quotes, `--` into a dash, or correct a misspelt word.
  - Example: typing `"quote" -- teh ` → the text is exactly `"quote" -- teh ` (straight quotes, two hyphens,
    `teh` unchanged).

- [1.4] THE Source_Pane SHALL support Undo (⌘Z) and Redo (⇧⌘Z) of every change to its text, including changes that
  arrived from elsewhere (2.2). A typing run (characters typed one after another in the pane, with no pause,
  insertion-point move or other command between them) SHALL be undone, and redone, as one step.
  - Must not: lose the undo history when the zoom, background or colouring language changes (1.8).
  - Must not: undo a typing run one keystroke at a time.
  - Example: `one two`; the rendered pane bolds `two`, so the pane shows `one **two**`; with the source pane
    focused, ⌘Z → the pane and the document text are `one two` again, and ⇧⌘Z → `one **two**`.
  - Example: text `a`, insertion point at 1; the user types `b`, `c`, `d` → `abcd`; ⌘Z → `a` (not `abc`);
    ⇧⌘Z → `abcd`.
  - Example: text `a`, insertion point at 1; the user types `bc`, clicks to put the insertion point at 0 and types
    `x` → `xabc`; ⌘Z → `abc`; ⌘Z again → `a`.
  - Decided: 2026-12-02. Undo removes a typing run as one step, as release 1.7 did (AppKit's typing undo), not one
    step per keystroke (delta REV-2).

- [1.5] THE Source_Pane SHALL show its text in the monospaced system font, regular weight, at 13 pt × the zoom
  factor (`SourcePaneLayout.baseFontSize`), and WHEN the zoom changes it SHALL show all of the text, and text typed
  afterwards, at the new size.
  - Must not: change the text when the zoom changes; leave newly typed text at the old size.
  - Example: zoom 1.0 → 13 pt; zoom 1.5 → 19.5 pt; zoom 0.7 → 9.1 pt.

- [1.6] THE Source_Pane SHALL leave 17 pt between its left and right edges and the text (the 12 pt inset
  `SourcePaneLayout.horizontalInset` plus the text container's 5 pt line padding `SourcePaneLayout.linePadding`),
  and 16 pt above the first line and below the last (`SourcePaneLayout.verticalInset`).
  - Must not: let text touch the pane's edges.
  - Example: scrolled to the top at zoom 1.0, the first line's glyphs start 17 pt from the pane's left edge and
    16 pt below its top edge.
  - Decided: 2026-12-01. Keep release 1.7's look: 12 pt inset plus AppKit's 5 pt line padding, 17 pt in all; the
    clause first gave the inset alone (delta REV-1).

- [1.7] THE Source_Pane SHALL draw the `paper` background for Markdown and HTML documents, and the `plain`
  background (the system text background: white in light mode) for every other file. The paper background is a
  very light gray (about 96.5% brightness) with a fine random grain of about ±3.5% in light mode, and in dark mode a
  dark gray (about 14% brightness, a little lighter than the default dark text background) with a grain of about
  ±3%. The grain is the same every launch and stays fine on Retina displays, and the background follows the app's
  light or dark appearance as it changes.
  - Must not: give a code or plain-text file the paper background, or a Markdown or HTML document the plain one.
  - Must not: draw a different grain pattern on each launch, or keep the light background after the app switches
    to dark mode.
  - Decided: 2026-12-01. The brightness figures are the displayed sRGB values (what is measured on screen), not
    device gray values: the dark paper's mean is sRGB gray 0.14, the light paper's 0.965 (delta REV-1).
  - Example: `notes.md` and `index.html` → paper; `main.swift`, `data.json`, `README` → plain.

- [1.8] WHEN the zoom, the colouring language or the background changes while the pane is open, THE Source_Pane
  SHALL apply the change in place, keeping its text, selection, scroll position and undo history.
  - Must not: rebuild the text view, move the insertion point, or scroll to the top.
  - Example: insertion point at offset 120, zoom changes 1.0 → 1.25 → the insertion point is still at 120 and ⌘Z
    still undoes the last edit.

### Requirement 2: Changes from elsewhere

- [2.1] WHEN the document's text changes outside THE Source_Pane, THE Source_Pane SHALL apply it as one
  replacement of the single range where the old and new texts differ, found by taking the longest common prefix
  and then the longest common suffix that doesn't overlap it, in UTF-16 units (`minimalReplacement(from:to:)`).
  When the texts are equal it SHALL change nothing.
  - Must not: replace the whole text, or more than the differing range.
  - Must not: make any change, undo step or report when the new text equals the pane's text.
  - Example: `Hello world` → `Hello, world`: range {5, 0} in the old text is replaced by range {5, 1} of the new
    (`,`).
  - Example: `aaa` → `aa`: range {2, 1} is replaced by range {2, 0} (the prefix is taken first, so the suffix
    can't overlap it).
  - Example: `abc` → `abc`: no replacement (nil).
  - Example: `` → `x`: {0, 0} by {0, 1}. `x` → ``: {0, 1} by {0, 0}.
  - Example: `a😀b` → `a😁b` (U+1F600 → U+1F601, which share their first UTF-16 unit): {2, 1} by {2, 1}, and the
    pane's text afterwards is exactly `a😁b`.

- [2.2] WHEN THE Source_Pane applies a change from elsewhere, it SHALL keep its selection and scroll position
  wherever the change doesn't touch them, make the change undoable in the pane (1.4), and not report the change
  back to the document as a new edit.
  - Must not: move the insertion point or selection when the change is entirely after it; scroll the pane.
  - Must not: write the text back to the document, which would loop with the rendered pane.
  - Example: text `Hello world, more`, selection {13, 4} (`more`); the change replaces `ello` (1, 4) with `i` →
    text `Hi world, more` and selection {10, 4}, still `more`.
  - Example: the selection is {1, 3} and a change replaces {2, 3} with `XY` → the selection becomes the insertion
    point at 4, just after the replacement.
  - Example: a change at the end of a long document while the pane shows its first screen → the pane still shows
    the same first screen.

- [2.3] WHEN THE Source_Pane applies a change from elsewhere, THE Source_Pane SHALL handle it as it handles its own
  edits in every other way: the colouring is updated (syntax-colouring#3.3), JSON folds follow it
  (json-folding#3.1), and an active search runs again (find-replace).
  - Must not: leave colours, folds or find highlights placed for the old text.
  - Example: a search for `cat` is active with 2 matches, and the rendered pane adds a third `cat` → the source
    pane reports 3 matches.

### Requirement 3: Scroll position as a source line

- [3.1] THE Source_Pane SHALL count a line as starting at offset 0 and just after each line feed (U+000A), so that
  `lineStarts(in:)` lists those offsets in order. A carriage return alone doesn't start a line, and a CR LF pair
  counts once. A text ending in a line feed has an empty last line.
  - Must not: treat U+2028, U+000D alone or U+0085 as line breaks.
  - Example: `a\nbc\n` → [0, 2, 5].
  - Example: `` (empty) → [0].
  - Example: `a\r\nb` → [0, 3]. `a\rb` → [0].

- [3.2] THE Source_Pane SHALL take the line containing a character offset to be the last line whose start is at or
  before it (`line(atCharacter:lineStarts:)`).
  - Must not: return a line past the last one, or a negative line.
  - Example: starts [0, 2, 5]: offset 0 → 0; offset 1 (the line feed) → 0; offset 2 → 1; offset 5 → 2;
    offset 99 → 2.

- [3.3] THE Source_Pane SHALL give its scroll position (`currentLine()`) as a fractional line: the source line
  whose laid-out height (all of its wrapped rows) contains the top edge of the visible text, plus how far that edge
  is through the line's height, from 0 up to 1. WHEN the pane is scrolled to the top (the edge is at or above the
  first line), or the text is empty, the position SHALL be 0.
  - Must not: count wrapped rows as separate lines; return a fraction outside 0 to 1 for the line.
  - Example: lines 0 to 99 each one row tall; scrolled so the top edge is halfway through line 12 → 12.5.
  - Example: line 4 wraps into 4 rows and the top edge is at the start of its third row → 4.5.
  - Example: scrolled to the top, within the 16 pt top inset → 0.

- [3.4] WHEN asked to scroll to a fractional line L (`scroll(toLine:)`), THE Source_Pane SHALL scroll so that the
  point L − ⌊L⌋ of the way through line ⌊L⌋'s height is at the top of the visible area, as far as the text can
  scroll. A line past the last one scrolls to the end; a negative line scrolls to the top; a non-finite value is
  ignored.
  - Must not: scroll past the start or end of the text; move the selection.
  - Must not: report this scrolling to the scroll coordinator (3.5).
  - Example: a long text, `scroll(toLine: 12.5)` → `currentLine()` is then 12.5.
  - Example: `scroll(toLine: 1e9)` → scrolled to the end; `scroll(toLine: -3)` → scrolled to the top;
    `scroll(toLine: .nan)` → no change.
  - Example: `scroll(toLine: 0)` → scrolled to the top (offset 0), the 16 pt top inset showing.
  - Decided: 2026-12-01. Line 0 (and any line before it) scrolls to the very top, so the inset shows, matching
    3.3's reading of the top as 0; fractions above 0 measure from the line's top edge (delta REV-1).
  - Example: a 3-line text in a tall pane, `scroll(toLine: 2)` → stays at the top, since nothing can scroll.

- [3.5] WHEN the user scrolls THE Source_Pane vertically while scrolling is linked, THE Source_Pane SHALL report
  its new position (3.3) to the scroll coordinator as the `.source` pane.
  - Must not: report scrolling while scrolling isn't linked; report its own programmatic scrolling (3.4);
    report a change of size that doesn't move the top of the visible text (such as widening the window).
  - Example: linked, the user scrolls from the top to line 40 → the coordinator receives
    `pane(.source, didScrollTo:)` with a value of about 40.

- [3.6] WHEN THE Source_Pane is created, it SHALL register itself with the window's scroll coordinator as the
  `.source` pane, and with the window's find bar as the `.source` engine. WHEN it gains keyboard focus, it SHALL
  tell the find bar that the `.source` pane is active.
  - Must not: register under `.rendered`, or keep a strong reference that outlives the window.
  - Example: the user clicks into the source pane → the find bar's `paneDidBecomeActive(.source)` is called.

- [3.7] WHEN THE Source_Pane's text changes while the pane doesn't have keyboard focus (for example, the user is
  typing or pressing Undo in the rendered pane), THE Source_Pane SHALL make the rendered pane the scroll leader for
  500 ms (`SourcePaneLayout.renderedLeadAfterOutsideEdit`), so that the source pane's own shifts don't scroll the
  rendered pane.
  - Must not: make the rendered pane lead while the user is typing in the source pane itself.
  - Example: the user types near the end of the document in the rendered pane, and the source pane's scroll
    position shifts as its text grows → the rendered pane doesn't jump.
