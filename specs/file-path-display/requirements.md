---
clear: 1.2
spec: file-path-display
tier: 3
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [file-path-display]
evidence: tests/audit/file-path-display/
run: "cd units && swift test --filter 'FilePathDisplayAudit'"
setup: none
---

# File path display

Where a document's file lives, shown in the window title, its tab and the status bar. Entry point:
`FilePathDisplayUnit` (`FilePathDisplayEntryPoint`). Stored keys are in
`units/file-path-display/contract/FilePathDisplayContract.swift`. Text widths are measured by a function the caller
passes, so evidence can measure in characters.

### Requirement 1: The display path

- [1.1] THE Path_Display SHALL show a file's whole path with the user's home folder (their real home, not the
  app's sandbox container) replaced by "~", only when the file is inside it.
  - Must not: abbreviate a folder that merely starts with the home folder's name, or the sandbox container's path.
  - Example: home "/Users/sam", "/Users/sam/Notes/a.md" → "~/Notes/a.md".
  - Example: home "/Users/sam", "/Users/samantha/a.md" → "/Users/samantha/a.md".
  - Example: "/Volumes/Disk/a.md" → "/Volumes/Disk/a.md".
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 2: Title and tab

- [2.1] WHILE Show File Path is on, THE Path_Display SHALL title a saved document's window with the longest form of
  its display path that fits the room the title has: the whole path; else "…/" followed by as many whole trailing
  names (folders and the file name) as fit; else the file name alone, even if that doesn't fit.
  - Must not: cut a folder name in part, or drop the file name.
  - Example (width in characters): "~/Projects/Notes/todo.md", width 30 → "~/Projects/Notes/todo.md".
  - Example: same path, width 20 → "…/Notes/todo.md"; width 12 → "…/todo.md"; width 5 → "todo.md".
  - Example: "/Volumes/Disk/a.md", width 10 → "…/a.md".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.2] WHILE Show File Path is on, THE Path_Display SHALL title the window's tab by the same rule (2.1), measured
  in the system font, with the room each tab has: an equal share of the tab bar's width less 64 points.
  - Must not: give a tab a title fitted to the whole window's width.
  - Example: `tabTitleWidth(tabBarWidth: 900, tabCount: 3)` → 236.
  - Example: `tabTitleWidth(tabBarWidth: 900, tabCount: 1)` → 836.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.3] THE window's title SHALL be fitted (2.1) in the title bar's font to the width of the title area less the
  document icon and its menu (70 points, and at least 80 points), or to 40% of the window's width when there's no
  title area.
  - Must not: fit the title to the whole window's width when the title area is known.
  - Example: a narrow window shows "…/todo.md" where a wide one shows "~/Projects/Notes/todo.md".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.4] WHEN the window is resized, a tab is added to or removed from its tab bar, the document's file changes
  (saved, renamed or moved), or Show File Path is turned on or off, THE Path_Display SHALL fit the title and the
  tab's title again; and WHEN the document system resets the window's title (such as after saving), THE
  Path_Display SHALL put its title back.
  - Must not: leave a title fitted to an old width, tab count or path.
  - Example: a second tab joins the window → the first tab's title is shortened to fit half the tab bar.
  - Example: after ⌘S the title still shows the path, not just the file name.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.5] WHILE Show File Path is off, THE Path_Display SHALL title the window and its tab with the file name alone.
  - Must not: show any folder in the title or tab while the setting is off.
  - Example: "~/Projects/Notes/todo.md" → "todo.md" in the title and the tab.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.6] WHILE a document has no file, THE Path_Display SHALL leave the window's and tab's titles to the document
  system ("Untitled", "Untitled 2", …).
  - Must not: show "Not saved yet" or a path in the title of an untitled document.
  - Example: File ▸ New → "Untitled".
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 3: The Show File Path setting

- [3.1] THE Show File Path setting SHALL apply to every window, be on unless turned off, and be stored in user
  defaults under "ShowFilePathInTitle" (Bool) so it's remembered.
  - Must not: keep the setting per window or forget it at relaunch.
  - Example: "ShowFilePathInTitle" missing → on; set false → every window shows file names only.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [3.2] THE document window's toolbar SHALL have a Show File Path toggle button (an arrow turning down and right,
  `arrow.turn.down.right`), highlighted while on, with the help tag "Hide the file's folder path in the title and
  tabs" while on and "Show the file's folder path in the title and tabs" while off.
  - Must not: show the button unhighlighted while the path is shown.
  - Example: clicking it while on → off, the button unhighlighted, titles show file names.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [3.3] THE View menu SHALL have a "Show File Path in Title" item, checked while the setting is on, that toggles it,
  with no shortcut.
  - Must not: show the item unchecked while the setting is on.
  - Example: with the setting on, View ▸ Show File Path in Title → off, unchecked.
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 4: The status bar

- [4.1] WHILE the status bar is shown, THE Status_Bar SHALL run along the bottom of each document window (28 points
  high) with a folder symbol and the document's whole display path (1.1), or "Not saved yet" for a document with
  no file, the text selectable and copyable, cut in the middle only when it doesn't fit, with the whole text as
  its help tag.
  - Must not: shorten the path from the front as the title does.
  - Example: `statusBarText(for: "/Users/sam/Notes/a.md", homeDirectory: "/Users/sam")` → "~/Notes/a.md".
  - Example: `statusBarText(for: nil, …)` → "Not saved yet".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [4.2] THE Status_Bar SHALL show the controls given to it (the Revert menu, document-files#7.1) at its right end.
  - Must not: show the accessory on the left, or hide the path to make room for it.
  - Example: a changed document → "~/Notes/a.md" on the left, Revert on the right.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [4.3] THE View menu SHALL have a "Show Status Bar" item (⌘/), checked while the status bar is shown, that shows
  or hides it in every window; the setting SHALL be on unless turned off and stored in user defaults under
  "ShowStatusBar" (Bool).
  - Must not: hide the status bar in only the front window.
  - Example: ⌘/ with two windows open → both lose their status bar; relaunch → still hidden.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [4.4] WHEN a document's file is saved, renamed or moved, THE Status_Bar SHALL show the new path.
  - Must not: keep showing the old path or "Not saved yet" after the file changes.
  - Example: an untitled document saved as "~/a.md" → "Not saved yet" becomes "~/a.md".
  - Decided: 2026-12-01. Adopted from release 1.7.
