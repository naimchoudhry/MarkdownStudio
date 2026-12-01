# Findings: clear-rewrite-backward-3 · 2026-12-01
Auditor: claude-sonnet-5-5 in Claude Code (desktop app), fresh session

Reviewed: units/syntax-colouring/src/{SyntaxColouringUnit,SyntaxEngine}.swift, Resources/syntax.js, and the colouring code in units/source-pane/src/SourceEditor.swift.

## Behaviour map
| File | Behaviour | Clause |
|---|---|---|
| syntax.js:203-236 | Language lookup: trim, lower-case, aliases, unknown/odd names give no tokens; TypeScript names add extra keywords and types | syntax-colouring#1.1, #1.2 |
| syntax.js:266-283; SyntaxEngine.swift:61-67 | Ordered, non-overlapping, non-empty tokens; first matching rule at each position wins; unmatched characters skipped; unknown kinds dropped | syntax-colouring#1.3, #1.4 |
| syntax.js:238-263 | Word classification order: keyword, literal, declared function/type, built-in type, capitalised type, call, shell command word; SQL case-insensitive | syntax-colouring#1.5, #1.6, #1.7 |
| syntax.js:21-201 | Per-language comment, string, number, attribute, preprocessor, variable, tag, property and diff rules | syntax-colouring#1.8 |
| syntax.js:285-288; SyntaxEngine.swift:23-50 | TYPES order matches SyntaxTokenKind; same script run in JavaScriptCore | syntax-colouring#1.9 |
| SyntaxColouringUnit.swift; SyntaxEngine.swift:93-107 | makeTokenizer; script source shared with rendered page | syntax-colouring#1.9 |
| SourceEditor.swift:222-231, 285-293 | Colours from SyntaxColourTable, dynamic light/dark, as temporary attributes only | syntax-colouring#2.1, #2.2, #3.6 |
| SourceEditor.swift:236-239, 109-112, 123-133 | Language from settings; change recolours whole text; none removes colours | syntax-colouring#3.1, #3.2 |
| SourceEditor.swift:253-257 | 80 ms / 400 ms pause (over 200,000 units), each change restarts | syntax-colouring#3.3 |
| SourceEditor.swift:270-281; SyntaxEngine.swift:73-107 | Over 200,000 units tokenized on a background actor; stale result dropped | syntax-colouring#3.4 |
| SourceEditor.swift:265-268 | Over 20,000,000 units uncoloured, colours removed | syntax-colouring#3.5 |
| SourceEditor.swift:269, 273, 211 | Generation counter: tokens never applied to a different text | syntax-colouring#3.7 |

## Flags
- FLAG (no clause) `units/syntax-colouring/src/Resources/syntax.js:162`: Rust macro rule `\w+!(?=\s*[([{])` also colours `name![`, `name!{` and `name! (`, and `\w+` allows a digit start. The clause says macro calls `name!(`. Suggest: widen the clause or narrow the rule.
- FLAG (no clause) `units/syntax-colouring/src/SyntaxEngine.swift:24-28, 12`: if the script resource can't be loaded or a JSContext can't be made, the engine silently returns no tokens (uncoloured text, no error). No clause asks for this fallback.
- FLAG (evidence weaker than clause) `units/source-pane/tests/audit/source-pane/SyntaxColouring_SourcePane.swift:103`: syntax-colouring#3.1 file-name to language mapping has only a disabled BACKLOG test.
- FLAG (evidence weaker than clause) `units/syntax-colouring/tests/audit/syntax-colouring/Requirement2_Colours.swift:62`: syntax-colouring#2.2 rendered-pane half is a disabled BACKLOG test.

## Open
- 1.8 c/cpp/objc/csharp directives: the code uses `#\s*\w+` (syntax.js:84, 93, 104, 137), where \s also spans line breaks; the clause says "optional spaces". Intended?
- 1.8 css: the number rule (syntax.js:78) also colours unit-less numbers, a leading `-` and `.5`; the clause says "numbers with a unit". Is a plain `1` meant to be a number?
- 1.8 css: ident `[\w-]+` is not the "word" pattern defined for the spec (letter/_/$ start), so `-` or a digit-led run can be a word and be tested for a following `(`.
- SyntaxEngine.swift:93-107 and SourceEditor.swift:270 route by backgroundTokenizingLength (3.4) but SyntaxEngine.swift's tag cites only 1.1, 1.3, 1.9.
