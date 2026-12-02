---
clear: 1.2
spec: syntax-colouring
tier: 3
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [syntax-colouring, source-pane, markdown-editing]
evidence: tests/audit/syntax-colouring/
run: "cd units && swift test --filter 'SyntaxColouringAudit|SourcePaneAudit|MarkdownEditingAudit'"
setup: none
---

# Syntax colouring

Code is coloured in Xcode's default colours in two places: the source pane of code files and HTML pages, and
fenced code blocks with a language in the rendered Markdown pane. Both use one tokenizer script (`syntax.js`) and
one colour table. Contracts: `units/syntax-colouring/contract/SyntaxColouringContract.swift` (entry point
`SyntaxColouringEntryPoint`, `SyntaxTokenizing`, `SyntaxColourTable`, `SyntaxColouringLimits`, `SyntaxScriptAPI`)
and, for the source pane, `units/source-pane/contract/SourcePaneContract.swift`.

Offsets are UTF-16 units. "Word" means a run matched by a language's identifier pattern: an ASCII letter, `_` or
`$` followed by ASCII letters, digits, `_` or `$` (shell: letters, digits, `_`, `.`, `-`; Ruby: may end in `?` or
`!`).

### Requirement 1: The tokenizer

- [1.1] THE Tokenizer SHALL know these languages, by canonical name or alias, with the name trimmed of surrounding
  whitespace and compared in any case, and SHALL give no tokens for any other name:

  | Language | Also known as |
  | --- | --- |
  | swift | |
  | python | py, python3 |
  | javascript | js, jsx, mjs, cjs, node, typescript, ts, tsx (with the TypeScript extras of 1.2) |
  | json | jsonc, json5 |
  | shell | sh, bash, zsh, console, shell-session, fish |
  | html | xml, svg, plist, xhtml, vue |
  | css | scss, less, sass |
  | c | h |
  | cpp | c++, cc, cxx, hpp |
  | objc | objective-c, objectivec, m, mm |
  | java | |
  | kotlin | kt, kts |
  | csharp | cs, c# |
  | go | golang |
  | rust | rs |
  | ruby | rb |
  | sql | psql, mysql, sqlite |
  | yaml | yml |
  | diff | patch |

  - Must not: fail or throw for an unknown or odd name; colour text in an unknown language.
  - Example: `" PY "` with `class A: pass` → the same tokens as `"python"`.
  - Example: `"brainfuck"`, `""`, `"constructor"` or `"__proto__"` → no tokens.

- [1.2] WHEN the language name is `typescript`, `ts` or `tsx`, THE Tokenizer SHALL use JavaScript's rules plus the
  keywords `interface type enum implements private public protected readonly declare namespace abstract keyof
  infer is satisfies` and the type names `string number boolean any unknown never object symbol bigint void`.
  - Must not: apply the TypeScript extras to `javascript`, `js` or the other JavaScript aliases.
  - Example: `interface Foo { x: string }` as `ts` → `interface` keyword {0, 9}, `Foo` type {10, 3}, `string`
    type {19, 6}; as `javascript` → only `Foo` type {10, 3}.

- [1.3] THE Tokenizer SHALL return tokens in order of position, not overlapping, each at least one UTF-16 unit
  long and inside the text, each with one of the kinds of `SyntaxTokenKind`. Characters outside every token keep
  the default text colour.
  - Must not: return a token that reaches past the end of the text, or two tokens over the same character.
  - Example: Swift `let x = "é😀"` → `let` keyword {0, 3}, `"é😀"` string {8, 5}.
  - Example: any language with the empty text → no tokens.

- [1.4] THE Tokenizer SHALL scan from the start of the text: at each position it tries the language's patterns in
  their fixed order, and the first that matches a non-empty run there makes that run one token (or, for a word, no
  token if 1.5 gives it no kind); a position no pattern matches is skipped. So a comment or string takes in
  everything that looks like other tokens inside it, an unterminated string ends at the end of its line, and an
  unterminated block comment runs to the end of the text.
  - Must not: find keywords, numbers or other tokens inside a comment or string.
  - Example: Swift `// let x = 1` → one comment token {0, 12}.
  - Example: Swift `"abc` + line feed + `let` → string {0, 4}, keyword {5, 3}.
  - Example: C `/* open` + line feed + `int x;` → one comment token covering all of it.

- [1.5] THE Tokenizer SHALL give each word the first kind that applies, in this order, and no token when none
  does:
  1. its language's keywords → keyword;
  2. its language's literals (such as `true`, `nil`, `self`) → literal;
  3. directly after a declaring keyword, with only whitespace (at least one character) between them → function
     after a function-declaring keyword, type after a type-declaring keyword (1.6);
  4. its language's built-in type names → type;
  5. in languages with capitalised types, a word starting with `A`–`Z` and containing a lowercase letter → type;
  6. a word whose next non-whitespace character (line breaks included) is `(` → function;
  7. in shell, the first word of a command (1.7) → function.

  Keyword, literal and type names compare exactly, except in SQL, where they compare in any case.
  - Must not: colour a keyword as a declaration or call; colour an all-capitals word as a type by rule 5.
  - Example: Swift `func load() { return URL(string: s) }` → `func` keyword, `load` function, `return` keyword,
    `URL` function (all capitals, followed by `(`), and nothing for `string` or `s`.
  - Example: Swift `Let MAX_VALUE URL` → only `Let` type.
  - Example: SQL `SELECT name FROM users WHERE "id" = 1` → `SELECT`, `FROM`, `WHERE` keywords, `"id"` property,
    `1` number.
  - Example: JavaScript `foo (1)` and `bar` + line feed + `(2)` → `foo` and `bar` functions.

- [1.6] THE Tokenizer SHALL use these declaring keywords, built-in types and capitalised-type rules:

  | Language | Declares a function | Declares a type | Built-in types | Capitalised types |
  | --- | --- | --- | --- | --- |
  | swift | func | class struct enum protocol extension actor typealias associatedtype | | yes |
  | python | def | class | int float str bool list dict set tuple bytes object type complex frozenset | yes |
  | javascript | function | class | (TypeScript: 1.2) | yes |
  | c | | struct enum union typedef | void char short int long float double signed unsigned bool size_t | yes |
  | cpp | | class struct enum union namespace | C's, plus wchar_t char8_t char16_t char32_t string vector map | yes |
  | objc | | | C's, plus BOOL SEL Class | yes |
  | java | | class interface enum record | boolean byte char short int long float double | yes |
  | kotlin | fun | class interface object typealias | | yes |
  | csharp | | class struct interface enum record | bool byte char decimal double float int long object sbyte short string uint ulong ushort dynamic | yes |
  | go | func | type | bool byte complex64 complex128 error float32 float64 int int8 int16 int32 int64 rune string uint uint8 uint16 uint32 uint64 uintptr any | no |
  | rust | fn | struct enum trait type impl | i8 … i128, isize, u8 … u128, usize, f32 f64 bool char str String Vec Option Result Box | yes |
  | ruby | def | class module | | yes |
  | sql | | | int integer bigint smallint decimal numeric float real double varchar char text date time timestamp boolean blob json uuid serial | no |

  json, shell, html, css, yaml and diff have none of these.
  - Must not: treat a capitalised word as a type in Go or SQL.
  - Example: Python `class point:` → `point` type (lower case, but declared).
  - Example: Go `type id int` + line feed + `func String() string` → `type` keyword, `id` type, `int` type,
    `func` keyword, `String` function, `string` type.

- [1.7] THE Tokenizer SHALL treat a shell word as the first word of a command, and colour it as a function, when
  nothing but whitespace comes before it on its line, or when the last non-blank run before it on the line ends in
  `|`, `;`, `&` or `(`, or is a lone `$` or `%` prompt.
  - Must not: colour arguments or options as commands.
  - Example: `ls -la | grep foo` → `ls` function, `grep` function, nothing for `la` or `foo`.
  - Example: `$ echo hi # note` → `echo` function, `# note` comment.

- [1.8] THE Tokenizer SHALL recognise these other tokens per language:
  - swift: `//` and `/* */` comments; `"…"`, `"""…"""` and `#"""…"""#` strings; `@name` attribute; `#name`
    preprocessor (such as `#if`, `#available`); numbers.
  - python: `#` comments; single, double and triple-quoted strings with up to two `r b u f` prefixes;
    `@name.name` attribute (decorators); numbers.
  - javascript: `//` and `/* */` comments; `` `…` ``, `"…"` and `'…'` strings; numbers.
  - json: a double-quoted string followed by optional whitespace and `:` → property; other strings → string;
    numbers with an optional `-`, fraction and exponent; `true false null` → literal.
  - shell: `#` comments that start a line or follow whitespace; `"…"` and `'…'` strings; `$name`, `${…}` and
    `$@ $* $# $? $$ $! $0`–`$9 $-` → variable.
  - html: `<!-- -->` comments; `<!DOCTYPE …>`, tag openings `<name` and `</name`, and `>` and `/>` → keyword;
    attribute names before `=` → attribute; quoted strings; entities such as `&amp;` → literal.
  - css: `/* */` and `//` comments; strings; `@rule` and `!important` → keyword; `#` followed by 3 to 8 hex digits
    → number; numbers with a unit (`px em rem % vh vw vmin vmax ch ex pt s ms deg fr`); a property name before `:`
    (but not a selector such as `a:hover {`) → property; `.class` and `#id` → type; `inherit initial unset none
    auto transparent currentColor` → literal.
  - c, cpp, objc: `//` and `/* */` comments; `#include`-style directives (`#` with optional spaces and a word) →
    preprocessor; strings and character literals; numbers. objc also: `@"…"` strings and `@keyword` → keyword.
  - java and kotlin: comments; `"""…"""`, `"…"` and `'…'` strings; `@Annotation` → attribute; numbers.
  - csharp: comments; `#region`-style directives → preprocessor; `"…"`, `@"…"`, `$"…"` strings; `[Name` before
    `]` or `(` → attribute; numbers.
  - go: comments; `` `…` `` raw strings, `"…"` and `'…'`; numbers.
  - rust: comments; raw strings `r#"…"#`, byte strings, `"…"` and character literals; lifetimes `'a` and
    `#[…]`/`#![…]` → attribute; macro calls `name!(` → function; numbers.
  - ruby: `#` comments; strings; `:symbol` → literal; `@var`, `@@var`, `$var` → variable; numbers.
  - sql: `--` and `/* */` comments; `'…'` strings; `"…"` identifiers → property; numbers.
  - yaml: `#` comments that start a line or follow whitespace; a key before `:` and a space or line end →
    property; strings; a line that is exactly `---` → keyword; numbers.
  - diff: lines starting `+` → inserted, `-` → deleted, `@@` → attribute, `diff ` or `index ` → comment.

  Numbers (where listed without detail) are decimal, `0x` hex, `0b` binary and `0o` octal, with `_` separators,
  a fraction, an exponent and a suffix (a letter followed by any letters and digits, such as Rust's `u8`, `u32`
  and `f64`), as one token.
  - Must not: colour text that none of 1.5–1.8 covers.
  - Must not: end a number before a suffix's digits, so that `u8` or `f64` is split from its number.
  - Example: JSON `{"a": [1, -2.5e3, true, null], "b": "x"}` → `"a"` property, `1` number, `-2.5e3` number,
    `true` literal, `null` literal, `"b"` property, `"x"` string.
  - Example: diff `--- a`, `+++ b`, `@@ -1 +1 @@`, `-old`, `+new` (one per line) → deleted, inserted, attribute,
    deleted, inserted.
  - Example: Rust `println!("hi")` → `println!` function, `"hi"` string.
  - Example: CSS `#add { color: #fff }` → `#add` number (it looks like a hex colour), `color` property, `#fff`
    number.
  - Example: Rust `0xFF_u8 1u32 2.5f64` → number {0, 7}, number {8, 4}, number {13, 6}: one token each, suffix
    included.
  - Decided: 2026-12-02. A number's suffix may contain digits after its first letter, as Rust's integer and float
    suffixes do, so `0xFF_u8`, `1u32` and `2.5f64` are one number each, as the rebuild already colours them
    (delta REV-2).

- [1.9] THE Tokenizer SHALL produce the same tokens from the Swift side (`makeTokenizer()`) as the rendered page
  produces from `tokenizerScriptSource` for the same text and language, and the kinds' order in `Syntax.TYPES`
  SHALL be the order of `SyntaxTokenKind.allCases`.
  - Must not: let the two panes colour the same code differently.
  - Example: a Swift snippet coloured in a `.swift` file's source pane and in a ```` ```swift ```` block → the same
    characters get the same colours.

### Requirement 2: Colours

- [2.1] THE Syntax_Colouring SHALL colour each kind with the colours of `SyntaxColourTable` (Xcode's default
  themes), light and dark:

  | Kind | Light | Dark |
  | --- | --- | --- |
  | keyword, literal | #9B2393 | #FF7AB2 |
  | string | #C41A16 | #FF8170 |
  | comment | #5D6C79 | #7F8C98 |
  | number | #1C00CF | #D9C97C |
  | type | #0B4F79 | #5DD8FF |
  | function | #326D74 | #67B7A4 |
  | attribute | #815F03 | #CC9768 |
  | preprocessor | #643820 | #FD8F3F |
  | property, variable | #3900A0 | #A167E6 |
  | inserted | #1A7F37 | #3FB950 |
  | deleted | #CF222E | #F85149 |

  - Must not: use different colours in the source pane and the rendered pane.
  - Example: a Swift `let` in light mode → #9B2393 in both panes.

- [2.2] WHEN the app switches between light and dark appearance, THE Syntax_Colouring SHALL show the colours of the
  new appearance in both panes, without the document being reopened or edited.
  - Must not: keep light colours on a dark background.
  - Example: a coloured Swift file, View ▸ Dark Mode turned on → `let` turns #FF7AB2.

### Requirement 3: Colouring the source pane

- [3.1] THE Source_Pane SHALL colour its text in the language its document format names: a code file's language
  (the document's format, worked out from its file name, decides which), `html` for HTML pages; Markdown documents and files without a
  language (plain text, logs, CSV, TOML, config files) stay uncoloured.
  - Must not: colour Markdown source, or a plain text file.
  - Example: `main.swift` → coloured as Swift; `index.html` → as HTML; `notes.md` and `notes.txt` → uncoloured.

- [3.2] WHEN THE Source_Pane opens, and WHEN its language changes (for example after Save As with another
  extension), it SHALL colour the whole text in the (new) language; WHEN the language becomes none, it SHALL remove
  all colours.
  - Must not: leave colours from the old language.
  - Example: `script.txt` saved as `script.py` → the text is coloured as Python; saved back as `.txt` → uncoloured.

- [3.3] WHEN the text changes, THE Source_Pane SHALL colour it again once changes have paused for 80 ms
  (`SourcePaneLayout.colouringPause`), or 400 ms (`largeTextColouringPause`) for texts longer than 200,000 UTF-16
  units; each change restarts the wait. Each colouring replaces all earlier colours.
  - Must not: recolour on every keystroke while the user keeps typing; leave stale colours on text that changed
    once colouring has run.
  - Example: typing `func` one letter every 50 ms in a Swift file → no recolouring until 80 ms after the `c`,
    then `func` is keyword-coloured.
  - Example: deleting the closing `"` of a string → after the pause, the string colour runs to the end of the line.

- [3.4] WHEN the text is longer than 200,000 UTF-16 units (`SyntaxColouringLimits.backgroundTokenizingLength`) and
  no longer than 20,000,000, THE Source_Pane SHALL tokenize it without blocking the main thread, so typing goes on
  meanwhile, and apply the colours only if the text hasn't changed since tokenizing began; otherwise it SHALL
  discard them (the pause after the latest change colours the new text).
  - Must not: apply tokens for one text to a different text; stall typing while a large file is tokenized.
  - Example: 200,000 units → coloured on the main thread; 200,001 units → in the background.
  - Example: a 5 MB JSON file, a character typed while it is being tokenized → the stale tokens are dropped, and
    400 ms after the typing stops it is coloured again.

- [3.5] WHEN the text is longer than 20,000,000 UTF-16 units (`SyntaxColouringLimits.maximumColouredLength`), THE
  Source_Pane SHALL show it uncoloured, removing any colours it had.
  - Must not: try to tokenize it.
  - Example: exactly 20,000,000 units → coloured; 20,000,001 → uncoloured.

- [3.6] THE Source_Pane SHALL draw colours without changing the text: colouring adds no undo step, doesn't mark the
  document as edited, isn't saved, and copying coloured text copies plain text.
  - Must not: put colour attributes into the text, so that they'd be copied, saved or undone.
  - Example: open a Swift file and wait for the colours → the document is not edited, and ⌘Z has nothing to undo.

- [3.7] THE Source_Pane SHALL never apply tokens computed for one text to another text, whatever its length.
  - Must not: colour characters at offsets that came from an older version of the text.
  - Example: the text changes from `let a` to `a let` while tokens for `let a` are pending → those tokens are
    dropped, not drawn at offset 0; after the pause, `let` at 2 is keyword-coloured and `a` at 0 is not.

### Requirement 4: Colouring code blocks in the rendered pane

- [4.1] THE Rendered_Pane SHALL colour each code block of a Markdown page whose language is known to the tokenizer
  (1.1), using the tokenizer script and the colours of Requirement 2. The language is the first word after the
  opening fence (kept as the block's `data-lang`), or else a `language-<name>` class on its `code` element. Blocks
  without a language, or with an unknown one, stay uncoloured.
  - Must not: colour a block with no language, or guess one.
  - Example: ```` ```swift ```` + `let x = 1` → `let` in the keyword colour and `1` in the number colour.
  - Example: ```` ```Swift title ```` → coloured as Swift. ```` ``` ```` or ```` ```klingon ```` → uncoloured.

- [4.2] THE Rendered_Pane SHALL draw code-block colours without changing the page's editable text or the Markdown:
  no elements or attributes are added to the code, and the Markdown produced from the page is the same as without
  colouring.
  - Must not: wrap tokens in elements, so that editing, copying or the Markdown would change.
  - Example: a coloured ```` ```swift ```` block, the user edits a word in the rendered pane → the Markdown changes
    only by that word.

- [4.3] THE Rendered_Pane SHALL tokenize a code block as its text with each line break (including `<br>` elements
  within it) as a line feed.
  - Must not: let a `//` comment run past the end of its line.
  - Example: a Swift block `// a` + line break + `let b` → the comment ends at the line break and `let` is a
    keyword.

- [4.4] WHEN a Markdown page is rendered, THE Rendered_Pane SHALL colour its code blocks, and WHEN the user edits the
  page, it SHALL colour them again by the next frame drawn.
  - Must not: leave colours on the wrong characters after an edit.
  - Example: typing `func` into a ```` ```swift ```` block in the rendered pane → `func` is keyword-coloured as soon
    as the next frame is drawn.
  - Example: a page edited while its window is hidden and draws no frames → its code blocks keep their old colours
    until the window is shown and draws its next frame, which recolours them.
  - Decided: 2026-12-02. Recolouring is tied to the next frame drawn, with no timer fallback: a hidden window that
    draws no frame isn't recoloured until it draws (delta REV-2).

- [4.5] THE Rendered_Pane SHALL colour code blocks on every Markdown page it shows, including the read-only Help
  guide and Version History, and SHALL NOT colour code on HTML pages, which keep the page's own styles.
  - Must not: restyle an HTML page's code.
  - Example: the guide's ```` ```swift ```` examples are coloured; a `<pre><code class="language-swift">` in an
    `.html` file is shown as the page styles it.

- [4.6] THE Rendered_Pane SHALL draw find highlights over the code-block colours.
  - Must not: hide a find match inside a coloured token.
  - Example: searching for `let` in a coloured Swift block → the match shows the find highlight.
