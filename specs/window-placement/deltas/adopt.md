---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 3
emergency: false
---
**Why:** adopting existing behaviour. These clauses describe release 1.7's `WindowPlacement.swift` (placement,
the ask sheet, one-off placements, the + button, the tabbing identifier and its one-time migration) and
`OpenCommands` in `AppCommands.swift`, including the stored "OpenDocumentsIn", "TabBarSettingMigrated" and
AppKit's "NSWindowTabbingShoudShowTabBarKey-MarkdownStudio.Document".

**Expected radius:** window-placement. Consumers: app/ (File menu, launch, each window's setup). Its environment
is wired by app/ from document-window's registry (`frontDocumentWindow(excluding:)`) and document-files'
readable types.

**Open questions:**

1. **New untitled documents are placed too (2.1).** ⌘N with Ask Each Time and a window open shows "Open “this
   document” in a new tab or a new window?". The wording speaks of opening; intended?
2. **The 1.5-second launch window (3.1)** is a guess at when restoration is done. A document opened from Finder
   within 1.5 s of launch, with a restored window present, is left where AppKit puts it, whatever the choice.
3. **One-off choices with no new window (4.2):** a one-off choice is consumed by the next window even when that
   window is left as is (no other window yet, or still launching). For Open in New Tab… with nothing open, the
   first file opens in a window, as expected.
4. **A window that never appears on screen** within about 3 seconds is neither arranged nor asked about (2.1).
5. **The ask sheet appears on the new window**, which AppKit may already have tabbed; answering New Window then
   moves it out.
