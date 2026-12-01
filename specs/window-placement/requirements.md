---
clear: 1.2
spec: window-placement
tier: 3
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [window-placement]
evidence: tests/audit/window-placement/
run: "cd units && swift test --filter 'WindowPlacementAudit'"
setup: none
---

# Window placement

Whether a newly opened document goes in a new tab or a new window, the tab bar's + button, and the tabbing
identifier that keeps View ▸ Show Tab Bar remembered. Entry point: `WindowPlacementUnit`
(`WindowPlacementEntryPoint`). Stored keys and the tabbing identifier are in
`units/window-placement/contract/WindowPlacementContract.swift`.

### Requirement 1: Open Documents In

- [1.1] THE File menu SHALL have an "Open Documents In" submenu (after the New and Open items) with the choices Ask
  Each Time, New Tab, New Window and System Setting, in that order, the current one checked; the choice SHALL be
  stored in user defaults under "OpenDocumentsIn" as "ask", "tab", "window" or "system", with a missing or
  unknown value meaning Ask Each Time.
  - Must not: offer the choices in another order, or fail to read a value stored by release 1.7.
  - Example: "OpenDocumentsIn" missing → Ask Each Time; "tab" → New Tab; "sideways" → Ask Each Time.
  - Example: choosing New Window stores "window".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.2] WHEN a new document window appears (a document opened, or a new untitled document) and no other document
  window is visible, THE Window_Placement SHALL leave it where AppKit put it, whatever the choice.
  - Must not: ask where the first document goes.
  - Example: no windows open, Ask Each Time, open `a.md` → it opens in a window with no sheet.
  - Example: `arrangement(forNewWindow:hasOtherDocumentWindow: false)` → `.leaveAsIs`.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.3] WHEN a new document window appears while another document window is visible and the choice is New Tab, THE
  Window_Placement SHALL make it a tab of the frontmost other visible document window and bring it to the front
  (if AppKit already put it there, it's left as is).
  - Must not: join a window that isn't a document window, or a hidden one.
  - Example: `b.md` opened with `a.md`'s window in front → `b.md` is a new tab beside `a.md`, selected.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.4] WHEN a new document window appears while another document window is visible and the choice is New Window,
  THE Window_Placement SHALL give it a window of its own (moving it out of a tab bar if AppKit tabbed it) and
  bring it to the front.
  - Must not: leave the new window in the other window's tab bar.
  - Example: with System Settings preferring tabs, New Window → `b.md` still opens in its own window.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.5] WHEN the choice is System Setting, THE Window_Placement SHALL leave every new window where AppKit puts it
  (System Settings ▸ Desktop & Dock ▸ "Prefer tabs when opening documents").
  - Must not: move or re-tab the window.
  - Example: `arrangement(…)` with placement `.system` → `.leaveAsIs`.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.6] THE Window_Placement SHALL decide each window once, however often it's asked to place it.
  - Must not: ask twice, or move a window the user has since rearranged.
  - Example: `place(w)` called twice for the same window → one arrangement, one sheet at most.
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 2: Ask Each Time

- [2.1] WHEN a new document window appears while another document window is visible and the choice is Ask Each
  Time, THE Window_Placement SHALL, once the window is on screen, show a sheet on it with the message "Open
  “<file name>” in a new tab or a new window?" ("this document" when it has no file), the text "You can change
  this later in File ▸ Open Documents In.", the buttons New Tab and New Window, and an "Always do this" checkbox,
  unticked.
  - Must not: show the sheet for a window that never appears on screen (waiting a few seconds at most).
  - Example: opening `b.md` → "Open “b.md” in a new tab or a new window?".
  - Example: File ▸ New → "Open “this document” in a new tab or a new window?".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.2] WHEN the sheet is answered, THE Window_Placement SHALL arrange the window as New Tab (1.3) or New Window
  (1.4), and, when "Always do this" is ticked, store that answer as the Open Documents In choice.
  - Must not: change the stored choice when the checkbox is unticked.
  - Example: `answerAsk(.newTab, alwaysDoThis: true)` → `.tab`, and "OpenDocumentsIn" = "tab".
  - Example: `answerAsk(.newWindow, alwaysDoThis: false)` → `.window`, "OpenDocumentsIn" unchanged.
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 3: Restored windows

- [3.1] WHILE the app is launching, until 1.5 seconds after it has finished launching, THE Window_Placement SHALL
  leave every new document window where AppKit put it, so windows restored from the last session keep their
  arrangement.
  - Must not: ask about, or re-tab, restored windows.
  - Example: relaunch with three tabs restored, Ask Each Time → three tabs, no sheet.
  - Example: before `launchDidSettle()`, `arrangement(…, hasOtherDocumentWindow: true)` with placement `.tab` →
    `.leaveAsIs`.
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 4: Open in New Tab / Open in New Window

- [4.1] THE File menu SHALL have "Open in New Tab…" (⌥⌘O) and "Open in New Window…" after its New items; each SHALL
  show the open panel (the readable types of document-files#3.1, several files allowed) and open each chosen file
  as a new tab (1.3) or in a new window (1.4), whatever the Open Documents In choice, without asking.
  - Must not: show the Ask Each Time sheet for these files.
  - Example: Ask Each Time, Open in New Tab… with `b.md` and `c.md` → two new tabs in the front window, no sheet.
  - Example: cancelling the panel → nothing opens and nothing is remembered.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [4.2] THE Window_Placement SHALL use one-off choices (from 4.1, 5.2 and 5.3) for the next new document windows,
  one each, oldest first, before falling back to the Open Documents In choice; a window takes its one-off choice
  even when it is then left as is (1.2, 3.1).
  - Must not: let one one-off choice place two windows.
  - Example: one-off [tab, window] queued, placement Ask → first window `.tab`, second `.window`, third `.ask`.
  - Example: one-off [tab] queued, no other document window → the window is left as is and the queue is empty.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [4.3] WHEN a file chosen in 4.1 opens no new window (it's already open, or can't be opened), THE Window_Placement
  SHALL drop its one-off choice.
  - Must not: apply that choice to a later, unrelated window.
  - Example: Open in New Window… with `a.md`, already open → `a.md`'s window comes forward; a later ⌘N document
    follows the Open Documents In choice.
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 5: The tab bar's + button

- [5.1] WHEN the + button at the end of a document window's tab bar is clicked, THE Window_Placement SHALL show a
  sheet on that window with the message "New Tab", the text "Create a new document, or open existing documents in
  new tabs?" and the buttons New Document, Open… and Cancel.
  - Must not: create an untitled document straight away (AppKit's default).
  - Example: click + → the sheet, and no new document yet.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [5.2] WHEN New Document is chosen, THE Window_Placement SHALL create a new untitled document as a new tab (one-off
  choice New Tab).
  - Must not: open the untitled document in a new window.
  - Example: `answerNewTab(.newDocument)` → a new untitled tab in the front window.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [5.3] WHEN Open… is chosen, THE Window_Placement SHALL act as Open in New Tab… (4.1); WHEN Cancel is chosen, it
  SHALL do nothing.
  - Must not: open anything on Cancel.
  - Example: `answerNewTab(.cancel)` → no panel, no document.
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 6: Tabbing identifier

- [6.1] THE Window_Placement SHALL give every document window the tabbing identifier "MarkdownStudio.Document",
  so AppKit remembers View ▸ Show Tab Bar for documents of every type, across releases.
  - Must not: use SwiftUI's default identifier, which changes with the app's document types.
  - Example: after `configureTabbing(of: w)`, `w.tabbingIdentifier` = "MarkdownStudio.Document".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [6.2] WHEN the app launches and "TabBarSettingMigrated" isn't true, THE Window_Placement SHALL set it to true
  and, if any user-defaults key starting "NSWindowTabbingShoudShowTabBarKey-SwiftUI-DocumentGroup" holds true,
  set "NSWindowTabbingShoudShowTabBarKey-MarkdownStudio.Document" to true; it SHALL NOT change anything once
  "TabBarSettingMigrated" is true.
  - Must not: hide a shown tab bar, remove any key, or run the migration twice.
  - Example: {"NSWindowTabbingShoudShowTabBarKey-SwiftUI-DocumentGroup-x": true} → the new key true, migrated true.
  - Example: {} → migrated true, the new key absent.
  - Example: {"TabBarSettingMigrated": true, old key true} → unchanged; the new key stays absent.
  - Example: {old key false} → migrated true, the new key absent.
  - Decided: 2026-12-01. Adopted from release 1.7.
