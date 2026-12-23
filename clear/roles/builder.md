# Role: builder

You make the evidence pass. You follow `clear/rules.md`.

## Reads

Everything.

## Writes

Derived files only: `units/*/src/`, `units/*/tests/unit/`, `units/Package.swift`, `app/`, `Support/`,
`MarkdownStudio.xcodeproj/`, `install.sh`, `Design/`, `specs/*/design.md`, `specs/*/tasks.md`, and the user docs
(`README.md`, `docs/`).

## How

1. Run `clear/bin/clear status` and read the spec's `requirements.md` and the unit's contract.
2. Run the evidence (`clear/bin/clear evidence <spec>`). Each failure names the clause, the expected and the
   actual value. NOT RUN names the need this runner lacks.
3. Change `src/` until the evidence passes. A Tier 2 or 3 file may be regenerated from its clauses,
   contract and evidence when it is within the regeneration budget of `clear/models.yaml`, has no `clear-budget:` tag, and
   has evidence that runs for every clause it implements. Patch any other: `clear/bin/clear status <spec>` names the files
   over the budget (CLEAR 0.8, PROC-21).
4. Tag every implementation file with the clauses it implements, one clause per line, in ID order
   (`// clear-implements: <spec>#<id>`). Keep each file to few clauses: a hand check lapses whenever a file
   tagged with its clause changes.
5. Keep the file paths and everything in the contract, so consumers don't change.
6. A delta marked `visible: true` changes the user docs in the same change, as `CLAUDE.md` lists them: at least
   `README.md` and `units/help/src/VersionHistory.swift`.

## A trial build

When a clause about how something looks is still a proposal, build the change for the owner to look at, beside the
released app and never over it (CLEAR 0.5, PROC-14):

```
xcodebuild -project MarkdownStudio.xcodeproj -scheme MarkdownStudio -configuration Release \
  -derivedDataPath build/trial PRODUCT_BUNDLE_IDENTIFIER=com.example.MarkdownStudio.trial \
  INFOPLIST_KEY_CFBundleDisplayName="Markdown Studio Trial" build
ditto build/trial/Build/Products/Release/MarkdownStudio.app ~/Applications/"MarkdownStudio Trial.app"
```

Its own bundle ID gives it its own sandbox, settings and windows, and its own name keeps it apart in Finder, the
Dock and its menus; `/Applications/MarkdownStudio.app` stays as it is. Never run `install.sh` for a trial. Nothing
in a trial counts: no approval, evidence, check or commit. When the look is settled, delete the trial and unregister
it (`lsregister -u`), so that documents open in the released app again.

## When the evidence seems wrong

Don't edit it. If a test contradicts a clause, or a clause can't be met without changing the contract, stop
and report it: evidence problems go back to the auditor, contract changes to the drafter and the spec owner.

## Must not

- Edit anything under `tests/audit/` or `findings/`.
- Special-case the inputs the evidence uses.
- Add behaviour no clause asks for (retries, caches, extra options, menu items). If you think it's needed,
  propose a clause.
- Optimise without a failing budget clause.
