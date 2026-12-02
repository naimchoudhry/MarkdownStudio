---
kind: clarify
ticket: REV-2
clauses: { clarify: ["3.2", "4.2"] }
tier: 3
emergency: false
---

**Why:** backward-check flag (`units/help/src/GuideView.swift`), decided by the spec owner on 2026-12-02. The
guide search trims the query of every Unicode space separator (no-break space, em space, ideographic space …)
and the tab, not only spaces and tabs as 3.2 said. The clause now says so, with an Example using U+00A0, U+3000
and U+2003, and that white space inside the query is kept.

**Expected radius:** help only (wording and Examples; no behaviour change from the rebuild, no contract change).

**4.2:** the spec owner chose version 2.0 for the rebuild, so Version History gains a "## 2.0 — December 2026"
section, newest first; its Examples now name 2.0. The section opens with a short paragraph before its list.
