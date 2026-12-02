# REV-2: turn the spec owner's review decisions into clauses (drafter brief)

You are a drafter. Follow `clear/roles/drafter.md` and `clear/rules.md` in your worktree. The spec owner
(the owner) decided every item below on 2026-12-02, so each change is approved as described: write it, don't
re-open it. Ticket: **REV-2**. One delta file per spec you change: `specs/<spec>/deltas/REV-2-<kind>.md` (kind:
the main kind; list every clause under `clauses: { add: [...], clarify: [...], supersede: [...] }` in the front
matter, as in `specs/source-pane/deltas/REV-1-clarify.md`). Put `- Decided: 2026-12-02. <why> (delta REV-2).` on
every clause you add or change. Never renumber; new clauses take the next free ID in their requirement. A
superseded clause stays as a tombstone (`- [2.3] SUPERSEDED by 2.9 on 2026-12-02 (delta REV-2)`); prefer
clarify (edit the clause in place, add Decided) when the change only settles a reading or extends a rule.

Tier 2 clauses need at least one Example. Write Examples concrete enough for an auditor to test through the
contract alone. Where a decision needs something the contract doesn't offer, change the contract (narrowly)
and say so in the delta's **Expected radius**.

You may read the existing source (`units/*/src/`, `app/`, the old `MarkdownStudio/` folder) to see what exists
today, as drafters do; never edit it, and never edit `tests/`.

Background: `docs/clear-rewrite-review.md` (the review) and each spec's `deltas/adopt.md` and
`findings/clear-rewrite-b*.md` describe the questions in detail.

When done: run `clear/bin/clear ids` (must say ok), commit only `specs/` and `units/*/contract/` with this
trailer block, and report every clause added or changed and every contract change:

```
Role: drafter
Tool: Claude Code (desktop app), sub-agent
Model: claude-opus-5-5
Session: rev2-draft-<group>

Co-Authored-By: Claude Opus 5.5 <noreply@anthropic.com>
```
Never push or merge; only `git config --worktree` if you change config at all.

---

## Group A: web content, local files, rendered pane (specs: policies/web-content-safety, local-files, html-pages, rendered-editing, markdown-conversion; contract: rendered-pane)

- **S1 (web-content-safety#2.4):** a followed link (read-only view, or HTML page with Run Scripts on) is always
  cancelled. Then: an `http`, `https` or `mailto` address (any case) is opened with the system; a `localfile:`
  address is opened **as a document in Markdown Studio** (the file it names; never handed to the system to run or
  open in another app; a link to the same page with only a fragment is still just cancelled); every other scheme
  (`file:`, `javascript:`, `ftp:`, app schemes …) is ignored.
- **S6 (contract, rendered-pane):** add an injectable opener to the rendered pane's editor/view configuration,
  used for **every** address the pane hands on (followed links per S1, ⌘-click per 2.5), with two cases the
  caller can tell apart: open with the system (web/mail) and open as a document in Markdown Studio (a file URL).
  The default when none is given: the system for web/mail, `NSDocumentController` for documents. Say in the
  clauses that every hand-off goes through it, so the evidence can observe it.
- **S2 (accepted):** with Run Scripts on, a page's scripts can read files in allowed folders through `localfile:`
  and send them on. Record this as Decided on the clause that covers Run Scripts or local file serving (no
  behaviour change).
- **S3 (accepted):** no Content-Security-Policy; remote images, video and styles in raw HTML and HTML pages load.
  Record as Decided on the relevant clause (web-content-safety 3.1 or 4.x), no behaviour change.
- **S5:** a `javascript:` link must not run in **any** Markdown view, editable or read-only (Help guide, Version
  History), from a click or ⌘-click. Extend web-content-safety#3.4 (clarify) with an Example for a read-only view.
- **S4 (local-files):** folder access resolves symbolic links (and `..`) in the requested file's path, and in the
  allowed folder's path, before deciding whether the file is inside an allowed folder. A link inside an allowed
  folder that points outside it is refused. Example with a symlink `/Users/me/Docs/out → /etc` and Docs allowed:
  `/Users/me/Docs/out/hosts` → refused.
- **S6a (rendered-editing or html-pages, whichever owns typing on the page):** the rendered pane turns off smart
  quotes, smart dashes and text replacement, so typing `"` stays `"` and nothing typed is substituted in the
  saved source. Applies to Markdown and HTML pages.
- **html-pages open question (possible data loss, fix it):** editing a page with misnested tags
  (`<b><p>x</b>y</p>`) duplicated text and lost end tags in the saved source. New rule: editing one part of such
  a page never duplicates or loses text or end tags elsewhere; the saved source keeps every untouched part
  byte-for-byte (as html-pages' existing untouched-text clauses require for well-formed pages). Read the adopt.md
  open question for the exact case.
- **D5 (markdown-conversion#10.1 vs #5.5):** `data-line` is the first attribute after the tag name, **except**
  task items, where `class="task"` comes first: `<li class="task" data-line="0">` (5.5's form). Clarify 10.1.
- **EditorControlling (contract, rendered-pane):** the rendered pane today only works with its own controller
  class (it downcasts). Change the contract so the pane works through the `EditorControlling` protocol alone (add
  to the protocol whatever the pane needs from its controller), so any conforming controller works.

## Group B: editing features (specs: syntax-colouring, source-pane, find-replace, document-files, help, outline-folding)

- **D6 (syntax-colouring#1.8):** Rust number suffixes may contain digits: `0xFF_u8`, `1u32`, `2.5f64` are one
  number token each. Decided line + Example.
- **D7 (syntax-colouring#4.4):** keep "by the next frame drawn"; no timer fallback. Decided line saying a hidden
  window that draws no frame isn't recoloured until it draws.
- **D8 (source-pane#1.4):** Undo removes a typing run (consecutive typing with no pause, move or other command) as
  one step, as 1.7 did; not one step per keystroke. Decided line + Example.
- **Flag (find-replace):** a replacement whose re-match finds nothing falls back to the raw replacement text. Add
  a clause describing it (read the code and the backward-check finding for exactly when it happens).
- **Open question (find-replace):** in regular-expression search, `^` and `$` match at the start and end of every
  line (line anchors, as the guide promises), in both panes. Change the clause that says otherwise (supersede or
  clarify), with Examples (`^b` in `"a\nb"` matches; `a$` matches).
- **Flag (document-files):** the revert confirmation falls back to an app-modal alert when the tab has no window.
  Add a clause.
- **Open question (document-files):** a UTF-8 byte order mark is kept: a file that starts with one is written
  back with it on save; a file without one never gains one. The document text never shows the mark.
- **Flag (help):** guide search trims all Unicode white space (not only spaces and tabs) from the query. Clarify
  the clause.
- **Outline-folding#2.8 follow-up:** when an outline level hides the rendered pane's selection and no heading is
  visible above it, the selection moves to an insertion point at the start of the document. Clarify 2.8 with an
  Example (first heading a Title 3, Title 1 Only). A selection that starts in visible text and ends in hidden
  text collapses to its start (still visible). Add both as Examples.

## Group C: window, view and app (specs: view-options, document-window, linked-scrolling; contracts: view-options, document-window)

- **⌘= (view-options):** Zoom In answers both ⌘+ and ⌘= (the guide promises ⌘=). Clarify the Zoom In clause.
- **setZoom (contract, view-options):** `ViewZoomControlling` gets `setZoom(_:)` (clamped as the existing zoom
  steps are) so pinch-to-zoom can store the zoom through the contract. Add a clause.
- **Registry (contract, document-window):** `DocumentWindowRegistering` becomes observable through the contract
  without a cast (for example, it refines `ObservableObject` with the standard publisher), so menus update
  without a downcast. No behaviour change; say so in the delta.
- **Counts (document-window):** the header says "1 word" and "1 line" (singular for exactly one; "0 words",
  "2 lines" otherwise). Clarify the clause and its Examples.
- **Linked scrolling setting (linked-scrolling#2.3 and nearby):** the linked setting is remembered for all
  windows, as the guide says: turning it on or off in one window changes it in every open window and for new
  windows, and it persists across launches. Supersede or clarify the per-window rule.
