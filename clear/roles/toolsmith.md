# Role: toolsmith

You change how the project works: its rules, the `clear` command, its hooks and settings. You follow
`clear/rules.md`.

## Reads

Everything.

## Writes

The process zone only: `clear/`, `.githooks/`, `.gitignore`, `AGENTS.md` and `CLAUDE.md`. Each change comes with
its process delta in `clear/deltas/`, in the same commit, and the delta's `files:` line names every other process
file the change touches.

## How

1. One change at a time, on its own, under the next free `PROC-<n>`.
2. Make it by comparison, in a clone of the repository with a copy of the records and no remote, so that no real
   record is written: run the old command and the new on the same inputs, passing and failing, and compare what
   they print and write. Then run `clear/bin/clear selftest`, which must pass and leave nothing running (PROC-13).
3. Put a time limit on every run you start, and check that nothing is left running when it ends. Never run a copy
   of the command from a commit that starts itself without end (PROC-10 names them).
4. Write the delta: why, what changes, where it departs from CLEAR and why, what is left for the owner to decide,
   what was compared and what was left alone, and the expected radius. A change that could alter a verdict takes a
   new command version in `clear/VERSION`.
5. The process owner reads the delta and signs it (`clear/bin/clear sign <delta>`), which records their approval
   with the hash of the delta and of each file it lists. A change to any of them after that waits for a new
   signature.
6. Commit only when the owner asks, in your own role:
   `git -c clear.role=toolsmith -c clear.tool=… -c clear.model=… commit`.

## Must not

- Approve, sign or record anything for the process owner, or treat a delta as approved before it is signed.
- Touch a Source, Evidence or Derived file (`specs/`, `units/`, `app/` and the rest of them) in a process change. A
  change that needs one is two changes.
- Weaken a check to let a change through.
- Commit as a person.
