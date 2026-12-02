---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 3
emergency: false
---
**Why:** adopting existing behaviour. These clauses describe release 1.7's path in the window title and tab
(`PathTitle.swift`), the status bar (`PathStatusBar`), the toolbar's Show File Path button (`ContentView.swift`)
and the View menu items (`ScrollCommands`), including the stored "ShowFilePathInTitle" and "ShowStatusBar" values.

**Expected radius:** file-path-display. Consumers: app/ (window content, toolbar, View menu), document-files (the
Revert menu is passed in as the status bar's accessory).

**Open questions:**

1. **"…/" with the whole path.** When the whole path doesn't fit, the candidates never include the leading "~" or
   "/", so the longest one, "…/Projects/Notes/todo.md", can be as long as the whole "~/Projects/Notes/todo.md"
   and then never fits either. Harmless, recorded.
2. **Title width (2.3)** comes from AppKit's private title-bar views (found by class name); when they aren't
   found it falls back to 40% of the window's width. This reaches into AppKit internals, which the rules forbid
   ("no reflection-based dispatch"): the builder may need another way to measure the title's room. The clause
   describes the result, not the mechanism.
3. **Untitled documents (2.6)** keep the system's title, so Show File Path has no effect on them until saved.
4. **Status bar height** (28 points) is in the clause only as a description; no evidence is expected for it.
