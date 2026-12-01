# Markdown Studio rebuilt under CLEAR: review

Branch `clear-rewrite`, from `develop` (1.7). Nothing is merged into `develop` until you approve. This is the PR
summary in Gate 3 order: verdict and flags first, then decisions, then the code.

## Verdict

| Spec | Tier | Clauses | Result |
|---|---|---|---|
| document-files | 2 | 25 | PASS · BACKLOG ×1 |
| find-replace | 2 | 73 | PASS · BACKLOG ×11 |
| html-pages | 2 | 29 | PASS · BACKLOG ×3 |
| local-files | 2 | 18 | PASS · BACKLOG ×1 |
| markdown-conversion | 2 | 59 | PASS |
| rendered-editing | 2 | 50 | PASS · BACKLOG ×6 |
| policies/web-content-safety | 2 | 14 | PASS |
| source-pane | 2 | 18 | PASS |
| document-window | 3 | 23 | PASS · BACKLOG ×4 |
| file-path-display | 3 | 14 | PASS · BACKLOG ×4 |
| help | 3 | 14 | PASS · BACKLOG ×1 |
| json-folding | 3 | 13 | PASS |
| syntax-colouring | 3 | 24 | PASS |
| view-options | 3 | 20 | PASS · BACKLOG ×1 |
| window-placement | 3 | 17 | PASS |
| linked-scrolling | 3 | 31 | PASS · BACKLOG ×5 |
| outline-folding | 3 | 18 | PASS · BACKLOG ×1 |

All 17 specs are CURRENT and pass. The reports are in the `clear-records` branch (`clear/bin/clear status`).
The three that were blocked passed after your decisions D1–D4 (delta REV-1).

**BACKLOG** means a clause whose only evidence is a disabled UI scenario test (125 tests): window, menu and
toolbar details, and anything that needs a key, visible window. The evidence ran with your screen locked, so web
views never drew a frame and no window was ever key. Those clauses are checked at the model level but not on
screen.

## What was built

- **Process:** `clear/` (rules, four role files, tiers, models, dependency policy, the `clear` command with
  status, fingerprint, ids, tags, radius, evidence, report, ledger and check-pr). `AGENTS.md` and a line in
  `CLAUDE.md` point every agent tool at `clear/rules.md`.
- **Specs:** 17 specs (one policy spec), 460 clauses with written-out IDs, each spec with `deltas/adopt.md`.
- **Units:** 16 feature units in one Swift package, `units/`, each with a contract target, one implementation
  and an audit target. Implementations import other units' contracts only; `app/` is the composition root.
  Code was moved and adapted from 1.7.
- **Evidence:** 1,361 audit tests written by Sonnet auditors from the specs and contracts alone, in sparse
  worktrees with no implementation. Builders (Opus) never edited evidence; 25 test problems they found went
  back to the auditors, who fixed them or explained why not.
- **Backward check:** three fresh auditor sessions mapped about 320 behaviours to clauses; findings in
  `specs/*/findings/clear-rewrite-b{1,2,3}.md`.
- **Release build:** succeeds with no warnings. The app launches and quits cleanly; I couldn't look at it on
  screen because the screen was locked.

## Decisions for you

### Clauses that read two ways (each needs a Decided line)

**Decided on 2026-12-01 (delta REV-1), evidence updated by the auditors, code changed to match:**

- **D1. linked-scrolling#7.2 / source-pane#3.4:** scrolling to line 0 goes to the very top (offset 0), with the
  16 pt inset showing. Fractions above 0 still measure from the line's top edge.
- **D2. outline-folding#2.8:** when an outline level hides the rendered pane's selection, it moves to an insertion
  point at the end of the nearest visible heading above it (the folded section's heading), without taking focus.
- **D3. source-pane#1.7:** the figures are displayed sRGB values. The 0.187 reading was the test's pixel readback,
  not the screen: inside a window, AppKit's `cacheDisplay` reads a flat sRGB 0.14 back as 0.188. The auditor now
  reads pixels through an sRGB-tagged bitmap (with a reference check), and the dark paper measures 0.14. The
  code's grain is now tagged gamma 2.2 gray so it means the same on any display; **the paper looks as in 1.7.**
- **D4. source-pane#1.6:** clause now says 17 pt (12 pt inset + 5 pt line padding, `SourcePaneLayout.linePadding`
  added to the contract); the padding is restored, so the text sits where 1.7 put it.

New open questions from the D2 evidence (none blocks):

- **outline-folding#2.8:** a hidden selection with no visible heading above it (the first heading is a Title 3 and
  Title 1 Only hides it): the clause gives no target; the code leaves the selection where it is. Also a selection
  that starts in visible text and ends in hidden text isn't covered.

Still open:

- **D5. markdown-conversion#10.1 vs #5.5:** 10.1 says `data-line` is always the first attribute; 5.5's example
  writes `<li class="task" data-line="0">`. The code and evidence follow 5.5 for task items.
- **D6. syntax-colouring#1.8:** do Rust number suffixes include digits (`0xFF_u8`)? Implemented as yes.
- **D7. syntax-colouring#4.4 "by the next frame drawn":** with no frame drawn (hidden window), nothing recolours.
  Add "or within N ms" if you want a timer fallback.
- **D8. Undo in the source pane:** AppKit undoes a typing run as one step, as 1.7 did; evidence now checks that.
  A new clause would be needed for one step per keystroke.

### Security questions from the backward check (web-content-safety, local-files)

Two real faults were found and **fixed** (evidence first, then code): a plain click followed links inside raw
HTML blocks and opened them with the system, and entity-encoded `javascript:` addresses (`java&#9;script:`)
got past the sanitiser. Both were in 1.7. Open questions:

- **S1.** Followed links (read-only views, HTML pages with Run Scripts) open any scheme with the system,
  including `file:` paths, apps and `.command` files. Limit them as ⌘-click is (http, https, mailto)?
- **S2.** With Run Scripts on, a page's scripts can read any file in an allowed folder through `localfile:` and
  send it to the web. Acceptable?
- **S3.** There's no Content-Security-Policy on the editor page; remote images, video and styles in raw HTML
  load. Acceptable?
- **S4.** Folder access doesn't resolve symlinks, so a link inside an allowed folder that points outside it is
  followed.
- **S5.** Read-only views don't stop `javascript:` links (3.4 covers the editable pane only).
- **S6a. Smart quotes on HTML pages:** typing next to a `"` on an HTML page can let WebKit's smart-quote
  substitution turn it into `”`, and that change is written to the source (1.7 does the same). Turn smart
  substitutions off in the rendered pane?
- **S6.** Evidence gap: the rendered pane has no injectable "open with the system" hook, so the test that would
  catch S1-type faults is disabled and the plain-click regression test passes with or without the fix.
  **Recommended:** a contract change adding an opener to the editor configuration.

### Behaviour no clause asks for (backward-check FLAGs: add a clause, remove it, or dismiss)

- **syntax-colouring:** the Rust macro rule also colours `name![` and `name!{` (1.7's rule; the clause says
  `name!(`); the tokenizer silently colours nothing if its script can't load.
- **find-replace:** a replacement falls back to the raw text when its re-match finds nothing.
- **document-files:** the revert confirmation falls back to an app-modal alert when the tab has no window.
- **view-options:** panes keep `masksToBounds` after a pinch.
- **window-placement:** steering `tabbingMode`, and a 100 ms pause before arranging.
- **help:** search trims all Unicode whitespace, not just spaces and tabs.
- **rendered pane:** a navigation with no URL is cancelled; read-only views use a file server that refuses
  everything; any `localfile:` host is accepted; the transparent background uses the private `drawsBackground`
  key; a fallback controller is made when none is passed; a source changed during an HTML page load is pushed
  after it.
- **Tags:** `MarkdownDocument.swift` cites document-files#2.2 and `DocumentFormats.swift` #4.6 without
  implementing them; `Support/Info.plist` (#3.2, #3.3) is untagged; `RenderedPaneUnit.swift` doesn't cite
  web-content-safety#2.6.

### Contract fixes I'd make next (builders reported them; none blocks)

- `DocumentWindowRegistering` should be observable without a cast (today a failed cast would silently stop menu
  updates).
- `ViewZoomControlling` needs `setZoom(_:)` so pinch-to-zoom can store the zoom through the contract.
- `EditorControlling`: the rendered pane only works with its own controller class.
- The opener hook in S6.

### Behaviour changed from 1.7 to meet the clauses (confirm)

Fixed 1.7 bugs: Code Block → Body no longer becomes inline code; Return in a code block no longer splits it;
Inline Code toggles off; Shift-Tab outdents Markdown-nested lists; inline plain-text paste works; outline levels
hide deep headings outside sections; editing an HTML page no longer rewrites `&quot;` in untouched text; `** a**`
and `window.__x` aren't emphasis; a window is placed only once; the initial split isn't reapplied after you move
the divider; a hidden source pane comes back when a file loses its rendered pane; regex replacements remove a
backslash before an emoji; an invalid regex keeps its error while you edit; the find bar's count resets when it
closes; `0xFF_u8` is one number; escaped line feeds in JSON strings count for folding; pasted rich text arrives
as plain characters; window resizes aren't reported as scrolling; new windows can't be opened by page scripts;
linked scrolling's first request isn't dropped; a rendered pane counts as focused only in a key window;
read-only panes ignore formatting commands; the local-files base URL uses composed Unicode (`%C3%A9`).

### Open questions from drafting (116, in each spec's `deltas/adopt.md`)

The ones that matter most:

- **html-pages:** editing a page with misnested tags (`<b><p>x</b>y</p>`) duplicated text and lost end tags in
  the saved source. Possible data loss; behaviour unchanged from 1.7.
- **document-files:** a UTF-8 byte order mark is dropped on open and not written back on save; the binary check
  reads only the first 8 KB.
- **find-replace:** `^` and `$` match only at the start and end of the whole text (the guide promises line
  anchors); `$$`, `$12` and backslashes in replacements differ between the two panes.
- **linked-scrolling:** the linked setting is per window while the guide says it's remembered for all.
- **view-options:** the guide promises ⌘= for Zoom In; only ⌘+ works.
- **document-window:** the header says "1 words" / "1 lines".
- **local-files:** after Not Now, the access bar can come back.

## Known limits of this setup

- Builder and auditor are different models from the same vendor (Opus, Sonnet). No auditor qualification set.
- Auditor isolation is a sparse worktree and a separate session: a convention, not a boundary.
- No CI. `clear/bin/clear` runs every check locally; reports in `clear-records` are unsigned.
- Twice an agent wrote role settings into the shared git config; I removed them and `rules.md` now requires
  `--worktree`. Some agent commits carry a duplicate trailer block as a result (cosmetic).
- The first skeleton commit tracked 156 MB of `units/.build`. It's untracked now but still in local history:
  strip it before anything is pushed.

## After you approve

1. Decided lines and deltas for D1–D8, S1–S6 and the flags; clause changes go through new deltas.
2. The contract fixes above, then the evidence and code for them.
3. Delete the old `MarkdownStudio/` source folder (kept only so builders could copy from it), and update
   `CLAUDE.md`'s doc paths (version history, guide and Help menu now live in `units/help/src/`).
4. Version number: this is a rebuild, so 2.0 or 1.8? Then version history, README and release build per
   `CLAUDE.md`, with screenshots taken while your screen is unlocked.
5. Rewrite the branch history to drop the 156 MB build output, then merge `clear-rewrite` into `develop`.
