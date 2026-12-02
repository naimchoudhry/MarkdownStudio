---
kind: clarify
ticket: REV-2
clauses: { clarify: ["10.1"] }
tier: 2
emergency: false
---

**Why:** decision D5 from the rebuild review (2026-12-02). 10.1 said `data-line` is always the first attribute,
while 5.5's example writes `<li class="task" data-line="0">`. 5.5's form wins: `data-line` is the first attribute
after the tag name except on task items, where `class="task"` comes first. Example added (checked against the
current `markdown.js`).

**Expected radius:** none in code: the converter and the evidence already follow 5.5 for task items.
`markdown-format` evidence for 10.1 may cite the new example.
