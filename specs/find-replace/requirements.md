---
clear: 0.4
spec: find-replace
tier: 2
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [find-replace, source-pane, markdown-editing, html-editing, rendered-pane]
evidence: tests/audit/find-replace/    # in each unit
run: "cd units && swift test --filter 'FindReplaceAudit|SourcePaneAudit|MarkdownEditingAudit|HTMLEditingAudit|RenderedPaneAudit'"
setup: none
---

# Find & Replace

Each document window has one find bar, shown across the top of the window. It searches one pane at a time, the
**target**: the source pane (Markdown, HTML, or the only pane of a text or code file) or the rendered pane. The
find bar's state is `FindControlling` (from `FindReplaceUnit.makeFindController`); the panes implement
`FindEngine`; the source pane matches with `TextMatching` (from `FindReplaceUnit.makeTextMatcher`); the rendered
pages implement `RenderedFindScriptAPI`.

Terms used below: a **match** is a non-empty range of the searched text; the **current match** is the one the find
bar's position ("2 of 5") refers to; **beeps** means the find controller calls the `beep` it was made with (the
system alert sound in the app).

### Requirement 1: Showing and hiding the find bar

- [1.1] WHEN the user chooses Find… (⌘F) or clicks the toolbar's Find button while the find bar is hidden, THE Find_Bar SHALL appear, focus its search field and search the target pane for the query it already holds.
  - Must not: clear the query, replacement or options it had when it was last closed in this window.
  - Must not: hide the replace row if it was showing when the bar was last closed: ⌘F shows the bar as it was left.
  - Example: query "cat" left in the bar, bar closed, ⌘F → the bar shows "cat" again with every "cat" highlighted and "1 of 3".
- [1.2] WHEN the user chooses Find… (⌘F) or clicks the toolbar's Find button while the find bar is showing, THE Find_Bar SHALL close as in 1.4.
  - Must not: leave the bar showing, whether or not the replace row is showing.
  - Example: bar showing with the replace row, ⌘F → bar hidden.
- [1.3] WHEN the user chooses Find and Replace… (⌥⌘F), THE Find_Bar SHALL close as in 1.4 if it is showing with its replace row, and otherwise show with its replace row and focus its search field (searching as in 1.1 if it was hidden).
  - Must not: close a bar that is showing without its replace row.
  - Example: bar hidden, ⌥⌘F → bar and replace row show. Again ⌥⌘F → bar hidden.
  - Example: bar showing without the replace row, ⌥⌘F → the replace row appears and the search field has focus.
- [1.4] WHEN the user clicks Done, presses Escape in the find bar, or chooses Hide Find Bar, THE Find_Bar SHALL hide, give keyboard focus back to the target pane, remove the match highlights from both panes and clear its status message.
  - Must not: change the document's text or selection, other than the selection Find had already made.
  - Must not: forget the query, replacement, options or whether the replace row shows (they are used the next time it shows in this window).
  - Example: searching the rendered pane, Escape → bar hidden, the rendered pane has focus, no yellow highlights remain in either pane.
- [1.5] WHEN the find bar is asked to show while it is already showing (⌘G, ⌥⌘F, or any other request that shows it), THE Find_Bar SHALL focus its search field again.
  - Must not: re-run the search only because it was asked to show.
  - Example: bar showing with focus in the Markdown pane, ⌥⌘F → the replace row shows and the search field has focus.
- [1.6] THE Find_Bar SHALL provide a Find / Replace segmented control at its start that shows or hides the replace row without closing the bar, with the help tag "Show or hide the replace field (⌥⌘F)".
  - Must not: close the bar or change the search.
  - Example: click Replace → replace row shown; click Find → replace row hidden, bar still showing.
- [1.7] THE Document_Window SHALL show a toolbar button titled "Find" with a magnifying-glass symbol and the help tag "Show or hide Find (⌘F)" in every document window, including text and code files.
  - Must not: hide the button for single-pane documents.
  - Example: a `.swift` file's window has the Find button; clicking it twice shows then hides the bar.
- [1.8] THE Find_Bar SHALL keep its state for each document window separately, starting hidden with the replace row hidden, an empty query and replacement, Match Case off, Regular Expression off, Wrap Around on, Contains, and the source pane as target. None of it is stored between launches.
  - Must not: share the query or options between windows or tabs.
  - Example: query "cat" in one tab, ⌘F in another tab → its bar shows an empty search field.

### Requirement 2: Find bar controls

- [2.1] THE Find_Bar SHALL show an options menu at the start of the search field, with the help tag "Search options", holding the toggles Match Case, Regular Expression and Wrap Around, a divider, and the choice Contains / Starts With / Whole Word / Ends With with exactly one chosen.
  - Must not: allow no mode, or two modes, to be chosen.
  - Example: default menu: Match Case unchecked, Regular Expression unchecked, Wrap Around checked, Contains chosen.
- [2.2] WHILE Regular Expression is on, THE Find_Bar SHALL show the options menu's symbol as a filled magnifying glass in a circle ("magnifyingglass.circle.fill"), and a plain magnifying glass ("magnifyingglass") otherwise.
  - Must not: show the same symbol in both states.
  - Example: turn Regular Expression on → the symbol becomes filled.
- [2.3] THE Find_Bar SHALL show, at the end of the search field, the target pane's error in red if the search has one; otherwise, in the secondary colour: nothing when the query is empty, "No matches" when there are none, "i of N" when there is a current match (i counting from 1), and "1 match" or "N matches" when there are matches but no current match.
  - Must not: show a count while an error is reported, or "0 of N".
  - Example: 5 matches, current index 1 → "2 of 5". 1 match, current index 0 → "1 of 1". Query "zzz" with no match → "No matches". Regular expression "(" in the source pane → "Invalid regular expression" in red.
- [2.4] WHILE the query is not empty, THE Find_Bar SHALL show a clear button (an "xmark.circle.fill" symbol labelled "Clear") in the search field, which empties the query.
  - Must not: show the button for an empty query, or clear the replacement or options.
  - Example: query "cat" with 3 matches, click Clear → empty field, no highlights, nothing shown at the end of the field.
- [2.5] THE Find_Bar SHALL show Previous and Next buttons, with the help tags "Find Previous (⇧⌘G)" and "Find Next (⌘G)", disabled while there are no matches.
  - Must not: enable them while the match count is 0 (no matches, empty query or invalid regular expression).
  - Example: "No matches" → both disabled. "1 of 3" → both enabled.
- [2.6] WHILE the document has a rendered pane and its source pane is showing, THE Find_Bar SHALL show a Search In segmented control with two segments, the source pane's name ("Markdown" or "HTML") and "Rendered", with the help tag "Search the <source name> source or the rendered text", selecting the target.
  - Must not: show the control for text and code files, or while the source pane is hidden.
  - Example: an HTML page with both panes → segments "HTML" and "Rendered", help "Search the HTML source or the rendered text".
- [2.7] WHEN the user presses Return in the search field, THE Find_Bar SHALL find the next match (as Find Next); WHEN the user presses Shift-Return there, it SHALL find the previous match (as Find Previous).
  - Must not: insert a line break into the query.
  - Example: "1 of 3", Return → "2 of 3"; Shift-Return → "1 of 3".
- [2.8] WHILE the replace row shows, THE Find_Bar SHALL show a Replace field, a Replace button, a Replace All button and, when there is one, the status message (2.10), and pressing Return in the Replace field SHALL act as the Replace button.
  - Must not: show the status message while the replace row is hidden.
  - Example: replacement "dog", Return in the Replace field → the current match is replaced as in 6.1.
- [2.9] THE Find_Bar SHALL disable the Replace button while there is no current match, and the Replace All button while there are no matches.
  - Must not: enable Replace All for "No matches", or Replace with no current match.
  - Example: "No matches" → both disabled. "1 of 3" → both enabled.
- [2.10] WHILE Regular Expression is on, THE Find_Bar SHALL give the Replace field the help tag "Use $1, $2… to insert captured groups, and $0 for the whole match", and no help tag while it is off.
  - Must not: show the tag for a literal search.
  - Example: Regular Expression off → no help tag on the Replace field.

### Requirement 3: Edit ▸ Find menu

- [3.1] THE Edit_Menu SHALL contain a Find submenu, in place of the standard text-finding items, holding in order: Find… (⌘F), Find and Replace… (⌥⌘F), Find Next (⌘G), Find Previous (⇧⌘G), Use Selection for Find (⌘E), a divider, Replace, Replace All, a divider, Hide Find Bar. `FindReplaceUnit.findMenu` lists these entries.
  - Must not: give Replace, Replace All or Hide Find Bar a shortcut, or leave the system's own Find items in the Edit menu.
  - Example: `findMenu[1]` is `.item(command: .findAndReplace, title: "Find and Replace…", shortcut: FindShortcut(key: "f", modifiers: [.command, .option]))`; `findMenu[5]` is `.divider`.
- [3.2] THE Edit_Menu SHALL keep every Find item enabled, and each SHALL act on the find bar of the document window in front at the moment it is chosen, doing nothing when no document window is in front.
  - Must not: act on a window that isn't in front, or grey out items based on find-bar state (an item that doesn't apply does nothing or beeps, as its clause says).
  - Example: two tabs, the second in front, ⌘F → only the second tab's find bar shows.
- [3.3] WHEN a Find menu command runs, THE Find_Bar SHALL do: Find… → 1.1 / 1.2; Find and Replace… → 1.3; Find Next → 5.1; Find Previous → 5.2; Use Selection for Find → 7.1; Replace → 6.1; Replace All → 6.4; Hide Find Bar → 1.4.
  - Must not: map a command to another command's action.
  - Example: `perform(.hideFindBar)` while showing → hidden; `perform(.find)` while hidden → showing.

### Requirement 4: Searching

- [4.1] WHEN the query changes while the find bar is showing, THE Find_Bar SHALL search the target pane for the new query straight away (search as you type) and show the result.
  - Must not: wait for Return before searching.
  - Example: typing "c", "ca", "cat" in "cat car cot" → "1 of 3", then "1 of 2", then "1 of 1".
- [4.2] WHEN Match Case, Regular Expression or the mode changes, THE Find_Bar SHALL search again with the new options; WHEN Wrap Around changes, it SHALL NOT search again.
  - Must not: keep showing the result for the old options.
  - Example: "Cat cat", query "cat", 2 matches; turn Match Case on → "1 of 1".
- [4.3] WHILE the query is empty or the find bar is hidden, THE Find_Bar SHALL have no search running: no highlights in either pane, a match count of 0 and no error.
  - Must not: leave highlights from an earlier search.
  - Example: query "cat" with 3 highlights, delete the query → no highlights, nothing shown at the end of the field.
- [4.4] WHEN a search runs (4.1, 4.2, 1.1, 8.2), THE Find_Bar SHALL make the current match the first match that starts at or after the insertion point of the target pane, or the first match when none does, and reveal it (10.3, 10.4). In the source pane the insertion point is the start of its selection; in the rendered pane it is the start of the last selection made in the page, or the start of the page when there hasn't been one.
  - Must not: start from the top of the document when the insertion point is further down and a match follows it.
  - Example: source "cat dog cat dog cat" with the insertion point at offset 5, query "cat" → "2 of 3". Insertion point at offset 19 (the end) → "1 of 3".
  - Example: in the source pane, the selection is the current match "ca" at offset 8; typing "t" to make "cat" keeps the match at offset 8 current if "cat" is there.
- [4.5] WHEN a new search starts before an earlier one has reported its result, THE Find_Bar SHALL show only the newer search's result.
  - Must not: show a stale count from an earlier query after the latest one finished.
  - Example: typing "ca" then "cat" quickly → the bar ends showing the result for "cat".
- [4.6] WHEN the query is a regular expression the target pane can't compile, THE Find_Bar SHALL show the pane's error in red (2.3) with no matches and no highlights. The source pane's error is exactly "Invalid regular expression"; the rendered pane's is the page's own message, which starts "Invalid regular expression".
  - Must not: keep the highlights or count of the previous valid query.
  - Example: source pane, "a(" → "Invalid regular expression", Previous/Next disabled. Rendered pane, "a(" → "Invalid regular expression: missing )".
- [4.7] WHEN the Text_Matcher stops the source pane's search for running too long (9.15), THE Find_Bar SHALL show the source pane's error "Search took too long" in red (2.3), with no matches and no highlights.
  - Must not: show "No matches", or keep the highlights or count of the previous query.
  - Example: source pane holding "x", Regular Expression on, query `^+?é` → about 5 seconds later, "Search took too long" in red, Previous/Next disabled.
  - Decided: 2026-12-09. The owner chose to stop a search that runs too long after 5 seconds and say so (MS-3).

### Requirement 5: Moving between matches

- [5.1] WHEN the user chooses Find Next (⌘G, Return, or the Next button) while there are matches, THE Find_Bar SHALL make the following match current, show it in the target pane (10.3, 10.4) and clear the status message; with no current match it SHALL go to the first match.
  - Must not: skip a match or move by more than one.
  - Example: "1 of 3", ⌘G → "2 of 3".
- [5.2] WHEN the user chooses Find Previous (⇧⌘G, Shift-Return, or the Previous button) while there are matches, THE Find_Bar SHALL make the preceding match current, as in 5.1; with no current match it SHALL go to the last match.
  - Must not: move forward.
  - Example: "2 of 3", ⇧⌘G → "1 of 3".
- [5.3] WHEN Find Next passes the last match or Find Previous passes the first, THE Find_Bar SHALL wrap to the first or last match if Wrap Around is on, and otherwise beep and keep the current match.
  - Must not: wrap while Wrap Around is off, or beep while it is on.
  - Example: Wrap Around on, "3 of 3", ⌘G → "1 of 3". Wrap Around off, "3 of 3", ⌘G → beep, still "3 of 3". Wrap Around on, "1 of 3", ⇧⌘G → "3 of 3".
- [5.4] WHEN the user chooses Find Next or Find Previous while the find bar is showing with no matches, THE Find_Bar SHALL beep.
  - Must not: change anything else.
  - Example: "No matches", ⌘G → beep.
- [5.5] WHEN the user chooses Find Next or Find Previous while the find bar is hidden, THE Find_Bar SHALL show as in 1.1 (with the replace row as it was left) and SHALL NOT move to another match.
  - Must not: beep, or move past the match the search starts at.
  - Example: bar hidden with query "cat", insertion point before the second of three "cat"s, ⌘G → the bar shows "2 of 3".

### Requirement 6: Replacing

- [6.1] WHEN the user chooses Replace while there is a current match, THE Find_Bar SHALL have the target pane replace that match with the Replace field's text (expanded as in 9.9 or 9.10 for a regular expression), search again keeping the same match index (the last match if fewer remain), show the result, reveal the current match and clear the status message.
  - Must not: replace any other match, or move the index forward by itself: the next match takes the replaced one's index only because the replaced text no longer matches.
  - Example: source "a-b-a", query "a", "1 of 2", replacement "x" → "x-b-a", "1 of 1" (the "a" at offset 4).
  - Example: query "a", "2 of 2" in "a-a", replacement "x" → "a-x", "1 of 1".
  - Example: query "a", replacement "aa", "a-b" → "aa-b", "1 of 2": the current match is the first "a" of the inserted text.
- [6.2] WHEN the user chooses Replace with no current match, with an empty query, or while the find bar is hidden, THE Find_Bar SHALL beep and change nothing.
  - Must not: edit the document.
  - Example: bar hidden, Edit ▸ Find ▸ Replace → beep, text unchanged.
- [6.3] WHEN the user chooses Replace All while there are matches, THE Find_Bar SHALL have the target pane replace every match (each expanded as in 9.9 or 9.10), then show the pane's new search result and the status message "Replaced 1 match" or "Replaced N matches", N being the number the pane replaced.
  - Must not: say "Replaced 1 matches", or count matches it skipped (11.4, 11.6).
  - Example: "cat cat cat", query "cat", replacement "dog" → "dog dog dog", status "Replaced 3 matches", "No matches".
  - Example: a non-editable HTML page (scripts running) with 2 matches → status "Replaced 0 matches", text unchanged.
- [6.4] WHEN the user chooses Replace All with no matches, with an empty query, or while the find bar is hidden, THE Find_Bar SHALL beep and change nothing.
  - Must not: show a status message.
  - Example: "No matches", Replace All → beep.
- [6.5] WHEN a replacement is made in the source pane, THE Source_Pane SHALL make it one undoable edit: one Undo for each Replace, and one Undo for a whole Replace All.
  - Must not: need one Undo per match after Replace All, or move the scroll position for a Replace All.
  - Example: Replace All of 40 matches, ⌘Z once → all 40 restored.
- [6.6] THE Find_Bar SHALL clear the status message whenever a search starts, the current match moves, a Replace is made, or the bar closes.
  - Must not: keep showing "Replaced N matches" after the query changes.
  - Example: "Replaced 3 matches", type in the search field → the status disappears.
- [6.7] WHEN the Text_Matcher stops a Replace or Replace All in the source pane for running too long (9.15), THE Source_Pane SHALL leave the text unchanged, and THE Find_Bar SHALL show "Search took too long" in red (2.3) with no matches.
  - Must not: replace some of the matches, or show a "Replaced N matches" status.
  - Example: a source pane whose `TextMatching` throws `.tooSlow` from `replacingAll` → after Replace All the text is as it was, the error is "Search took too long" and there is no status message.
  - Decided: 2026-12-09. Replace and Replace All match again in the Text_Matcher, so one can be stopped there even after the search before it finished (MS-3). A search that is stopped after a replacement is 4.7's: the text has changed, and Replace All's status still shows (6.3).

### Requirement 7: Use Selection for Find

- [7.1] WHEN the user chooses Use Selection for Find (⌘E) and the target pane has selected text, THE Find_Bar SHALL show (if hidden) and make that text the query, which searches as in 4.1 when it differs from the query already there.
  - Must not: move keyboard focus to the search field while the bar was already showing, or change the replace row. (A bar that appears takes focus in its search field, as in 1.1.)
  - Example: "dog" selected in the source pane, bar showing with query "cat", ⌘E → the query becomes "dog" with its matches, focus still in the source pane.
- [7.2] WHEN the user chooses Use Selection for Find and the target pane has no selected text, THE Find_Bar SHALL beep and change nothing.
  - Must not: empty the query.
  - Example: insertion point only, ⌘E → beep.
- [7.3] WHEN the selected text equals the query the bar already holds and the bar was hidden, THE Find_Bar SHALL show without searching (today's behaviour), so no matches are highlighted until the query or an option changes.
  - Must not: change the query.
  - Example: query "dog" left in a closed bar, "dog" selected, ⌘E → bar showing "dog", no highlights. (See the adopt delta's open questions.)

### Requirement 8: Which pane is searched

- [8.1] WHEN a pane gains keyboard focus, THE Find_Bar SHALL make it the target: the source pane when its text view becomes first responder, the rendered pane when its page reports that it gained focus.
  - Must not: change the target when focus moves to the find bar's own fields.
  - Example: searching the source pane, click in the rendered pane → the Search In control shows Rendered and the rendered pane's matches are highlighted.
- [8.2] WHEN the target changes (8.1, the Search In control, 8.4), THE Find_Bar SHALL end the search in the old pane, removing its highlights, and search the new pane as in 4.4.
  - Must not: leave highlights in the pane no longer searched, or show the old pane's count.
  - Example: 3 matches highlighted in the Markdown pane, choose Rendered → no highlights in the Markdown pane, the rendered pane's matches highlighted.
- [8.3] WHILE a document has no rendered pane (a text or code file), THE Document_Window SHALL keep the find bar's target at the source pane.
  - Must not: target a rendered pane that doesn't exist.
  - Example: a `.json` file, ⌘F, type "id" → the JSON text is searched.
- [8.4] WHEN the source pane of a two-pane document is hidden, THE Document_Window SHALL make the rendered pane the target and give it keyboard focus; WHEN the source pane is shown again, the target SHALL stay as it is until a pane gains focus.
  - Must not: keep searching a hidden pane.
  - Example: target Markdown, hide the Markdown pane (⌃⌘M) → target Rendered; show it again → still Rendered until the user clicks in the Markdown pane.
- [8.5] WHEN a pane reports a new result after its content changed (12.1, 12.2), THE Find_Bar SHALL show it only if that pane is the target and the bar is showing.
  - Must not: show a count from the pane that isn't searched.
  - Example: target Rendered, typing in the Markdown pane → the bar's count is unchanged by the Markdown pane.

### Requirement 9: Matching rules

These rules apply to both panes; the source pane's are implemented by `TextMatching` (subject Text_Matcher) and the
rendered pages' by `findSearch` (subject Rendered_Page). Ranges in `TextMatching` are UTF-16 offsets.

- [9.1] WHILE Regular Expression is off, THE Text_Matcher and THE Rendered_Page SHALL match the query as literal text, every character standing for itself.
  - Must not: treat `.`, `*`, `(`, `\`, `$` or any other character as pattern syntax.
  - Example: query "a.b" in "a.b axb" → one match, range {0, 3}.
- [9.2] WHILE Match Case is off, THE Text_Matcher and THE Rendered_Page SHALL match regardless of letter case (Unicode case-insensitively); WHILE it is on, only the exact case.
  - Must not: ignore case with Match Case on.
  - Example: "cat CAT Cat", query "Cat": Match Case off → 3 matches; on → 1 match at {8, 3}.
- [9.3] THE Text_Matcher and THE Rendered_Page SHALL treat letters (of any script), numbers (of any script) and the underscore as word characters, and SHALL report a match in mode Starts With only if no word character immediately precedes it, in Ends With only if none immediately follows it, in Whole Word only if both hold, and in Contains anywhere. The mode applies around the whole query, literal or regular expression.
  - Must not: treat `_` or a digit as a word boundary, or accented letters as non-letters.
  - Example: "cat concat catalog", query "cat": Contains → offsets 0, 7, 11; Starts With → 0, 11; Ends With → 0, 7; Whole Word → 0.
  - Example: "Café cafés _café café2 (café)", query "café", Whole Word, Match Case off → offsets 0 and 24.
- [9.4] THE Text_Matcher and THE Rendered_Page SHALL never report an empty match, and SHALL report matches without overlap, scanning from the start of the text.
  - Must not: count zero-length matches of patterns like `a*`, or count overlapping matches.
  - Example: regular expression `a*` in "baa" → one match {1, 2}. `x?` in "abc" → "No matches". Query "aa" in "aaaa" → offsets 0 and 2.
- [9.5] SUPERSEDED by 9.13 on 2026-12-02 (delta REV-2)
- [9.6] WHILE Regular Expression is on, THE Text_Matcher SHALL use ICU regular-expression syntax (as `NSRegularExpression`), and THE Rendered_Page SHALL use JavaScript syntax with the Unicode flag, so a pattern valid in one pane may be invalid in the other.
  - Must not: report a pattern valid in the pane's own syntax as invalid.
  - Example: `a\_b` in "a_b" → 1 match in the source pane; in the rendered pane → "Invalid regular expression: invalid escaped character for Unicode pattern". `(?i)A` in "a_b a" → 2 matches in the source pane; invalid in the rendered pane.
- [9.7] WHILE Regular Expression is off, THE Text_Matcher and THE Rendered_Page SHALL insert the Replace field's text exactly as typed.
  - Must not: expand `$1`, `$&`, `$$` or `\` in a literal replacement.
  - Example: query "cat", replacement "$1 \\n $$" → each "cat" becomes "$1 \\n $$" (a backslash before the n, as typed).
- [9.8] WHILE Regular Expression is on, THE Text_Matcher SHALL expand the replacement for the source pane by these rules: `$` followed by digits reads as many digits as the number of capture groups has (one digit with fewer than 10 groups) and inserts that group's text, `$0` being the whole match; a group that doesn't exist or didn't take part inserts nothing; `$&` inserts the whole match; `\` makes the next character literal and is removed (a `\` at the end is dropped); any other `$` is literal.
  - Must not: insert `$n` literally for a missing group, or keep a backslash.
  - Example: pattern `(a)(b)` on "ab": `$2$1` → "ba"; `$12` → "a2"; `$3` → ""; `$&!` → "ab!"; `$$` → "$$"; `$x` → "$x"; `\$1\\` → "$1\"; `a\nb` (backslash, n) → "anb".
  - Example: pattern `(a)|(b)` on "b": `[$1][$2]` → "[][b]". Pattern `a` on "a": `$01` → "a1".
- [9.9] WHILE Regular Expression is on, THE Rendered_Page SHALL expand the replacement by these rules: `$$` inserts `$`; `$&` inserts the whole match; `$` followed by one or more digits reads all of them as one group number and inserts that group's text, `$0` being the whole match, or nothing when the group doesn't exist or didn't take part; a backslash is literal; any other `$` is literal.
  - Must not: read only some of the digits, or remove backslashes.
  - Example: pattern `(a)(b)` on "ab": `$2$1` → "ba"; `$12` → ""; `$3` → ""; `$&!` → "ab!"; `$$` → "$"; `$x` → "$x"; `\n` (backslash, n) → "\n" unchanged; `$01` → "a".
- [9.10] THE Text_Matcher SHALL apply these rules through `TextMatching`: `matches(of:in:)` returns the matches' UTF-16 ranges in order; `replacementText(forMatchAt:in:search:replacement:)` returns the text replacing the match at that range; `replacingAll(of:in:with:)` returns the text with every match replaced and the number replaced (the number of matches).
  - Must not: count in characters or bytes instead of UTF-16 units, or replace a match twice.
  - Example: "😀 cat", query "cat" → [{3, 3}]. `replacingAll` of "cat" with "dog" in "cat cat" → ("dog dog", 2).
- [9.11] WHEN the query is an invalid regular expression, THE Text_Matcher SHALL throw `FindError.invalidPattern` from each `TextMatching` function.
  - Must not: return an empty result instead of throwing, or crash.
  - Example: `matches(of: FindSearch(query: "(", isRegex: true, matchCase: false, mode: .contains), in: "a")` throws `.invalidPattern`.
- [9.12] WHILE Regular Expression is off, THE Text_Matcher SHALL never throw, whatever characters the query holds.
  - Must not: fail on a query of pattern syntax such as "(" or "[".
  - Example: literal query "(" in "f(x)" → [{1, 1}].
- [9.13] WHILE Regular Expression is on, THE Text_Matcher and THE Rendered_Page SHALL match with line anchors (the multi-line option): `^` matches at the start of the searched text and just after every line break, and `$` at its end and just before every line break. Line breaks are those the pane's syntax (9.6) recognises in multi-line mode; a line feed is one in both panes, and in the rendered pane so is the "\n" between blocks (11.1). `.` still doesn't match a line break. Whether `^` also matches at the very end of a text that ends with a line break follows the pane's syntax too: the Text_Matcher (ICU) doesn't; the Rendered_Page (JavaScript) may.
  - Must not: match `^` and `$` only at the start and end of the whole searched text; let `.` match a line break.
  - Example: `^b` in "a\nb" → 1 match {2, 1}. `a$` in "a\nb" → 1 match {0, 1}. `a.b` in "a\nb" → "No matches".
  - Example: source pane, `^#{3} ` in "# A\n### B\n### C" → 2 matches, {4, 4} and {10, 4}; ` +$` replaced with "" by Replace All in "a  \nb \n" → "a\nb\n", "Replaced 2 matches".
  - Example: rendered pane, two paragraphs "a" and "b" → `^b` 1 match, `a$` 1 match, `^a$` 1 match.
  - Example: Text_Matcher, `b\n^` in "ab\n" → "No matches"; `^.*` in "a\n" → 1 match {0, 1} (the end of a text that
    ends with a line break isn't the start of another line, as ICU decides).
  - Decided: 2026-12-02. `^` and `$` are line anchors in both panes, as the guide promises (`^#{3} `, `\s+$`); they used to match only at the ends of the whole text (delta REV-2).
- [9.14] WHILE Regular Expression is on, WHEN `replacementText(forMatchAt:in:search:replacement:)` is given a range inside which the pattern finds no match (seeing the text around the range for lookarounds and anchors, as when the matches were found), THE Text_Matcher SHALL return the Replace field's text exactly as typed, with no `$` or `\` expanded.
  - Must not: throw, return an empty text, or expand the replacement against a match outside the range.
  - Example: pattern `(a)`, text "xyz", range {0, 1}, replacement `[$1]\n` (backslash, n) → `[$1]\n`, unchanged.
  - Example: pattern `(c)at`, text "cat dog", replacement `<$1>`: range {4, 3} → `<$1>`; range {0, 3} → `<c>` (9.8).
  - Decided: 2026-12-02. Adopted from the rebuild (backward-check flag): with no match to expand against, the replacement is used as typed. The source pane searches again after every change (12.1), so the ranges it passes normally hold a match (delta REV-2).
- [9.15] WHILE Regular Expression is on, WHEN a `TextMatching` function has been matching for 5 seconds without finishing, THE Text_Matcher SHALL stop and throw `FindError.tooSlow`.
  - Must not: go on matching much past 5 seconds, or return the matches, replacement or text found before it stopped.
  - Example: `matches(of: FindSearch(query: "^+?é", isRegex: true, matchCase: false, mode: .contains), in: "x")` throws `.tooSlow` after about 5 seconds; ICU on its own never finishes this match.
  - Example: `(a+)+b` over 40 "a"s → `.tooSlow`. `abc` over a text of a million characters → its matches, well inside the limit.
  - Decided: 2026-12-09. ICU (`NSRegularExpression`) can go on matching for ever, and the source pane searches on the main thread as you type, so one such pattern froze the app; the owner chose a 5-second limit (MS-3). With Regular Expression off nothing can run away, and 9.12 still holds.

### Requirement 10: Highlights and revealing matches

- [10.1] WHILE a search has matches, THE Source_Pane and THE Rendered_Pane SHALL highlight every match in pale yellow and the current match in strong yellow: in the source pane the system yellow at 35% opacity and solid system yellow; in the rendered pages the CSS highlights `find` (rgba(255, 200, 0, 0.35)) and `find-current` (#FFC800, with text colour #1F2328).
  - Must not: change the document's text or markup to draw highlights, or show the current match in the pale colour.
  - Example: 3 matches, "2 of 3" → two pale highlights and one strong one on the second match.
- [10.2] WHEN the current match changes, THE Source_Pane and THE Rendered_Pane SHALL move the strong highlight to the new current match.
  - Must not: leave two strong highlights.
  - Example: "1 of 3", ⌘G → the strong highlight moves to the second match.
- [10.3] WHEN a search runs, Find Next or Find Previous moves, or a Replace is made, in the source pane, THE Source_Pane SHALL select the current match, scroll it into view, briefly indicate it, and first unfold any JSON fold that hides part of it.
  - Must not: reveal a match when only the content changed (12.1) or after Replace All.
  - Example: a JSON file with the "items" array folded, search "price" whose first match is inside it → the fold opens and the match is selected.
- [10.4] WHEN a search runs, Find Next or Find Previous moves, or a Replace is made, in the rendered pane, THE Rendered_Page SHALL scroll the page, if the current match lies less than 40 points from the top or bottom of the view or outside it, so that the match's top is one third of the way down the view; a Markdown page SHALL first open any folded outline section that hides it.
  - Must not: scroll when the match is already comfortably in view, or select the match in the page.
  - Example: a Markdown document with "Title 1 Only" outline, search a word in a hidden paragraph → its section opens and the word is scrolled to a third of the way down.
- [10.5] WHEN a search ends (empty query, bar closed, target changed), THE Source_Pane and THE Rendered_Pane SHALL remove all its highlights.
  - Must not: leave pale or strong highlights.
  - Example: Done → no highlights in either pane.

### Requirement 11: The rendered pane

- [11.1] THE Rendered_Page SHALL search the text as displayed, with a line break between blocks: the text of the page in document order, with "\n" added before each block element (P, DIV, LI, H1–H6, PRE, BLOCKQUOTE, TD, TH, TR, TABLE, UL, OL, HR, BR, DT, DD, FIGCAPTION, SUMMARY; for HTML pages also SECTION, ARTICLE, HEADER, FOOTER, NAV, MAIN) unless the text so far is empty or already ends with one. Inline formatting doesn't separate text.
  - Must not: match a literal query across two blocks, or fail to match across a formatting boundary.
  - Example: Markdown "some **bold** text" → query "bold text" matches. Two paragraphs "end" and "start" → query "end start" → "No matches"; regular expression `end\nstart` → 1 match.
- [11.2] THE Rendered_Page of a Markdown document SHALL search the whole rendered document, including text in folded outline sections and in embedded HTML blocks.
  - Must not: skip folded sections.
  - Example: an embedded `<div>Hello</div>` block, query "Hello" → 1 match.
- [11.3] THE Rendered_Page of an HTML document SHALL search the page's body, skipping the text of `script`, `style`, `template` and `noscript` elements.
  - Must not: match code inside a `<script>` or CSS inside a `<style>`.
  - Example: `<body><p>color</p><style>p{color:red}</style></body>`, query "color" → 1 match.
- [11.4] WHEN a Replace or Replace All in a Markdown document's rendered pane reaches a match inside an embedded HTML block, THE Rendered_Page SHALL leave that match unchanged: Replace leaves the text and the current index as they were, and Replace All skips it and doesn't count it.
  - Must not: edit an embedded HTML block from the rendered pane.
  - Example: "Hello" in a paragraph and in an embedded `<div>Hello</div>`, Replace All with "Bye" → the paragraph says "Bye", the block still says "Hello", status "Replaced 1 match".
- [11.5] WHEN the rendered pane replaces a match, THE Rendered_Page SHALL put the replacement in its place as plain text (removing it when empty), and the edit SHALL reach the source and the document straight away: a Markdown page sends its regenerated Markdown, an HTML page rewrites the source of only the element that changed.
  - Must not: wait for typing to pause before the source updates, or keep inline formatting that lay inside the replaced text.
  - Example: Markdown "a **cat**", rendered pane, query "cat", Replace with "dog" → the source becomes "a **dog**".
- [11.6] WHILE the rendered page can't be edited (an HTML page running its own scripts), THE Rendered_Page SHALL make no replacement: Replace returns the result unchanged and Replace All reports 0 replaced.
  - Must not: change the page or the source.
  - Example: scripts on, 2 matches, Replace All → status "Replaced 0 matches".
- [11.7] WHEN Replace All finishes, THE Rendered_Page SHALL make the first remaining match current (index 0), while THE Source_Pane SHALL make current the first remaining match at or after its insertion point (4.4).
  - Must not: report a current index beyond the remaining matches.
  - Example: rendered pane, "a b a" with the last selection at the end of the page, query "a", Replace All with "aa" → "aa b aa", "1 of 4".
  - Example: source pane, the same text with the insertion point at offset 3 after the edit, Replace All with "aa" → "aa b aa", the current match is the first starting at or after offset 3.
- [11.8] THE Rendered_Page SHALL provide `RenderedFindScriptAPI`: `findSearch(search)` runs a search (null or an empty query ends it), `findSelect(index)` makes a match current (an index out of range changes nothing), `findReplace(index, replacement)`, `findReplaceAll(replacement)` and `selectedText()`; each find function returns a `FindResult` JSON string, `count` 0 and `current` -1 when there is no search, `error` set when the pattern is invalid and `replaced` set by `findReplaceAll`.
  - Must not: return anything other than a JSON `FindResult` from the find functions.
  - Example: `findSearch(null)` → `{"count":0,"current":-1}`. `findSearch({query:"(",isRegex:true,matchCase:false,mode:"contains"})` → count 0, current -1, error set.

### Requirement 12: Content changes

- [12.1] WHEN the source pane's text changes while it has an active search (typing, Undo, edits arriving from the rendered pane), THE Source_Pane SHALL search again at once, keeping the current match index (or the last match if fewer remain), and report the new result to the find bar, without moving the selection or scrolling.
  - Must not: jump to another part of the document, or reset the position to "1 of N".
  - Example: "3 of 5", the user deletes the first match by typing → "3 of 4".
- [12.2] WHEN the rendered page's content changes while it has an active search, THE Rendered_Page SHALL search again keeping the current match index (or the last match if fewer remain) and post the result as the `find` message: 150 ms after typing in the page pauses, or at once when the page shows new source.
  - Must not: search on every keystroke while typing continues, or post when the pattern no longer compiles.
  - Example: "2 of 3" in the rendered pane, the user types "cat" in the Markdown pane → the rendered page updates and posts `{"count":4,"current":1}`.
