# Findings: clear-rewrite-backward-1 (develop...HEAD) · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| units/file-path-display/src/PathFitting.swift:8-14,17-19 | Display path with real home as "~", only inside it | file-path-display#1.1 |
| PathFitting.swift:22-38 | Whole path, else "…/" + trailing names, else file name | file-path-display#2.1 |
| PathFitting.swift:41-43; PathTitle.swift:85,114-116 | Tab title fitted by same rule, system font, share of tab bar less 64 | file-path-display#2.2 |
| PathTitle.swift:109-112,124-129 | Window title fitted in title-bar font to title area less 70 (min 80), else 40% of window | file-path-display#2.3 |
| PathTitle.swift:54-67,91-94 | Refit on resize, tab count, file or setting change; put title back after the system resets it | file-path-display#2.4 |
| PathTitle.swift:101-106 | File name alone while the setting is off | file-path-display#2.5 |
| PathTitle.swift:97-98 | Untitled documents keep the system title | file-path-display#2.6 |
| FilePathDisplayUnit.swift:11-23 | Setting for every window, default on, stored under ShowFilePathInTitle / ShowStatusBar | file-path-display#3.1, #4.3 |
| FilePathDisplayUnit.swift:54-65 | Toolbar toggle, symbol, highlight, two help tags | file-path-display#3.2 |
| FilePathDisplayUnit.swift:72 | View ▸ Show File Path in Title, checked, no shortcut | file-path-display#3.3 |
| FilePathDisplayUnit.swift:28-50; PathFitting.swift:45-47 | Status bar: 28 pt, folder symbol, whole path or "Not saved yet", selectable, middle truncation, help = text | file-path-display#4.1 |
| FilePathDisplayUnit.swift:43 | Accessory at the right end | file-path-display#4.2 |
| FilePathDisplayUnit.swift:73-74 | View ▸ Show Status Bar (⌘/) | file-path-display#4.3 |
| app/DocumentWindowView.swift:62-65 | Status bar shown per setting, fed the file URL so it follows save/rename/move | file-path-display#4.3, #4.4 |
| app/DocumentWindowView.swift:69,111 | Toggle in toolbar; title updater background | file-path-display#3.2, #2.1 |
| app/AppCommands.swift:74 | Menu items placed in View menu | file-path-display#3.3, #4.3 |
| app/AppServices.swift:62 | One settings object for the app | file-path-display#3.1 |

## Flags
- FLAG (evidence weaker than clause) `units/file-path-display/tests/audit/file-path-display/DisplayPath.swift:238,246,254` and `StatusBar.swift:60`: file-path-display#2.4, #2.5, #2.6 and #4.2 have only disabled BACKLOG tests, so no enabled evidence.
- FLAG (evidence weaker than clause) `DisplayPath.swift:210,227`, `StatusBar.swift:50,88,109`, `Settings.swift:63,80,95`: for 2.2, 2.3, 4.1, 4.3, 4.4, 3.1, 3.2, 3.3 the enabled tests cover the pure functions and stored values; the AppKit parts (tab font, title-area width, status bar height and selection, toggle highlight, menu checkmark, every-window effect) are in disabled tests.

## Open
- 2.2: when no tab bar view is found, `PathTitle.swift:82` falls back to the window's frame width as the tab bar's width. The clause is silent; add a clause or confirm.
- 2.1 vs `PathFitting.swift:32-36`: the loop stops at the first suffix that does not fit; with a proportional font a longer suffix cannot fit when a shorter one does not, so this matches "as many as fit". No action unless the measure can be non-monotonic.
