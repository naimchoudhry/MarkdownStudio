# Findings: clear-rewrite-backward-3 · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

Reviewed: units/linked-scrolling/src/{LinkedScrollingUnit,ScrollLinkButton,ScrollSync}.swift, and the scroll code in units/source-pane/src/SourceEditor.swift.

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| ScrollLinkButton.swift:18-44 | Toggle (symbol, highlighted when linked), options menu (chevron.down, no indicator, help tag) | linked-scrolling#1.1 |
| ScrollLinkButton.swift:23-25 | Toggle help tags for linked / independent with anchor name | linked-scrolling#1.2 |
| ScrollLinkButton.swift:27-41 | "When Linking, Align To" picker, divider, two "Now" align buttons named for source | linked-scrolling#1.3 |
| LinkedScrollingUnit.swift:22-28 | View menu items and shortcut | linked-scrolling#1.4 |
| ScrollSync.swift:75-78 | Align does nothing unless both panes exist; toggle changes stored setting regardless | linked-scrolling#1.5 |
| ScrollSync.swift:36, 41-46 | Read/write "ScrollSyncLinked"; default off | linked-scrolling#2.1 |
| ScrollSync.swift:17-19, 37 | Read/write anchor as markdown/rendered, unknown means source | linked-scrolling#2.2 |
| LinkedScrollingUnit.swift:7-10 | One controller per make call; independent state | linked-scrolling#2.3 |
| ScrollSync.swift:45 | Turning linking on aligns once to the anchor | linked-scrolling#3.1 |
| ScrollSync.swift:17-19 | Anchor change stored, no scroll | linked-scrolling#3.2 |
| ScrollSync.swift:75-89 | Align reads leader's line, scrolls the other, 300 ms leader hold keeping a longer one | linked-scrolling#3.3 |
| ScrollSync.swift:98-105 | Follow while linked, echo suppression by leader window, ignored during pinch | linked-scrolling#4.1-4.3 |
| ScrollSync.swift:68-72 | hold(leader:for:) never shortens | linked-scrolling#4.4 |
| SourceEditor.swift:204-207 | Outside edit holds rendered as leader for 500 ms | linked-scrolling#4.5 |
| ScrollSync.swift:54-65 | Source pane re-registering gives rendered the lead for 1 s | linked-scrolling#5.1 |
| ScrollSync.swift:108-113 | Re-render aligns rendered to source while linked unless rendered leads | linked-scrolling#6.1 |
| SourceEditor.swift:363-394 | Source line report and scroll with fractions, clamped | linked-scrolling#7.1, #7.2 |
| SourceEditor.swift:330-338 | Reports only user vertical scrolls while linked | linked-scrolling#7.3 |

## Flags
- FLAG (evidence weaker than clause) `units/linked-scrolling/tests/audit/linked-scrolling/DLinkedScrollingSettingsTests.swift:133, 140, 147`: linked-scrolling#1.1, #1.2, #1.3 (everything ScrollLinkButton.swift draws: symbols, help tags, menu titles) have only disabled BACKLOG tests.

## Open
- ScrollSync.swift:83-88 runs each alignment as a queued async task (the follower scrolls after the leader's line is read asynchronously). No clause mentions ordering or the delay; fine as an implementation of "scroll once"?
- 3.1 says only "align once"; the code (via align) also makes the anchor the leader for 300 ms when linking is turned on, and renderedPaneDidReload (6.1) does the same through align. 3.3 gives the hold only for the Align commands. Intended?
