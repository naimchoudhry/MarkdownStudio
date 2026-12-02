---
clear: 1.2
spec: linked-scrolling
tier: 3
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [linked-scrolling, source-pane, markdown-editing, html-editing, rendered-pane]
evidence: tests/audit/linked-scrolling/    # in each unit
run: "cd units && swift test --filter 'LinkedScrollingAudit|SourcePaneAudit|MarkdownEditingAudit|HTMLEditingAudit|RenderedPaneAudit'"
setup: none
---

# Linked Scrolling

A two-pane document (Markdown or HTML) can keep its source pane and rendered pane scrolled to the same place. A
position is a **fractional source line**: 12.5 is halfway through line 12, lines counting from 0. Each window has
one controller (`LinkedScrollingControlling`, from `LinkedScrollingUnit.makeController`); the panes are
`LineScrollable` and report to it through `ScrollCoordinating`; the rendered pages implement
`RenderedScrollScriptAPI`.

The **leader** is the pane whose scrolling the other pane follows. "For 300 ms" and similar windows are measured
on the clock the controller was made with.

### Requirement 1: Controls

- [1.1] WHILE the document has a rendered pane, THE Document_Window SHALL show in its toolbar a Link Scrolling control group: a toggle button labelled "Link Scrolling" (symbol "arrow.up.and.down.text.horizontal"), highlighted while linked, followed by a Scrolling Options menu (symbol "chevron.down", no menu indicator, help tag "Choose which pane to align to").
  - Must not: show the control for text and code files.
  - Example: a Markdown file shows the control; a `.py` file doesn't.
- [1.2] THE Link_Scrolling_Control SHALL give its toggle the help tag "Scrolling is linked (⌥⌘L). Click to scroll the panes independently." while linked, and "Scrolling is independent (⌥⌘L). Click to link and align to the <anchor> pane." while not, where <anchor> is the source pane's name ("Markdown" or "HTML") or "Rendered".
  - Must not: show the linked text while unlinked.
  - Example: HTML page, unlinked, anchor rendered → "Scrolling is independent (⌥⌘L). Click to link and align to the Rendered pane."
- [1.3] THE Link_Scrolling_Control SHALL list in its options menu a "When Linking, Align To" choice of "<source name> Pane" and "Rendered Pane" with the current anchor checked, a divider, then "Align Rendered to <source name> Now" and "Align <source name> to Rendered Now".
  - Must not: name the source pane "Markdown" for an HTML page.
  - Example: Markdown document → "Markdown Pane", "Rendered Pane", "Align Rendered to Markdown Now", "Align Markdown to Rendered Now".
- [1.4] THE View_Menu SHALL contain, in order, "Toggle Linked Scrolling" (⌥⌘L), "Align Rendered to <source name>" and "Align <source name> to Rendered" (no shortcuts), named for the document in front ("Markdown" when there is none), acting on the window in front. `LinkedScrollingUnit.viewMenuItems(sourceName:)` lists them.
  - Must not: add "Now" to the View menu titles (the toolbar menu has it).
  - Example: `viewMenuItems(sourceName: "HTML")` → toggleLinking "Toggle Linked Scrolling" key "l"; alignRenderedToSource "Align Rendered to HTML" nil; alignSourceToRendered "Align HTML to Rendered" nil.
- [1.5] WHILE the document in front has no rendered pane, THE View_Menu SHALL keep the linked-scrolling items: Toggle Linked Scrolling changes the setting for every window (2.1, 2.4) and the Align items do nothing.
  - Must not: scroll anything in the window in front, or fail.
  - Example: a `.txt` file in front, ⌥⌘L → nothing visible; a Markdown file opened afterwards starts linked.
  - Example: a `.txt` file in front and an unlinked Markdown window open behind it, ⌥⌘L → the Markdown window is linked and aligns once (3.1).
  - Decided: 2026-12-02. The toggle changes the one app-wide setting (2.4), so open two-pane windows follow it too (delta REV-2).

### Requirement 2: Stored settings

- [2.1] THE Linked_Scrolling controller SHALL read whether scrolling is linked from the user default "ScrollSyncLinked" (Bool, missing means off) when it is made, and SHALL write it there on every change.
  - Must not: use another key, or default to linked.
  - Example: no stored value → unlinked. Toggle on → "ScrollSyncLinked" is true.
- [2.2] THE Linked_Scrolling controller SHALL read the anchor from the user default "ScrollSyncAnchor" when it is made and write it there on every change, storing the source pane as "markdown" (for HTML pages too) and the rendered pane as "rendered"; a missing or unrecognised value means the source pane.
  - Must not: store "source", or fail on an unknown value.
  - Example: stored "rendered" → anchor `.rendered`. Stored "html" → `.source`. Choose "HTML Pane" → stored "markdown".
- [2.3] SUPERSEDED by 2.4 and 2.5 on 2026-12-02 (delta REV-2)
- [2.4] THE Linked_Scrolling setting (linked or not) SHALL be one for the whole app: WHEN linking is turned on or off in any window (its toolbar toggle, ⌥⌘L or the View menu, including in a window with no rendered pane, 1.5), every open window's controller made from the same user defaults SHALL report the new `isLinked` at once (before `setLinked` or `toggleLinked` returns) and show it in its toolbar control, windows opened later SHALL start with it, and it SHALL be remembered across launches (2.1).
  - Must not: leave an open window with the old setting, or wait for that window to be reopened, clicked or brought to the front.
  - Must not: keep a closed window's controller alive, or fail, because of the shared setting.
  - Example: windows A and B open unlinked; link A → B is linked too; a new window C opens linked.
  - Example: A, B and C linked; ⌥⌘L in B → A, B and C are all unlinked; "ScrollSyncLinked" is false.
  - Example: controllers A and B made from the same defaults; `A.setLinked(true)` → `B.isLinked` is true as soon as the call returns; `B.toggleLinked()` → `A.isLinked` false.
  - Example: a `.txt` window in front and a Markdown window behind it, both unlinked; ⌥⌘L → the Markdown window is linked.
  - Example: link, close window A, then unlink in B → no failure; B and new windows are unlinked.
  - Example: link, quit and relaunch → every window opens linked.
  - Decided: 2026-12-02. The guide says the choice "is remembered for all documents"; every window now follows it, replacing 1.7's per-window state (delta REV-2).
- [2.5] THE Linked_Scrolling controller of each window SHALL keep its own anchor once made: a change of anchor in one window is stored for windows opened later (2.2) but doesn't change windows already open.
  - Must not: crash or misbehave when two windows' anchors disagree.
  - Example: windows A and B open anchored to the source pane; choose "Rendered Pane" in A → B stays anchored to the source pane; a new window C opens anchored to the rendered pane.
  - Decided: 2026-12-02. Only the linked setting became app-wide (2.4); the anchor keeps the per-window rule of 2.3 (delta REV-2).

### Requirement 3: Turning linking on and aligning once

- [3.1] WHEN linking is turned on (from off), in this window or in another (2.4), THE Linked_Scrolling controller SHALL align once: scroll the pane that isn't its own anchor to its anchor pane's current line (3.3). Each window aligns to its own anchor, and `settle()` on a controller waits for that controller's alignment.
  - Must not: align when linking is turned off, or when it was already on.
  - Example: anchor source, source pane at line 40, rendered pane at line 3, turn linking on → the rendered pane scrolls to line 40.
  - Example: windows A (anchor source, source pane at line 40, rendered at 3) and B (anchor rendered, rendered pane at line 90, source at 0), both unlinked; link in A → A's rendered pane scrolls to line 40 and B's source pane to line 90.
  - Example: A and B both linked; ⌥⌘L in A, then again → both are unlinked, then linked, and each aligns once, when linked again.
  - Decided: 2026-12-02. With one setting for all windows (2.4), every window that becomes linked aligns, as if linked in that window (delta REV-2).
- [3.2] WHEN the anchor changes, THE Linked_Scrolling controller SHALL store it (2.2) without scrolling either pane.
  - Must not: align on an anchor change.
  - Example: linked, choose "Rendered Pane" → nothing scrolls.
- [3.3] WHEN Align Rendered to <source> or Align <source> to Rendered is chosen (toolbar or View menu), THE Linked_Scrolling controller SHALL read the chosen pane's current line and scroll the other pane to it once, whether or not scrolling is linked, and SHALL make the chosen pane the leader for 300 ms (keeping a longer hold already in place for that pane).
  - Must not: do anything unless both panes exist, or take the follower's resulting scroll report for the user's (4.2).
  - Example: unlinked, rendered pane at line 120.5, Align Markdown to Rendered Now → the source pane scrolls to line 120.5; linking stays off.

### Requirement 4: Following while linked

- [4.1] WHILE linked, WHEN the user scrolls one pane, THE Linked_Scrolling controller SHALL scroll the other pane to the same fractional source line.
  - Must not: scroll the other pane while unlinked.
  - Example: linked, the source pane reports line 57.25 → the rendered pane is asked to scroll to 57.25.
- [4.2] WHEN a pane reports scrolling, THE Linked_Scrolling controller SHALL ignore the report if the other pane is the leader and less than 300 ms have passed since it last led; otherwise it SHALL make the reporting pane the leader until 300 ms after this report and scroll the other pane (4.1).
  - Must not: let the follower's echo of a programmatic scroll scroll the leader back.
  - Example: source reports at t=0 (rendered follows); rendered reports at t=120 ms → ignored; source reports at t=200 ms → followed, the window now ends at 500 ms; rendered reports at t=520 ms → followed and becomes the leader.
- [4.3] WHILE a trackpad pinch is zooming the window (`isPinching` true), THE Linked_Scrolling controller SHALL ignore scroll reports from both panes, without changing the leader.
  - Must not: scroll a pane because of magnification during a pinch.
  - Example: linked, pinching, source reports line 10 → nothing scrolls.
- [4.4] WHEN `hold(leader:for:)` is called, THE Linked_Scrolling controller SHALL make that pane the leader until the given time from now; if it was already the leader, until the later of that time and its current end.
  - Must not: shorten a longer hold already in place for the same pane.
  - Example: rendered leads until t=1000 ms; at t=100 ms hold rendered for 500 ms → still until 1000 ms. Hold source for 500 ms at t=100 ms → source leads until 600 ms.
- [4.5] WHEN the source pane's text changes while the source pane doesn't have keyboard focus (edits made in the rendered pane, including Undo there), THE Source_Pane SHALL hold the rendered pane as leader for 500 ms, so that the source pane's shifting position doesn't scroll the rendered pane.
  - Must not: hold when the user is typing in the source pane itself.
  - Example: linked, typing in the rendered pane near the end of the document → the rendered pane doesn't jump.

### Requirement 5: A source pane shown again

- [5.1] WHEN a source pane registers while a rendered pane is already registered (the source pane was hidden and is shown again), THE Linked_Scrolling controller SHALL make the rendered pane the leader for 1 s.
  - Must not: let the new source pane, which starts at the top, scroll the rendered pane to the top.
  - Example: linked, rendered at line 300, show the Markdown pane → the rendered pane stays at line 300.
- [5.2] WHEN the source pane of a two-pane document is shown again, THE Document_Window SHALL align the source pane to the rendered pane once it has been laid out (about 150 ms later, and again about 550 ms later), whether or not scrolling is linked.
  - Must not: leave the re-shown source pane at the top of the document.
  - Example: unlinked, rendered pane at line 80, ⌃⌘M twice → the Markdown pane comes back showing line 80.

### Requirement 6: Re-rendering

- [6.1] WHILE linked, WHEN the rendered pane re-renders to show a source change while it doesn't have keyboard focus (typing in the source pane, Revert), THE Linked_Scrolling controller SHALL align the rendered pane to the source pane (3.3), unless the rendered pane is the leader and its time as leader hasn't ended (4.2, 4.4, 5.1).
  - Must not: align while unlinked, or pull the rendered pane away while it leads.
  - Example: linked, typing a new paragraph near line 200 of the source → the rendered pane stays at line 200.
- [6.2] WHEN the rendered pane re-renders to show a source change while it has keyboard focus (typing or Undo there), THE Rendered_Pane SHALL keep its own scroll position and SHALL NOT ask for alignment.
  - Must not: jump while the user types in the rendered pane.
  - Example: linked, Undo in the rendered pane → it stays where it is.
- [6.3] WHEN a rendered page finishes loading (a Markdown document, or an HTML page loaded or reloaded), THE Rendered_Pane SHALL report a re-render as in 6.1.
  - Must not: leave the rendered pane at the top after an HTML page with scripts reloads, while linked.
  - Example: linked, HTML page with scripts on, typing in the HTML pane → after the page reloads it is aligned to the source pane.
- [6.4] WHEN a rendered page shows new source, THE Rendered_Page SHALL keep its scroll position.
  - Must not: scroll to the top on each re-render.
  - Example: page at 1200 px, the source changes → still at 1200 px (as far as the new content allows).

### Requirement 7: Source pane positions

- [7.1] THE Source_Pane SHALL report as its current line the line at the top of its visible area plus the fraction of that line's height (all its wrapped rows) above the top, and 0 when scrolled to the top or empty.
  - Must not: count wrapped rows as separate lines.
  - Example: line 10 wraps to 4 rows; the top edge is after its first row → 10.25.
- [7.2] WHEN asked to scroll to a line, THE Source_Pane SHALL put that line, at that fraction of its height, at the top of the view, as far as it can scroll; a line past the end scrolls to the bottom.
  - Must not: scroll past the end of the text or above the top.
  - Example: scroll to 10.25 → the top edge is a quarter of the way into line 10. Scroll to 9999 in a 100-line file → the bottom.
  - Example: scroll to 0 → the very top of the pane, with the top inset showing above line 0.
  - Decided: 2026-12-01. Line 0 means the very top of the pane (scroll offset 0), not line 0's top edge below the
    inset; fractions within a line still measure from that line's top edge (delta REV-1).
- [7.3] THE Source_Pane SHALL report scrolling only when its vertical position changes because of the user, while linked: not for its own programmatic scrolls, resizes or horizontal scrolling.
  - Must not: report the scroll it was asked to make.
  - Example: the controller scrolls the source pane to line 40 → no report from the source pane.

### Requirement 8: Rendered page positions

- [8.1] THE Rendered_Page of a Markdown document SHALL place anchors at the top of the page (line 0, offset 0), at each rendered element carrying a source line (blocks, list items, table rows, and blocks inside list items and quotes), keeping each only if both its line and its offset are greater than those of the last anchor kept, and at the bottom: the document's line count (its number of "\n"-separated lines) at the page's scroll height less 40% of the view's height. An element hidden by a folded section is measured like any other (its top reads as the current scroll offset), so it can be kept.
  - Must not: let anchors go backwards in line or offset.
  - Example: a 10-line document with blocks at lines 0, 2 and 6 → anchors (0, 0), (2, top of block 2), (6, top of block 3), (10, bottom).
- [8.2] THE Rendered_Page of an HTML document SHALL place anchors at the top, at each block element of the body that has a size, with the source line of its start tag, kept as in 8.1, and at the bottom: the source's line count at the page's scroll height less the view's height.
  - Must not: use a zero-size or removed element as an anchor.
  - Example: `<p>` tags starting on lines 3 and 9 → anchors at lines 0, 3, 9 and the line count.
- [8.3] THE Rendered_Page SHALL answer `currentLine()` with the line at its scroll offset, interpolated linearly between the anchors around it, and the last anchor's line past it; and `scrollToLine(line)` SHALL scroll to the offset interpolated the same way (the last anchor's offset past it).
  - Must not: return a line outside 0…line count, or a non-number.
  - Example: anchors (2, 100) and (6, 300), scroll offset 200 → `currentLine()` = 4. `scrollToLine(5)` → offset 250.
- [8.4] THE Rendered_Page SHALL post the `scroll` message with its current line at most once per animation frame while the user scrolls, and not within 150 ms after it scrolled itself (`scrollToLine`, or keeping its position on re-render).
  - Must not: post the scroll it was asked to make.
  - Example: `scrollToLine(40)` → no `scroll` message for that scroll.
- [8.5] WHEN a Markdown page is edited, THE Rendered_Page SHALL derive each element's source line again from the Markdown its edit produced, so alignment stays accurate.
  - Must not: keep stale source lines after a paragraph is added in the page.
  - Example: a new paragraph typed before a heading → the heading's source line increases by 2.

### Requirement 9: Scroll requests to the rendered pane

- [9.1] WHILE a scroll request to the rendered page is being applied, THE Rendered_Pane SHALL keep only the latest further request and apply it next, dropping the ones in between.
  - Must not: build up a backlog of stale positions during a fast scroll of the source pane.
  - Example: requests for lines 10, 11, 12 and 13 arrive while line 10 is being applied → the page scrolls to 10, then 13.
