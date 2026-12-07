# Findings: MS-2 · 2026-12-07
Auditor: Claude Sonnet 5.5 in Claude Code, fresh session

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| units/markdown-editing/src/Resources/editor.js:1 | Tag adds rendered-editing#2.5 to the first clear-implements line | rendered-editing#2.5 |
| units/markdown-editing/src/Resources/editor.js:69-74 | New `writeWaitingEdit()`: if a write is waiting (`syncTimer !== null`), cancels the timer and posts the Markdown now; if none is waiting, does nothing | rendered-editing#2.5 (write at once; no write when none waiting; no second write 120 ms later) |
| units/markdown-editing/src/Resources/editor.js:96-100 | New capture-phase `keydown` listener on `document`: any key with `metaKey` calls `writeWaitingEdit()` | rendered-editing#2.5 |
| units/markdown-editing/src/Resources/editor.js:96-100 | The listener runs for every ⌘ key (⌘C, ⌘B, ⌘Z, ⌘A, ⌘F ...), not only save/close/quit, so those write early too | rendered-editing#2.5 ("WHEN a key is pressed with ⌘ held"; the delta says this on purpose) |
| units/markdown-editing/src/Resources/editor.js:96-100 | The listener has no editable check; in a read-only view `syncTimer` is null, so it does nothing | rendered-editing#2.5 (no write when nothing waits) |
| units/markdown-editing/tests/audit/rendered-editing/MS2RenderedEditingWaitingEdit.swift | New audit tests citing 2.5: ⌘S/⌘W/⌘Q, ⇧⌘S/⌥⌘W, ⌘C example, no second write, nothing typed, after write, type-and-delete, whole-document write, no-⌘ keys, 100-case property; two disabled BACKLOG tests (file saved; close/quit) | rendered-editing#2.5 |
| units/help/src/VersionHistory.swift:35 | New bullet in the 2.1 section about ⌘S/⌘W/⌘Q after typing | help#4.4 (content of a release section; see help findings) |
| units/help/src/GuideContent.swift:127 | One sentence added under "How syncing works" | help#2.5 (prose is content; see help findings) |
| README.md | What's new line; "How it works" sentence on writing at once at ⌘ | none (documentation, as CLAUDE.md asks) |
| specs/rendered-editing/requirements.md, deltas/MS-2-add.md | Clause 2.5 added; delta | process |

## Flags
- FLAG (evidence weaker than clause) `units/markdown-editing/tests/audit/rendered-editing/MS2RenderedEditingWaitingEdit.swift:203-211`: the clause's outcome is the file saved with the edit, and the window closing or the app quitting without losing it. The two tests that would see that are `.disabled("BACKLOG: needs a UI scenario test")`. The running tests prove only that the page posts the Markdown on a ⌘ `keydown` it is given. They would still pass if WebKit gave the key to the menus before the page, which is the claim the delta relies on, or if the sink did not reach the document before a save. Suggest: keep the BACKLOG visible at the gate, or add the UI scenario.
- FLAG (outside radius, minor) `units/help/src/VersionHistory.swift`, `units/help/src/GuideContent.swift`, `README.md`: outside `markdown-editing` and `rendered-pane`. The delta's "Expected radius" names all three, so this is declared; recorded for completeness.
- No flag (untagged): `editor.js` carries a tag for 2.5. No tombstone: the new tests and tag cite only 2.5, which is live.
- No flag (no clause): the ⌘ keys other than save/close/quit writing early is named in the delta and covered by the clause wording.

## Open
- 2.5 says "WHEN a key is pressed with ⌘ held". Is ⌘ alone (the modifier keydown, `key: "Meta"`) also meant to write? The listener fires on it too, since `metaKey` is true on that event. Harmless, but the clause doesn't say.
- ⌘B and other formatting commands (4.3): the early write happens in the capture phase, before the command changes the page, then the command schedules its own write. Intended? The delta says "what the pane would have written had the user paused", so I read it as yes.
- Both audit tests dispatch a synthetic `KeyboardEvent` through `__b2.key`; the clause's order claim (page before app menus) is in the delta's Why only, not a clause.
