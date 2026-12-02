# Findings: clear-rewrite-backward-1 (develop...HEAD) · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| units/window-placement/src/WindowPlacement.swift:23-32; WindowPlacementUnit.swift:8-21 | Open Documents In picker, stored under OpenDocumentsIn, unknown = ask | window-placement#1.1 |
| WindowPlacement.swift:51 | No other document window: leave as is | window-placement#1.2 |
| WindowPlacement.swift:56,99-104 | Tab: add as selected tab of frontmost other visible document window | window-placement#1.3 |
| WindowPlacement.swift:57,105-108 | Window: move out of tab bar and front | window-placement#1.4 |
| WindowPlacement.swift:58 | System: leave as is | window-placement#1.5 |
| WindowPlacement.swift:48,61,73 | Decide each window once | window-placement#1.6 |
| WindowPlacement.swift:84-96,111-123 | Wait for window to be visible (up to ~3 s), sheet with message, text, buttons, unticked checkbox | window-placement#2.1 |
| WindowPlacement.swift:65-69,120-122 | Answer arranges; store choice only when ticked | window-placement#2.2 |
| WindowPlacement.swift:42-44,51; app/AppDelegate.swift:20-24; WindowPlacementUnit.swift:24 | Leave windows alone until 1.5 s after launch | window-placement#3.1 |
| WindowPlacementUnit.swift:12-14; WindowPlacement.swift:132-142; app/WindowPlacementEnvironment.swift:24-30 | Open in New Tab… (⌥⌘O) / New Window…: panel, several files, no sheet | window-placement#4.1 |
| WindowPlacement.swift:37,49,126-129 | One-off queue, oldest first, consumed even when window left as is | window-placement#4.2 |
| WindowPlacement.swift:138-140; app/WindowPlacementEnvironment.swift:32-39 | Drop one-off choice when no new window opens | window-placement#4.3 |
| NewTabResponder.swift:19-35; WindowPlacement.swift:148-156 | + button shows New Tab sheet instead of creating a document | window-placement#5.1 |
| WindowPlacement.swift:160 | New Document: untitled doc as new tab | window-placement#5.2 |
| WindowPlacement.swift:161-162 | Open…: as Open in New Tab; Cancel: nothing | window-placement#5.3 |
| WindowPlacementUnit.swift:33-35; app/DocumentWindowView.swift:114 | Tabbing identifier "MarkdownStudio.Document" | window-placement#6.1 |
| WindowPlacementUnit.swift:39-47; app/AppDelegate.swift:14 | One-time tab bar setting migration | window-placement#6.2 |
| app/WindowPlacementEnvironment.swift:16-22 | Front other document window, new document through AppKit | window-placement#1.3, #5.2 |
| app/DocumentWindowView.swift:118-119 | Place window and hook + button when its content appears | window-placement#1.2, #5.1 |

## Flags
- FLAG (no clause) `units/window-placement/src/WindowPlacement.swift:80-82,100`: sets the new window's `tabbingMode` to `.preferred` or `.disallowed` before it shows and back to `.automatic` afterwards. 1.3/1.4 say the result (tab, own window), not this steering.
- FLAG (no clause) `WindowPlacement.swift:89`: an extra 100 ms pause after the window is visible, before arranging. 2.1/1.3/1.4 name no such delay.
- FLAG (evidence weaker than clause) `units/window-placement/tests/audit/window-placement/OpenDocumentsIn.swift:73,127,144,206`, `LaunchAndOneOff.swift:53,116,223`, `AskEachTime.swift:33`: window-placement#1.1, 1.3, 1.4, 1.6, 3.1, 4.1, 5.1, 2.1 have enabled tests only for the pure arrangement/answer logic; the menu order and check, the actual tabbing, the one-sheet-only behaviour of `place`, the sheet text and checkbox, the open panel and the + sheet are in disabled tests and would survive being broken.

## Open
- 1.1/4.1: "after the New and Open items": the code puts all three items in `CommandGroup(after: .newItem)` (AppCommands.swift:119), which may land before the system's Open items. Check in the running app.
- 1.2: "no other document window is visible" is decided from `frontDocumentWindow(excluding:)` at `place` time, which runs when the content appears (before the window may be visible). Same intent?
