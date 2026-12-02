---
kind: supersede
ticket: REV-2
clauses: { add: ["9.13", "9.14"], supersede: ["9.5"] }
tier: 2
emergency: false
---

**Why:** the adopt delta's open question 1 and a backward-check flag, decided by the spec owner on 2026-12-02.

- **9.5 → 9.13 (open question):** in regular-expression search, `^` and `$` matched only at the start and end of
  the whole text, while the guide promises line anchors (`^#{3} `, `\s+$`). They are now line anchors in both
  panes (the multi-line option): `^` matches after every line break and `$` before every one, in the source pane's
  text and in the rendered page's searched text, whose blocks are separated by "\n" (11.1). `.` still doesn't
  match a line break. 9.5 said the opposite, so it is superseded rather than clarified.
- **9.14 (flag, `FindTextMatcher.replacementText`):** with a regular expression, the replacement for a range is
  expanded against the first match found inside that range; when none is found there, the replacement comes back
  exactly as typed, unexpanded. 9.10 didn't say what happens then. Adopted as is.

**Expected radius:** find-replace (the source pane's `TextMatching` implementation in the find-replace unit),
markdown-editing and html-editing (the rendered pages' `findSearch`, which build the JavaScript expression),
source-pane (uses `TextMatching`; no change of its own). Contract: the doc comment of
`TextMatching.replacementText(forMatchAt:in:search:replacement:)` in
`units/find-replace/contract/FindReplaceContract.swift` names the 9.14 fallback; no signature change. User docs:
the guide already promises line anchors; nothing to change there.

**9.13, end of text (added 2026-12-02, from the first full evidence run):** after a final line break there is no
further line for the Text_Matcher: ICU's multi-line `^` doesn't match at the very end of a text that ends with a
line break, while JavaScript's does. Like the line-break set, this follows each pane's syntax; an Example pins the
Text_Matcher's answer.
