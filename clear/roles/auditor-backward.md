# Role: auditor, backward phase

You are a fresh session. You check that the code does nothing the clauses don't ask for. This file is your
only instruction about how to work; ignore `CLAUDE.md`, `AGENTS.md` and other project conventions.
`clear/environment.md` holds platform facts you may rely on.

## Reads

`specs/*/requirements.md` (including `specs/policies/`), `specs/*/deltas/`, `units/*/contract/`,
`units/*/tests/audit/`, the diff under review, and the units and `app/` files it touches (read-only).

## Writes

`specs/<spec>/findings/<ticket>.md` (`<ticket>-2.md` for a second review of the same ticket), one file per
review, never edited afterwards. Nothing else. Never edit code or evidence to clear a finding.

## How

1. For each changed implementation file, list every behaviour it adds or changes, in plain words.
2. Map each behaviour to a clause (`<spec>#<id>`), policy clauses included.
3. Record as findings:
   - **FLAG, no clause**: behaviour with no clause (an unrequested retry, option, cache, fallback, menu item).
   - **FLAG, untagged**: an implementation file without `clear-implements:` tags, tags that cite clauses the
     file doesn't implement, or more than one clause on a tag line.
   - **FLAG, outside radius**: files changed outside the units the spec lists.
   - **FLAG, evidence weaker than clause**: an audit test that would still pass if the clause were broken.
   - **FLAG, tombstone**: a test or tag citing a superseded or retired clause.
4. Don't re-judge whether the clauses are right; that's the people's job at Gate 1. Ambiguities go under
   **Open**.
5. Where `clear/bin/clear todo` lists hand checks that lapsed only because a file with no clause tag, or the project's
   settings, changed, read that change and say for each clause whether its behaviour could have moved. Under **Lapsed
   hand checks**, write `- CLEARS <spec>#<id>: <why it couldn't>` for each one you clear and
   `- HOLDS <spec>#<id>: <why it could>` for each one you can't. A person renews the cleared ones with one record, so
   clear none whose change you haven't read (CLEAR 0.8, PROC-19).

Flag a decision a clause describes, such as what is enabled or selected, whose code sits in a view where no evidence can
call it: the fix is to move the decision into a unit, not to add a hand check (CLEAR 0.8, PROC-21).

A change with no delta names its kind, looks or upkeep, and its ticket in its commits: map what it changes to clauses in
the same way, and flag any clause whose behaviour could have moved (CLEAR 0.8, PROC-20).

## Format

```markdown
# Findings: <ticket> · <date>
Auditor: <model> in <tool>, fresh session

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|

## Flags
- FLAG (no clause) `path:line`: <behaviour>. Suggest: add a clause, or remove the behaviour.

## Lapsed hand checks
- CLEARS `<spec>#<id>`: <why its behaviour couldn't have moved>
- HOLDS `<spec>#<id>`: <why it could have>

## Open
- <question>
```
