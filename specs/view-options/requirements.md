---
clear: 1.2
spec: view-options
tier: 3
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [view-options]
evidence: tests/audit/view-options/
run: "cd units && swift test --filter 'ViewOptionsAudit'"
setup: none
---

# View options

The app-wide text zoom (menu, toolbar, pinch) and Dark Mode. Entry point: `ViewOptionsUnit`
(`ViewOptionsEntryPoint`). Stored keys and values are in `units/view-options/contract/ViewOptionsContract.swift`.
Applying the zoom to each pane is the panes' job (source-pane, rendered-pane); this spec owns the value.

### Requirement 1: The zoom value

- [1.1] THE View_Zoom SHALL be one zoom for the whole app, used by both panes of every document window, the guide
  and the Version History window, stored in user defaults under "ViewZoom" as a Double (1.0 is 100%) and
  remembered across launches.
  - Must not: keep a separate zoom per window or per document.
  - Example: zoom in once in one window → every open window and the guide show 110%.
  - Example: quit at 150% and relaunch → 150%.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.2] WHEN no zoom is stored, or the stored value is zero or negative, THE View_Zoom SHALL be 100%.
  - Must not: show text at 0% or a negative size.
  - Example: "ViewZoom" missing → `zoom` 1.0; "ViewZoom" = -2 → 1.0; "ViewZoom" = 1.37 → 1.37.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.3] THE View_Zoom SHALL step between the levels 70%, 80%, 90%, 100%, 110%, 125%, 150%, 175%, 200%, 250% and
  300% (`ViewZoomSettings.levels`), and stay within 70% to 300% except for a value stored by something else.
  - Must not: zoom below 70% or above 300% from any command or pinch.
  - Example: `ViewZoomSettings.levels.first` = 0.7, `.last` = 3.0.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [1.4] THE View_Zoom SHALL describe a zoom as a whole percentage, rounded to the nearest (halves away from zero),
  followed by "%".
  - Must not: show decimals, or truncate instead of rounding.
  - Example: 1.0 → "100%"; 0.7 → "70%"; 1.125 → "113%"; 1.25 → "125%".
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 2: Zoom commands

- [2.1] WHEN Zoom In is chosen, THE View_Zoom SHALL move to the smallest level more than 0.001 above the current
  zoom, or to 300% when there is none.
  - Must not: skip a level, or go above 300%.
  - Example: 1.0 → 1.1; 1.13 (after a pinch) → 1.25; 2.5 → 3.0; 3.0 → 3.0.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.2] WHEN Zoom Out is chosen, THE View_Zoom SHALL move to the largest level more than 0.001 below the current
  zoom, or to 70% when there is none.
  - Must not: skip a level, or go below 70%.
  - Example: 1.0 → 0.9; 1.13 → 1.1; 0.8 → 0.7; 0.7 → 0.7.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.3] WHEN Actual Size is chosen, THE View_Zoom SHALL set the zoom to exactly 100%.
  - Must not: leave the zoom at a near value such as 0.999.
  - Example: 2.5 → 1.0; 1.0 → 1.0.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.4] THE View_Zoom SHALL report Zoom In as possible while the zoom is below 300% by more than 0.001, and Zoom
  Out while it is above 70% by more than 0.001.
  - Must not: report Zoom In possible at 300% or Zoom Out possible at 70%.
  - Example: 3.0 → `canZoomIn` false, `canZoomOut` true; 0.7 → `canZoomIn` true, `canZoomOut` false;
    2.9995 → `canZoomIn` false.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.5] THE View menu SHALL have Zoom In (⌘+), Zoom Out (⌘−) and Actual Size (⌘0), in that order, first among the
  app's View items (see document-window#5.6), always enabled; at a limit the command leaves the zoom where it is.
  - Must not: need a document window to be open.
  - Example: at 300%, ⌘+ → still 300%, no error.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [2.6] THE document window's toolbar SHALL have a Zoom control group of two buttons, Zoom Out (smaller-A symbol
  `textformat.size.smaller`) then Zoom In (larger-A `textformat.size.larger`), each disabled at its limit (2.4),
  with the help tags "Zoom Out (⌘−) — currently <percentage>" and "Zoom In (⌘+) — currently <percentage>".
  - Must not: show a stale percentage after the zoom changes.
  - Example: at 125% the Zoom In help tag reads "Zoom In (⌘+) — currently 125%".
  - Example: at 70% Zoom Out is disabled and Zoom In enabled.
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 3: Pinch to zoom

- [3.1] WHEN the user pinches on the trackpad in any of the app's windows, THE Pinch_Zoom SHALL handle the magnify
  events itself (they aren't passed on to the window's views) and zoom the text as 3.2 to 3.4 say.
  - Must not: let the web views or text views apply their own magnification.
  - Example: pinching over the rendered pane zooms both panes; the web view's own page magnification stays 1.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [3.2] WHEN a pinch begins (an event with phase began, or any event while no pinch is in progress), THE
  Pinch_Zoom SHALL take the stored zoom as the pinch's start and a factor of 1; each event SHALL multiply the
  factor by (1 + magnification), clamped so that start × factor stays within 70% to 300%.
  - Must not: go past a limit, however far the user pinches.
  - Example: start 1.0, events +0.1 (began) and +0.1 (changed) → factor 1.21.
  - Example: start 2.5, event +0.5 (began) → factor 1.2 (300%).
  - Example: start 1.0, event −0.5 (began) → factor 0.7.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [3.3] WHILE a pinch is in progress, THE Pinch_Zoom SHALL magnify the window's source-pane text views and rendered
  web views as images by the factor, about the pinch point (or the nearest point to it inside a pane it isn't
  over), and SHALL NOT store the zoom or lay the text out again until the pinch ends.
  - Must not: re-lay out the panes' text on every event.
  - Example: during a pinch the stored "ViewZoom" stays at the start value.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [3.4] WHEN a pinch ends (phase ended or cancelled, after applying that event's magnification), THE Pinch_Zoom
  SHALL store start × factor, set to exactly 100% when it's less than 0.04 away from 100%, otherwise rounded to a
  whole percentage; then remove the magnification without animation once the panes are laid out at the new zoom.
  - Must not: leave the panes magnified, or store a fractional percentage.
  - Example: start 1.0, factor 1.21 → 1.21.
  - Example: start 1.0, factor 0.97 → 1.0; factor 1.03 → 1.0; factor 1.05 → 1.05.
  - Example: start 1.0, factor 1.234 → 1.23.
  - Example: a cancelled pinch also stores its zoom.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [3.5] THE Pinch_Zoom SHALL report `isPinching` true from a pinch's first event until shortly after it ends, once
  the panes have been laid out at the new zoom (no more than half a second), and false otherwise.
  - Must not: report false while the panes are still magnified (linked scrolling would take their scrolling for
    the user's; see linked-scrolling).
  - Example: before any pinch → false; after a began event → true; 0.5 s after the ended event → false.
  - Decided: 2026-12-01. Adopted from release 1.7.

### Requirement 4: Dark Mode

- [4.1] THE App_Appearance SHALL offer three choices, On (always dark), System Default (follows System Settings ▸
  Appearance) and Off (always light), applied at once to every window of the app, including the guide, the open
  panel and the rendered web pages' `prefers-color-scheme`.
  - Must not: apply a choice to only the front window.
  - Example: choose On in one window → every window turns dark.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [4.2] THE App_Appearance SHALL store the choice in user defaults under "AppAppearance" as "dark", "system" or
  "light", and treat a missing or unknown value as System Default.
  - Must not: store anything but the three raw values.
  - Example: "AppAppearance" = "dark" → On; missing → System Default; "sepia" → System Default.
  - Example: choosing Off stores "light".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [4.3] WHEN the app launches, THE App_Appearance SHALL apply the stored choice before any window, including the
  open panel, appears.
  - Must not: show a window in the wrong appearance first.
  - Example: stored "dark", system light → the first window opens dark.
  - Decided: 2026-12-01. Adopted from release 1.7.
- [4.4] THE document window's toolbar SHALL have a Dark Mode menu whose icon shows the current choice (On: moon
  `moon.fill`; System Default: half-filled circle `circle.lefthalf.filled`; Off: sun `sun.max`), with the help tag
  "Dark Mode: <choice>", holding the three choices with a check beside the current one.
  - Must not: show a symbol that doesn't match the current choice.
  - Example: System Default → half-filled circle, help "Dark Mode: System Default".
  - Decided: 2026-12-01. Adopted from release 1.7.
- [4.5] THE View menu SHALL have a Dark Mode submenu with On, System Default and Off, in that order, the current
  one checked; choosing one has the same effect as the toolbar menu.
  - Must not: need a document window to be open.
  - Example: with only the guide open, View ▸ Dark Mode ▸ Off → the guide turns light.
  - Decided: 2026-12-01. Adopted from release 1.7.
