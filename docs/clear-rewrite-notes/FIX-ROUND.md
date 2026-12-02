# Fix round 1: make the evidence pass

All evidence is merged into clear-rewrite and your branch has been fast-forwarded to it. The first full run
is in `EVIDENCE-RUN-1.txt` (in this folder) (verdict per spec; `-v` notes per
failing clause).

## How to run
- One target at a time, serially: `cd units && swift test --no-parallel --filter '^<Module>Audit\.'`
  (add `/<suite or test name fragment>` to narrow). `clear/bin/clear evidence <spec>` gives the per-clause view.
- An uncaught exception or crash kills the whole target, and every later test shows "did not run". Fix crashes
  and hangs first. Example found: SourcePaneAudit dies with `NSInternalInconsistencyException: NSUndoManager …
  endUndoGrouping called with no matching begin` around `source-pane#1.1: typing reports the whole new text,
  and Undo reports the old one`.
- A test that waits forever (a web view navigation that never finishes, a message never posted) hangs the
  target; `clear` now stops a target after a time limit and names the hung test.

## What to do with each failure
1. **The code is wrong against the clause** → fix `src/`, keep the clause tags right.
2. **The evidence is wrong** (a harness bug, a crash caused by the test itself, an assumption the clause and
   contract don't support, an API misused, a race in the test) → **don't edit it.** Record it for the auditor:
   test name, file:line, the failure or crash text, and what's wrong with the test, as precisely as you can.
3. **The clause and the test agree but the behaviour is something the drafter flagged as a 1.7 bug**, and
   meeting the clause means changing 1.7's behaviour → implement the clause (the clause is the spec), and
   list it under "behaviour changed from 1.7".
4. **Genuinely ambiguous** → list the clause, the test's reading and the code's reading.

Never edit `tests/audit/`, `specs/` or `units/*/contract/`. If a contract change is needed, report it.

## Commit and report
Commit `src/` (and `tests/unit/`) as the builder, same trailers as before, `Session: fix1-<your group>`. Then
report per spec: verdict now, what you fixed, and the list for the auditor (category 2) and for the spec owner
(categories 3 and 4). Stop when every remaining failure is in category 2 or 4.
