---
kind: clarify
ticket: REV-2
clauses: { clarify: ["1.8", "4.4"] }
tier: 3
emergency: false
---

**Why:** decisions D6 and D7 from the rebuild review, decided by the spec owner on 2026-12-02.

- **1.8 (D6):** "letter suffixes" read two ways for Rust: may a suffix hold digits (`u8`, `u32`, `f64`)? Yes: a
  suffix is a letter followed by any letters and digits, so `0xFF_u8`, `1u32` and `2.5f64` are one number token
  each. The rebuild already behaves so (1.7 split `0xFF_u8`); the clause now says it, with an Example.
- **4.4 (D7):** "by the next frame drawn" stays, with no timer fallback. A Decided line and an Example say that a
  hidden window, which draws no frames, isn't recoloured until it draws.

**Expected radius:** syntax-colouring only (wording and Examples; no behaviour change from the rebuild, no
contract change). The number rule is shared by every language that lists plain numbers, so the suffix reading
applies to all of them, not only Rust.
