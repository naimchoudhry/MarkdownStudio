# Findings: clear-rewrite-backward-1 (develop...HEAD) · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| units/view-options/src/ViewZoom.swift:20-24 | One app-wide zoom in defaults "ViewZoom", missing/<=0 gives 1.0 | view-options#1.1, #1.2 |
| ViewZoom.swift:14,26-27 | Levels 70-300%, limits | view-options#1.3, #2.4 |
| ViewZoom.swift:47-49 | Whole-percent text, rounded | view-options#1.4 |
| ViewZoom.swift:29-32 | Zoom In to next level above +0.001, or 300% | view-options#2.1 |
| ViewZoom.swift:34-37 | Zoom Out | view-options#2.2 |
| ViewZoom.swift:39-41 | Actual Size = exactly 1 | view-options#2.3 |
| ViewOptionsUnit.swift:24-42; app/AppCommands.swift:72 | View menu Zoom In/Out/Actual Size, always enabled, first | view-options#2.5 |
| ViewOptionsUnit.swift:6-22 | Toolbar Zoom group, symbols, disabled at limits, help tags with percentage | view-options#2.6 |
| PinchToZoom.swift:29-36 | Take every magnify event in any window, not passed on | view-options#3.1 |
| PinchToZoom.swift:54-62 | Pinch start and factor, clamped to 70-300% | view-options#3.2 |
| PinchToZoom.swift:38-51,83-116 | Magnify source scroll views and web views as layer transform about pinch point; no store until end | view-options#3.3 |
| PinchToZoom.swift:63-79 | On end/cancel store snapped/rounded zoom; remove magnification without animation after layout | view-options#3.4 |
| PinchToZoom.swift:16,71-79 | isPinching true until shortly after end | view-options#3.5 |
| ViewOptionsUnit.swift:51-53 | Pinch stores through the app's ViewZoom | view-options#3.4 |
| AppAppearance.swift:21-30; app/AppServices.swift:55-61 | Three choices applied app-wide via NSApp.appearance | view-options#4.1 |
| AppAppearance.swift:23,27 | Stored as dark/system/light; unknown = system | view-options#4.2 |
| AppAppearance.swift:33-35; app/AppDelegate.swift:13 | Apply stored choice at launch before windows | view-options#4.3 |
| AppAppearance.swift:53-65 | Toolbar menu: icon per choice, help "Dark Mode: <choice>", inline check | view-options#4.4 |
| AppAppearance.swift:40-50; app/AppCommands.swift:75 | View ▸ Dark Mode submenu | view-options#4.5 |
| app/AppDelegate.swift:15; app/AppServices.swift:53 | Start the pinch monitor at launch | view-options#3.1 |
| app/DocumentWindowView.swift:70-71,149,167; app/AppServices.swift:99-103 | Zoom value fed to source pane, rendered pane, guide | view-options#1.1 |

## Flags
- FLAG (no clause) `units/view-options/src/PinchToZoom.swift:95`: sets `layer.masksToBounds = true` on every pane view it ever magnifies, and leaves it set after the pinch. 3.3/3.4 describe magnifying and removing the magnification, not clipping.
- FLAG (evidence weaker than clause) `units/view-options/tests/audit/view-options/Pinch.swift:25`: view-options#3.1 has only a disabled BACKLOG test, so no enabled evidence.
- FLAG (evidence weaker than clause) `Pinch.swift:186,304`, `Appearance.swift:39,141,159,176`, `Zoom.swift:393,417`: for 3.3, 3.4, 4.1, 4.3, 4.4, 4.5, 2.5, 2.6 the enabled tests cover the maths, stored values and constants; the on-screen effects (magnify about the pinch point, removal without animation, every window dark, applied before the open panel, icon and check, menu order, help tags, disabled buttons) are in disabled tests.

## Open
- 3.1: `makePinchToZoom` stores through `(zoom as? ViewZoom)?.set` (ViewOptionsUnit.swift:52); with another `ViewZoomControlling` the settled zoom is silently dropped. Intended?
- 3.5: "no more than half a second": the code waits a yield plus 100 ms. Fine, but no test measures it.
