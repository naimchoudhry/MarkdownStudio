# Findings: MS-2 · 2026-12-07
Auditor: Claude Sonnet 5.5 in Claude Code, fresh session

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| units/html-editing/src/Resources/htmleditor.js:1 | Tag adds html-pages#2.11 | html-pages#2.11 |
| units/html-editing/src/Resources/htmleditor.js:950-954 | New capture-phase `keydown` listener on `document`: a key with `metaKey` while `isEditable` calls `sync()` | html-pages#2.11 |
| units/html-editing/src/Resources/htmleditor.js:645-650 (existing `sync`, now called early) | `sync()` clears the timer and writes the pending changes; with no pending changes it writes nothing, so no write when no edit is waiting and none 120 ms later | html-pages#2.11 (same write as 2.1) |
| units/html-editing/src/Resources/htmleditor.js:950-954 | Every ⌘ key (⌘C, ⌘B, ⌘Z ...) writes the waiting edit early | html-pages#2.11 |
| units/html-editing/tests/audit/html-pages/MS2HTMLWaitingEditTests (MS2HTMLWaitingEdit.swift) | New audit tests citing 2.11: ⌘S/⌘W/⌘Q, ⇧⌘S/⌥⌘W, whole-source write, ⌘C writes once, nothing typed, after write, change reverted by hand, no-⌘ keys, 100-case property; two disabled BACKLOG tests | html-pages#2.11 |
| specs/html-pages/requirements.md:2 | `clear: 1.2` becomes `clear: 0.2` | process (PROC-3, named in the delta) |
| specs/html-pages/requirements.md | Clause 2.11 added; delta | process |
| README.md, units/help/src/VersionHistory.swift, units/help/src/GuideContent.swift | Shared text with rendered-editing#2.5 (one line each, covering both Markdown and HTML) | none (documentation); see help findings |

## Flags
- FLAG (evidence weaker than clause) `units/html-editing/tests/audit/html-pages/MS2HTMLWaitingEdit.swift:197-205`: the clause's outcome is the file saved with the edit, or the window closing or the app quitting without losing it. Both tests for that are `.disabled("BACKLOG: needs a UI scenario test")`. The running tests prove only that the page writes on a synthetic ⌘ `keydown`, not that the document has the text when save, close or quit runs.
- FLAG (outside radius, minor) `README.md`, `units/help/src/VersionHistory.swift`, `units/help/src/GuideContent.swift`: the html-pages delta's "Expected radius" names only `html-editing`; the files are named in the rendered-editing MS-2 delta, "for this fix and html-pages#2.11 together". Declared, but not in this spec's own delta.
- No flag (untagged, tombstone): `htmleditor.js` carries a tag for 2.11, and the test cites only 2.11. `rendered-pane` is in the spec's units and is untouched, as the delta says.

## Open
- The listener runs only `if (isEditable)`, a condition the clause doesn't state. In a read-only page nothing is waiting, so no visible difference.
- Edits to `sync()`'s path while `misnested` repair is active: `sync()` can early-return without sending when the repaired source equals `source`. That matches "write what 2.1 would have written", but no test covers a misnested page at ⌘S.
- `sync()` also runs while find and replace has its own write path; no test covers a ⌘ key during find and replace. Does 2.11 apply there?
- The test helpers `ms2TypeKeyType`, `ms2Key`, `ms2WaitForSources` use the same `ms2` names as the helpers in the markdown-editing audit tests. They are in different test targets, so no clash today.
