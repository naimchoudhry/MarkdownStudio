# Markdown Studio rebuilt under CLEAR: review

Branch `clear-rewrite`, from `develop` (1.7). Nothing is merged into `develop` until you approve. This is the PR
summary in Gate 3 order: verdict and flags first, then decisions, then the code.

## Verdict

| Spec | Tier | Clauses | Result |
|---|---|---|---|
| document-files | 2 | 27 | PASS · BACKLOG ×1 |
| find-replace | 2 | 75 | PASS · BACKLOG ×11 |
| html-pages | 2 | 30 | PASS · BACKLOG ×3 |
| local-files | 2 | 19 | PASS · BACKLOG ×1 |
| markdown-conversion | 2 | 59 | PASS |
| rendered-editing | 2 | 52 | PASS · BACKLOG ×6 |
| policies/web-content-safety | 2 | 16 | PASS |
| source-pane | 2 | 18 | PASS |
| document-window | 3 | 23 | PASS · BACKLOG ×4 |
| file-path-display | 3 | 14 | PASS · BACKLOG ×4 |
| help | 3 | 14 | PASS · BACKLOG ×1 |
| json-folding | 3 | 13 | PASS |
| syntax-colouring | 3 | 24 | PASS |
| view-options | 3 | 21 | PASS · BACKLOG ×1 |
| window-placement | 3 | 17 | PASS |
| linked-scrolling | 3 | 33 | PASS · BACKLOG ×5 |
| outline-folding | 3 | 18 | PASS · BACKLOG ×1 |

Clause counts include the four tombstones REV-2 left. All 17 specs are CURRENT and pass with REV-1 and REV-2 applied (2026-12-02). The reports are in the `clear-records`
branch (`clear/bin/clear status`).

**BACKLOG** means a clause whose only evidence is a disabled UI scenario test (137 of 1,511 audit tests): window, menu and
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
- **Evidence:** 1,511 audit tests (1,361 at first review) written by Sonnet auditors from the specs and contracts alone, in sparse
  worktrees with no implementation. Builders (Opus) never edited evidence; 25 test problems they found went
  back to the auditors, who fixed them or explained why not.
- **Backward check:** three fresh auditor sessions mapped about 320 behaviours to clauses; findings in
  `specs/*/findings/clear-rewrite-b{1,2,3}.md`.
- **Release build:** 2.0 (build 9) succeeds with no warnings. Checked on screen on 2026-12-02 with a demo
  document, in light and dark mode: paper and grain, the source margin, line 1 at the very top, header word
  count, rendered tables and code, linked scrolling on. Nothing looked wrong.

## Your decisions and what they changed

You decided D1–D4 on 2026-12-01 (delta REV-1) and accepted every other recommendation on 2026-12-02 (delta REV-2),
with version **2.0**. Each went through the full loop: clauses first (drafters), then evidence written from the
clauses alone (auditors), then code (builders). Every delta is in `specs/<spec>/deltas/REV-1-*.md` and `REV-2-*.md`.

| Item | Decision | Clauses | Result |
|---|---|---|---|
| D1 | Scroll to line 0 → very top | linked-scrolling#7.2, source-pane#3.4 | code changed |
| D2 | Hidden caret moves to the nearest visible heading; to the document start if none; a half-hidden selection collapses to its start | outline-folding#2.8 | code changed |
| D3 | Brightness = displayed sRGB | source-pane#1.7 | the test's pixel readback was wrong; the paper looks as in 1.7 |
| D4 | 1.7's 17 pt margin | source-pane#1.6 | padding restored |
| D5 | Task items: `class` before `data-line` | markdown-conversion#10.1 | already so |
| D6 | Number suffixes may hold digits | syntax-colouring#1.8 | already so |
| D7 | No timer fallback | syntax-colouring#4.4 | Decided line only |
| D8 | A typing run undoes as one step | source-pane#1.4 | already so |
| S1 | Followed links: http/https/mailto → system; a file → opens in Markdown Studio; anything else ignored | web-content-safety#2.7 (supersedes 2.4), local-files#4.3 (supersedes 4.1) | code changed |
| S2, S3 | Accepted (scripts may read allowed folders; no CSP) | web-content-safety#4.1, #3.1 | Decided lines |
| S4 | Symlinks and `..` resolved before the folder check | local-files#2.1 | code changed |
| S5 | `javascript:` never runs in any Markdown view | web-content-safety#3.4 | page-side guard added |
| S6 | Injectable opener; every hand-off goes through it | web-content-safety#2.8, contract | contract + code; the disabled test now runs |
| S6a | Smart quotes, dashes, text replacement off in the rendered pane | rendered-editing#6.5 | code changed |
| Flags | Added clauses for the find fallback, the windowless revert alert and help's trimming; the rest dismissed; tag mistakes fixed | find-replace#9.14, document-files#5.5, help#3.2 | tags clean |
| Contracts | Registry observable without a cast; `setZoom(_:)`; any `EditorControlling`; the opener | document-window#5.2, view-options#1.5, #3.4, rendered-editing#10.3 | code changed |
| HTML data loss | Editing a page with overlapping tags keeps untouched source byte for byte | html-pages#2.10 | code changed |
| BOM | A UTF-8 byte order mark is kept | document-files#1.5, #2.1, #2.4 | code changed |
| `^` `$` | Line anchors in both panes | find-replace#9.13 (supersedes 9.5) | code changed |
| ⌘= | Zoom In answers ⌘= too | view-options#2.5 | code changed |
| Counts | "1 word", "1 line" | document-window#3.2, #3.3 | code changed |
| Linking | One linked setting for all windows (anchor stays per window) | linked-scrolling#2.4, #2.5 (supersede 2.3), #1.5, #3.1 | code changed |
| 1.7 changes | The 23 behaviour changes listed in Version History are confirmed | — | — |

Docs for 2.0 (build 9): Version History, the guide (links, substitutions, linked scrolling, regex anchors, ⌘=),
README (What's new, Features, shortcuts, and How it works rewritten for the CLEAR layout). The old `MarkdownStudio/`
source folder is deleted and `CLAUDE.md` points at `units/help/src/` (delta PROC-2).

### Still open (none blocks; the clauses say what the code does today)

- **outline-folding#2.8:** when the document starts with a heading that the outline level hides (no text before it),
  "the start of the document" is itself hidden. The clause has no visible target there.
- **html-pages#2.10:** on a page with overlapping tags, deleting a copy the browser made (such as its duplicated
  `<b>`) still falls back to the old rewriting. Typing, deleting text, styles, adding elements and attribute changes
  are safe.
- **rendered-editing#6.5:** WebKit keeps the substitution settings app-wide, so they're off in every web view, and
  Edit ▸ Substitutions shows them off and disabled in the rendered pane.
- **local-files#4.3:** a followed link to a file in a folder you haven't allowed is still handed to Markdown Studio
  to open; no clause says whether the access bar should appear. A `#fragment` link on an HTML page with scripts
  running scrolls the page (WebKit does that itself); nothing is opened.
- **syntax-colouring#1.8:** a signed exponent (`2.5e-3`) splits into two tokens and `1e3_Pi` gives none.
- **find-replace#9.13:** which characters end a line follows each pane's regex engine (ICU or JavaScript); they
  differ on U+0085 and some CR LF cases.
- The rest of the 116 drafting questions in each spec's `deltas/adopt.md` that the review didn't list (for
  example local-files: the access bar can come back after Not Now).

## Known limits of this setup

- Builder and auditor are different models from the same vendor (Opus, Sonnet). No auditor qualification set.
- Auditor isolation is a sparse worktree and a separate session: a convention, not a boundary.
- No CI. `clear/bin/clear` runs every check locally; reports in `clear-records` are unsigned.
- Twice an agent wrote role settings into the shared git config; I removed them and `rules.md` now requires
  `--worktree`. Some agent commits carry a duplicate trailer block as a result (cosmetic).
- The first skeleton commit tracked 156 MB of `units/.build`. On 2026-12-02 the history of every `clear-rewrite*`
  branch was rewritten without it, with your approval. The same rewrite relabelled one builder commit whose trailer
  wrongly said auditor, and split the 2.0 docs commit into a builder part and a README part, so `check-pr` passes
  all five checks. The old refs were then deleted and the repository garbage-collected (87 → 44 MB; the rest is README media from `develop`).

## What's left

1. New README screenshots of 2.0 (light and dark, demo documents only), taken with the release build per
   `CLAUDE.md`. The visual check itself is done.
2. ~~Merge `clear-rewrite` into `develop`~~: merged on your approval on 2026-12-02. A release build per `CLAUDE.md`
   (push, `main`, tag, install) is next if you want one.
