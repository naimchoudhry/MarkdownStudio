---
clear: 1.2
spec: json-folding
tier: 3
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [json-folding, source-pane]
evidence: tests/audit/json-folding/
run: "cd units && swift test --filter 'JSONFoldingAudit|SourcePaneAudit'"
setup: none
---

# JSON folding

In a JSON file, each object or array that spans several lines can be collapsed to `{…}` or `[…]`, from a chevron
in a narrow margin beside the text, or all at once from the pane header. Only the display changes: the text, and
so the file, never does. Contract: `units/json-folding/contract/JSONFoldingContract.swift` (entry point
`JSONFoldingEntryPoint`, the view-free model `JSONFoldModelling`, the controller `JSONFoldingControlling`); the
source pane (`SourcePaneDependencies.folding`) attaches it.

Offsets are UTF-16 units. Examples use this text, T1 (offsets in brackets):

```
{                     {[0]
  "a": [              [[9]
    1,                1[15]
    2
  ],                  ][26] ,[27]
  "b": {"c": 1}       {[36] }[43]
}                     }[45]
```

### Requirement 1: Blocks and the margin

- [1.1] THE Source_Pane SHALL offer folding only for files whose syntax language is `json` (`.json`, `.jsonc`,
  `.json5`, `.geojson`): it attaches folding when the file is or becomes JSON, and WHEN the file stops being JSON
  (for example after Save As `.txt`) it SHALL unfold everything and remove the margin.
  - Must not: show the folding margin or the header buttons for any other file, including Markdown and HTML.
  - Example: `data.json` → margin and header buttons shown; saved as `data.txt` → all text visible, no margin, no
    buttons.

- [1.2] THE JSON_Folding SHALL treat as a block each `{` or `[` together with the bracket that closes it, when the
  two are on different lines. Brackets pair by nesting: a closing `}` or `]` closes the most recent unclosed
  opening bracket, whichever kind it is; a closing bracket with nothing open is ignored, and an opening bracket
  never closed forms no block. Brackets inside double-quoted strings (where `\` escapes the next character) are
  ignored. A block's depth is the number of brackets enclosing it (0 at the top level). `blocks` lists them in
  order of their opening brackets.
  - Must not: make a block of brackets on the same line; count a bracket inside a string.
  - Example: T1 → (open 0, close 45, depth 0) and (9, 26, depth 1); `{"c": 1}` is on one line, so it's not a block.
  - Example: `{"s": "{\n[",` + line feed + ` "t": "a\"]"` + line feed + `}` → only (0, 27, 0).
  - Example: `{` + LF + `]` + LF + `}` → (0, 2, 0): the `]` closes the `{`, and the final `}` is ignored.
  - Example: `}` + LF + `{` + LF → no blocks.

- [1.3] THE JSON_Folding SHALL show a 16 pt margin (`JSONFoldingAppearance.marginWidth`) to the left of the text,
  in the text's background colour, with a chevron centred beside each visible line where a block opens: one per
  line, for the first block that opens on it, and only when that block's opening bracket isn't hidden. The chevron
  points down (`chevron.down`) for an open block and right (`chevron.right`) for a folded one, drawn bold at 10 pt
  in the secondary label colour. The pointer over the margin is the arrow.
  - Must not: draw two chevrons on one line, or a chevron for a block hidden inside a fold.
  - Example: T1 → chevrons beside line 0 (for 0–45) and line 1 (for 9–26), both pointing down.
  - Example: `[{` + LF + `"a": 1` + LF + `}]` → one chevron on line 0, for the `[`.

### Requirement 2: Folding and unfolding

- [2.1] WHEN the user clicks in the margin beside a line that has a chevron, THE JSON_Folding SHALL fold that
  line's block, or unfold it if it's folded.
  - Must not: react to clicks beside lines without a chevron.
  - Example: T1, click beside line 1 → (9, 26) folds; click again → it unfolds.

- [2.2] WHILE a block is folded, THE JSON_Folding SHALL show its opening bracket, then `…` in place of the
  character right after it, then its closing bracket and the rest of that line straight after, hiding everything
  in between, line breaks included, so the following lines move up.
  - Must not: hide either bracket, or show any of the hidden characters.
  - Example: T1 with (9, 26) folded → the lines read `{`, `  "a": […],`, `  "b": {"c": 1}`, `}`. The character
    at 10 shows as `…`; 11 to 25 are hidden; 9 and 26 are visible.
  - Example: T1 with (0, 45) folded → the whole text reads `{…}`.

- [2.3] WHEN a fold is inside another fold, THE JSON_Folding SHALL let the outer one decide what's hidden, and
  WHEN the outer one unfolds, the inner one SHALL still be folded.
  - Must not: forget the inner fold, or show it partly while the outer one is folded.
  - Example: T1, fold (9, 26) then (0, 45) → `{…}`; unfold (0, 45) → line 1 reads `  "a": […],` again.

- [2.4] WHEN the user single-clicks the `…` of a folded block, THE JSON_Folding SHALL unfold that block.
  - Must not: unfold on a click beside the `…`, or on a double-click (which selects as usual).
  - Example: T1 with (9, 26) folded, click the `…` → the array is shown in full.

- [2.5] THE JSON file's pane header SHALL have two icon-only buttons, always enabled: Fold All
  (`arrow.down.right.and.arrow.up.left`, help "Collapse every object and array inside the top level") folds every
  block of depth 1 or more, so the top level stays open; Unfold All (`arrow.up.left.and.arrow.down.right`, help
  "Expand every collapsed object and array") unfolds every fold (`JSONFoldingHeaderButtons`).
  - Must not: fold the top-level block with Fold All.
  - Example: T1, Fold All → (9, 26) folded, (0, 45) open; Unfold All → nothing folded.
  - Example: `[` + LF + `  {` + LF + `    "a": [` + LF + `      1` + LF + `    ]` + LF + `  }` + LF + `]`, Fold All →
    the object and the inner array are both folded, and the text reads `[`, `  {…}`, `]`.

- [2.6] WHEN a block folds and the insertion point or the start of the selection is after its opening bracket and
  at or before its closing bracket, THE JSON_Folding SHALL move the selection to an insertion point just after the
  closing bracket. Fold All does this for the first outermost fold only.
  - Must not: leave the insertion point inside hidden text when folding one block; move a selection that starts
    outside the block.
  - Example: T1, insertion point at 15, fold (9, 26) → insertion point at 27.
  - Example: insertion point at 26 (just before `]`) → 27. At 9 (just before `[`) → stays at 9.
  - Example: unfolding never moves the selection.

- [2.7] THE JSON_Folding SHALL never change the text: folding and unfolding add no undo step, don't mark the
  document as edited and aren't saved, and copying or saving includes the hidden text.
  - Must not: replace text with `…`, or lose hidden text on copy or save.
  - Example: T1 with Fold All, select all and copy → the clipboard holds T1 exactly.

### Requirement 3: Editing

- [3.1] WHEN the text is edited, THE JSON_Folding SHALL move each fold that lies wholly after the edited range by
  the change in length, leave each fold wholly before it in place, and unfold each fold the edit touches: one
  whose range from its opening bracket to its closing bracket overlaps the edited range, or where the edit
  inserts at a position from just after the opening bracket up to and including the closing bracket.
  - Must not: keep a fold whose brackets moved without moving it; keep folded a block the user is editing.
  - Example: T1 with (9, 26) folded: inserting `x` at 0 → fold (10, 27); inserting at 9 → fold (10, 27);
    inserting at 27 → fold (9, 26); inserting at 26 (just before `]`) → unfolded; deleting {5, 1} → fold (8, 25).

- [3.2] WHEN the text has been edited, THE JSON_Folding SHALL find the blocks again and drop each fold whose
  brackets no longer form a block, and update the chevrons.
  - Must not: keep a fold over brackets that no longer pair up.
  - Example: `{` + LF + `"a": [` + LF + `1` + LF + `]` + LF + `}` with (7, 11) folded; typing `"` at 1 → the
    fold moves to (8, 12), but the new string swallows the brackets, so it is dropped and all text shows.

### Requirement 4: Find

- [4.1] WHEN find selects a match, THE Source_Pane SHALL first unfold every fold that hides any part of it: a fold
  whose interior (from just after its opening bracket to just before its closing bracket) overlaps the match or
  contains its start. Folds that don't hide it stay folded.
  - Must not: select a match that stays hidden; unfold folds elsewhere.
  - Example: T1 with Fold All, find `1` → the match at 15 is inside (9, 26), which unfolds; `{"c": 1}` was
    never folded.
  - Example: T1 with (9, 26) folded, a match {26, 1} (the `]`) → nothing unfolds.
