---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 2
emergency: false
---

**Why:** adopting the source pane as it behaves in release 1.7 (`SourceEditorView.swift`), so it can be rebuilt
under CLEAR. The clauses describe today's behaviour, including the points below.

**Expected radius:** source-pane (new contract `SourcePaneContract.swift`). Consumers: `app/` (composes the pane
for every window), and through the seams `FindEngine` (find-replace) and `LineScrollable` (linked-scrolling). The
pane imports the contracts of find-replace, linked-scrolling, syntax-colouring and json-folding only.

**Open questions:**

1. **Minimal replacement works in UTF-16 units (2.1).** When two texts differ inside a surrogate pair (`😀` →
   `😁`), the replaced range is half a character. The resulting text is right, but the undo step and the
   insertion point after it can sit between the two halves of a character. Should the range widen to whole
   characters (or grapheme clusters)? The contract returns ranges, not a replacement `String`, because a Swift
   `String` can't hold half a surrogate pair.
2. **Selection overlapping an outside change (2.2).** A selection that overlaps the changed range collapses to an
   insertion point after the replacement (AppKit's behaviour). Acceptable, or should the selection be kept where
   possible?
3. **The rendered pane leads after any unfocused change (3.7)**, even in single-pane files that have no rendered
   pane and even while scrolling isn't linked, for example after Replace All from the find bar (whose field has
   focus) or Revert. Harmless today, since the coordinator ignores it, but the rule is broader than its purpose.
4. **Only line feeds end lines (3.1).** A file with classic Mac line endings (CR only) is one line for linked
   scrolling. Markdown and HTML files rarely use them; worth deciding whether CR should count.
5. **Undo across panes (1.4).** Undo in the source pane relies on the window's undo manager; how it interleaves
   with undo in the rendered pane (a web view) isn't specified here.
6. **Fonts and insets don't depend on the document format**: code files and Markdown share the 13 pt font and the
   12/16 pt insets. Stated as is.
