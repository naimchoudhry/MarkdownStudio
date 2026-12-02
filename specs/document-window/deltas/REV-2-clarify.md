---
kind: clarify
ticket: REV-2
clauses: { clarify: ["3.2", "3.3", "5.2"] }
tier: 3
emergency: false
---

**Why:** the spec owner's review decisions of 2026-12-02 (`docs/clear-rewrite-review.md`).

- **3.2, 3.3 (counts):** the header said "1 words" and "1 lines" (adopt.md open question 1). It now says "1 word"
  and "1 line" for exactly one, and stays plural otherwise ("0 words", "2 lines"). The counting itself is unchanged.
- **5.2 (registry):** `DocumentWindowRegistering` now fixes its `objectWillChange` to the standard
  `ObservableObjectPublisher` (`where ObjectWillChangePublisher == ObservableObjectPublisher`), so menus observe the
  `any DocumentWindowRegistering<Entry>` that `makeRegistry` returns without a downcast. Today app/'s
  `FrontDocumentObserver` casts the publisher and silently falls back to a fresh one, which would stop menu updates
  (backward-check FLAG, `app/AppServices.swift:115`). **No behaviour change:** what the registry publishes, and
  when, is as before; 5.2 only names the publisher.

**Expected radius:** document-window (contract: the `DocumentWindowRegistering` constraint and the
`headerCountText` documentation; implementation: `SourceCounts` / `headerCountText`, and `DocumentRegistry`, which
already uses the standard publisher). app/ (`FrontDocumentObserver` can drop its cast and fallback). Evidence's
registry doubles, if any, must use the standard publisher. No other unit reads the header text or the registry.
