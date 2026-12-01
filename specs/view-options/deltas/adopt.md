---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 3
emergency: false
---
**Why:** adopting existing behaviour. These clauses describe release 1.7's zoom (`ViewZoom.swift`, the zoom
buttons in `ContentView.swift`, the View menu items in `ScrollCommands`) and Dark Mode (`AppAppearance.swift`),
including the stored "ViewZoom" and "AppAppearance" values, which must keep reading after the upgrade.

**Expected radius:** view-options. Consumers: app/ (toolbar, View menu, launch), source-pane (font size =
`ViewZoomSettings.baseSourceFontSize` × zoom), rendered-pane (page zoom), help (renders at the zoom),
linked-scrolling (`PinchToZooming.isPinching`, wired by app/ into the linked-scrolling factory's `isPinching`).

**Open questions:**

1. **⌘= for Zoom In.** The guide's shortcut table says "⌘+ (or ⌘=)", but the menu item's key equivalent is "+";
   whether ⌘= reaches it depends on AppKit's key matching. The clause (2.5) says ⌘+ only. Should ⌘= be a
   promised shortcut?
2. **A cancelled pinch keeps its zoom (3.4).** AppKit sends cancelled when a pinch is interrupted; the code treats
   it like ended and stores the zoom reached. Reverting to the start zoom might be expected.
3. **A stored zoom outside 70–300%** (written by hand or an older build) is used as is (1.2), and Zoom In/Out
   then step to the nearest level. Pinch clamps to the levels. No change proposed.
4. **The View menu's zoom items are always enabled** (2.5), while the toolbar's buttons disable at the limits
   (2.6). Menus don't observe the zoom reliably, so this was deliberate.
5. **Pinch events are taken from every window of the app** (3.1), including ones with no text, where the pinch
   does nothing visible but still changes the stored zoom when it ends.
