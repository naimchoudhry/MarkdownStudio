# Evidence problems reported by builders (fix round 1)

Each item: the test, where, the failure, and what the builder says is wrong with the test. The auditor decides;
the builder never edits evidence.

## For auditor D (find-replace, linked-scrolling)
1. "find-replace#9.10: ranges are UTF-16 offsets", units/find-replace/tests/audit/find-replace/DTextMatchingLiteralTests.swift:178-179.
   Expected [{4, 1}], got [{3, 1}]. In `"e\u{301}éb"` the `é` is precomposed in the source file (one UTF-16 unit), so
   "b" is at offset 3. The expectation of 4 holds only if it is written decomposed (`"e\u{301}e\u{301}b"`).
2. "linked-scrolling#2.3: windows keep their own state once made; later windows read the stored one",
   units/linked-scrolling/tests/audit/linked-scrolling/DLinkedScrollingSettingsTests.swift:116, 127-128.
   `setLinked(true)` at t=0 aligns once (3.1), making the anchor pane leader for 300 ms (3.3); the test then reports
   a rendered scroll at t=0, which 4.2 says must be ignored. The report needs to be at ≥ 300 ms (e.g. 400).

## Environment fact (applies to every auditor writing WebKit evidence)
In this test environment the test process's windows are never visible or key (occluded, `isKeyWindow` false,
`NSApp.isActive` false), so `requestAnimationFrame` never fires and `document.hasFocus()` is false. Evidence must
not wait on rAF or on a key window without a timeout. Behaviour that genuinely needs a key, visible window is a
UI scenario: mark it `.disabled("BACKLOG: needs a key, visible window")`, or test the observable result another
way (e.g. race the frame against a timeout and check the final state).

## For auditor D (more)
3. linked-scrolling#4.1 `userScrollReported` (RenderedPaneAudit): the page reports a scroll from inside a rAF
   callback, which never fires here (see environment fact).
4. find-replace#8.1 `registersAndReportsFocus` (RenderedPaneAudit): the page reports `focused:false` because
   `document.hasFocus()` is false when the window isn't key (environment fact).
5. linked-scrolling#6.2 `focusedNoReport` (RenderedPaneAudit): needs a key window to have keyboard focus
   (the contract: "keyboard focus in a focused window"); can't be met here.

## For auditor B1
1. "local-files#1.4: blocked, unreadable and not a local file", units/local-files/tests/audit/.../B1FileServerTests.swift:113.
   Final `rig.readPaths.isEmpty` fails with ["/Users/me/Docs/b.png"]: that's the missing file in an allowed folder
   checked earlier in the same test (expected `.unreadable`), which has to be read to be found unreadable. The
   check should only cover reads for the blocked URLs (reset readPaths, or filter).

## For auditor B2
1. `B2RenderedPaneHost.swift:169` `noUnchangedWrites` (rendered-editing#2.2): fails with JS error "B2: not found one".
   Typing "Z" over a selected word replaces it, so a later round can't find the word; the edit really changes the
   text, so writes are also legitimate there.
2. syntax-colouring#4.4 `hostColoursAfterShow` and #4.5 `readOnlyViewColoured` (RenderedPaneAudit, and
   `B2CodeBlockColouringTests` in MarkdownEditingAudit): hang forever awaiting rAF (environment fact).
3. rendered-editing#10.2 `focusReported`: `document.hasFocus()` false without a key window (environment fact).
4. rendered-editing#1.5 `reloadWithFocusSilent`: needs a key window to have keyboard focus (environment fact).

## For auditor B3
1. `B3RenderedHTMLPageTests.swift:129` expects `allowsContentJavaScript(in: .markdown) == false`, contradicting
   web-content-safety#1.2 (".markdown → true") and B1NavigationPolicyTests.swift:76.
2. `B3RenderedHTMLPageTests.swift:58` (html-pages#1.1): the page's computed colours are right (rgb(0,0,128) on
   white) but the snapshot pixel converted to sRGB reads (1, 25, 147); `g <= 20` is too tight for colour
   management. Compare with a tolerance, or check computed style.

## For the spec owner (category 4)
- outline-folding#2.8 vs folding the caret's section: after Title 1 Only folds the section holding the caret,
  WebKit drops the selection (its node is hidden). "SHALL NOT change the selection" and "fold the section holding
  the caret" conflict: may folding drop or move a caret inside a folded section?

## For auditor C (source-pane, syntax-colouring, json-folding)
A. SourcePaneAudit crash (fixtures/Harness.swift:73-78, closeUndoGroup/undo/redo): `closeUndoGroup()` calls
   `endUndoGrouping()` on the window undo manager's automatic event group; the run-loop observer then ends it again
   → `NSInternalInconsistencyException … endUndoGrouping called with no matching begin`, killing the target.
   Affected: typingAndUndoAreReported, outsideChangeIsUndoable, everyChangeIsUndoable,
   undoHistorySurvivesSettingChanges, zoomChangeInPlace, outsideChangeUndoable, typingInSourceDoesNotHold.
   Suggested: `groupsByEvent = false` and explicit begin/end per group.
B. SyntaxColouringAudit 1.4 property (Requirement1_Tokenizer_Scanning.swift:88): the filter
   `!$0.contains("\n") && !$0.contains("\r")` keeps "\r\n" (one Character in Swift), so the body contains a line feed.
C. JSONFoldingAudit 2.2 random (Requirement2_FoldingAndUnfolding.swift:95): checks every fold in `model.folds` has
   visible brackets, including folds nested inside a folded outer block, which 2.3 hides; loop over `visibleFolds`.
D. Copy tests get nil from the pasteboard: JSONFoldingAudit 2.7 (Requirement2_FoldingAndUnfolding.swift:316), the
   pane's json-folding#2.7, syntax-colouring#3.6 (SyntaxColouring_SourcePane.swift:363):
   `writeSelection(to:types: [.string])` returns false for any plain-text NSTextView (its writable type is the legacy
   NSStringPboardType) — checked with a bare NSTextView.
E. Wrong offsets: json-folding#4.1 `findRevealsMatch` (JSONFolding_SourcePane.swift:155-156): the `2` in T1 is at 22,
   not 21. source-pane#2.3 `outsideChangeTellsFolding` (Requirement2_ChangesFromElsewhere.swift:258): after 1 → 12 the
   inserted 2 is at 16, so the minimal range is {16, 0}, not {17, 0}.
H. source-pane#2.2 random outside changes (Requirement2_ChangesFromElsewhere.swift:210-215): puts the caret at random
   UTF-16 offsets including inside a surrogate pair (NSTextView moves it back one unit at setSelectedRange, before any
   change), and decides "after the caret" from (loc, len) before String(decoding:) repairs a split pair.
I. Pixel colours via cacheDisplay aren't exact: syntax-colouring#2.2 (SyntaxColouring_SourcePane.swift:64-79), source-pane#1.7
   dark (Requirement1_PlainTextEditing.swift:395): sRGB #1C00CF reads back #2629D8 and white #FFFEFF, so ±6 fails
   whatever is drawn; the dark paper measures mean 0.187 against 14% while the code draws device gray 0.14. Check the
   colour objects the pane uses, or widen the tolerance; if "14%" means the displayed sRGB value, raise it as an
   open question.

## For auditor D (more, from the source pane)
6. find-replace#8.1 (DSourcePaneFindTests.swift:28) and linked-scrolling#4.5 `holdOnOutsideEdit`
   (DSourcePaneScrollTests.swift:163): DSourceRig calls `window.orderBack`, and AppKit then makes the text view first
   responder on its own (checked with a bare NSTextView), so the pane already has focus: the premise fails.
7. find-replace#12.1 `contentChangeKeepsIndex` (DSourcePaneFindTests.swift:359): expects
   `insertText("", replacementRange: {2,3})` to move the selection to {2,0}; NSTextView doesn't move a selection that
   lies elsewhere (bare NSTextView: {10,3} → {7,3}).

## For the spec owner (more)
- linked-scrolling#7.2 / source-pane#3.4: scrolling to line 0 — the test expects the very top (y 0); the code puts
  line 0's top edge at the top of the view (y 16, hiding the 16 pt inset).
- source-pane#1.6: to meet the clause's 12 pt the builder removed AppKit's 5 pt line-fragment padding, so text now
  sits 5 pt closer to the edges than 1.7 (17 pt). The clause was drafted from `textContainerInset` and missed the
  padding. Recommendation: clarify the clause to 1.7's look (inset 12 + padding 5) and restore the padding.

- source-pane#1.7 (auditor C): is "dark gray of about 14% brightness" device gray (what the code draws) or displayed sRGB (measured 0.187)?

## For builder C (round 2)
- source-pane#1.4 "every typed change can be undone back to the start, step by step" fails after auditor C fixed the undo harness (no crash now). Check whether the code or the test is wrong.

## Hangs: waiting for animation frames (B2, B3, D)
`requestAnimationFrame` never fires in this environment (windows not visible; the display may be asleep), so any
await on a frame with no time limit hangs the whole target. Known places:
- B2: markdown-editing/tests/audit/fixtures/b2/B2Support.swift:290 (`frame()`),
  syntax-colouring/B2CodeBlockColouring.swift:65, 185, 198, 213, 242,
  rendered-pane/tests/audit/syntax-colouring/B2RenderedPaneColouring.swift:32, 48, 55.
- B3: B3Page puts its window at (-3000, -3000); the page's scroll message waits for a frame (3.4,
  B3PageShowingTests.swift:224, and linked-scrolling#8.4).
Give every frame wait a time limit (and decide whether the test then checks the end state or is BACKLOG).

## For auditor B1 (more, markdown-conversion)
2. 1.5, B1Conversion1WholeTests.swift:112, input "```x TAILWORD": TAILWORD is part of the fence's info string,
   which by 3.1 is only the language word, not text following an unterminated construct.
3. 13.3, B1Conversion7RoundTripTests.swift:148: the spec's own 13.3 example rewrites `[a](<my url>)` as
   `[a](my%20url)`; the test compares the raw href, so "my url" and "my%20url" count as different renderings.

## For auditor B2 (more)
5. outline-folding#1.1 (generated), B2OutlineFolding.swift:76: one page reused across 100 rounds; by 3.1 the page
   remembers T0's fold state when the previous round's T0 had the same level, so the click opens instead of folds
   (~1 in 4 rounds).
6. outline-folding#2.7, B2OutlineFolding.swift:300: at Title 1 Only the document is three headings and fits the
   700 pt window, so `scrollY > 0` can't hold.
7. rendered-editing#3.1, B2RenderedEditingState.swift:28: "focused" needs the window to have focus; the test
   process is never active (environment fact).

## For auditor B3 (more)
3. 5.2 bold/italic/strike, B3EditingOnPageTests.swift:28: output is exactly as expected; the "no Markdown" check
   looks for "> ", which ordinary HTML like `</b> b` contains.
4. 5.7 ×4 and 4.2 ×2, B3EditingOnPageTests.swift:187 (`state` helper), 286, 299: messages are posted while the
   test's script call is still running (synchronous click / caret set), but the helper counts only messages that
   arrive after the call returns.
5. 1.3 (generated pages), B3PageShowingTests.swift:56-61: the expected page is built from a parsed copy with
   placeholders, but in that parsed copy the placeholders don't appear in the output, so every page with a body
   script fails (the placeholder count matches).
6. 2.4 typed text, B3SourceWritingProperties.swift:80: WebKit editing in the test's web view: smart quotes turn `"`
   into `”` when "!" follows, and text typed at the end of a link lands outside the `<a>`.

## For auditor D (more, from the pages)
8. linked-scrolling#8.1 example, DMarkdownPageScrollTests.swift:64/66: scrolling to 27.5 lands on 27 (whole
   points), giving 0.9818 not 1.0; the test's own reachability check for block 3 is borderline at height 160.

## For the spec owner (more)
- markdown-conversion#10.1 vs #5.5: 10.1 says data-line is always the first attribute, but 5.5's example writes
  `<li class="task" data-line="0">`. The builder kept 5.5's form.
- markdown-conversion#12.8 vs #12.5: for link text `https://e.com/a_`, 12.8's test expects no escaping; 12.5 says
  escape `_` unless a letter or digit is on both sides, so the code writes `a\_`.
