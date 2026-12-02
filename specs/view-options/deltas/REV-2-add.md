---
kind: add
ticket: REV-2
clauses: { add: ["1.5"], clarify: ["2.5", "3.4"] }
tier: 3
emergency: false
---

**Why:** the spec owner's review decisions of 2026-12-02 (`docs/clear-rewrite-review.md`).

- **2.5 (⌘=):** the guide's shortcut table promises "⌘+ (or ⌘=)" for Zoom In, but only ⌘+ works (adopt.md open
  question 1). Zoom In now answers both; the menu still shows ⌘+ and has no second item. The contract names the
  second key (`ZoomCommand.alternateKeyEquivalent`).
- **1.5 (setZoom):** `ViewZoomControlling` gains `setZoom(_:)`, clamped to 70%–300% as the zoom steps are, so pinch
  to zoom can store its zoom through the contract. Today the pinch stores through a cast to the unit's own class,
  and silently drops the zoom for any other conforming zoom (backward-check finding, Open, 3.1).
- **3.4:** the pinch stores its settled zoom through that zoom's `setZoom(_:)`. The value stored (snapped or rounded)
  is unchanged.

**Expected radius:** view-options (contract: `ViewZoomControlling.setZoom(_:)` added, `ZoomCommand.alternateKeyEquivalent`
added; implementation: `ViewZoom`, `PinchToZoom` wiring, the View menu's Zoom In item). app/ (the View menu, if it
builds the zoom items itself; it uses `makeZoomMenuItems` today). Every other conformer of `ViewZoomControlling`
(test doubles in evidence) must add `setZoom(_:)`. No other unit calls the zoom's setters.
