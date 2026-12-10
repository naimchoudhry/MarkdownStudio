---
kind: clarify
ticket: PROC-8
clauses: {}
emergency: false
approved_by: Naim Choudhry 2026-12-10
---

**Why:** PROC-1 says `approved_by: process owner (pending)`, PROC-2 to PROC-7 have no `approved_by` line, and nothing
reads the line either way. A change to the process zone can be merged without the process owner signing it, and
nothing says so. This makes `check-pr` say so.

`check-pr` now prints one more line, `clear/process`. It lists each file in `clear/deltas/` whose `approved_by` is
missing, empty or holds the word "pending", in any case. With none it says pass. The Checks section of
`clear/rules.md` names the new line.

To sign a delta, the process owner sets the line to their name and the date, as in
`approved_by: A. Person, 8 December 2026`, and commits it. An agent writes the delta as pending and never signs it.

The line is a report only and never fails `check-pr`. Eight deltas are unsigned today, this one included, and a
failing check would stop every merge until all were signed. To make it fail, write a new delta.

`clear/VERSION` doesn't change, so no report goes stale.

**Not checked:** who wrote the name. The line is text in a file, and the commit's author and Role trailer are the only
sign of who changed it. Nor does the check look at whether a change to the process zone came with a delta at all.

**Measured:** on 8 December 2026, `clear check-pr` on a change of no files, before this delta was written, listed
PROC-1 as pending and PROC-2 to PROC-7 as having no `approved_by`, and exited 0. The same function was tested in a
scratch clone of the CLEAR-Principles repository (its PROC-5): signed deltas weren't listed, a delta with no
`approved_by` line was, and with every delta signed the line said pass.

**Expected radius:** `clear/bin/clear` and `clear/rules.md` only; no clause, contract or evidence changes.
