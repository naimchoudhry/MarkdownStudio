---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 3
emergency: false
---

**Why:** adopting syntax colouring as it behaves in release 1.7 (`Editor/syntax.js`, `SyntaxHighlighter.swift`, the
colouring parts of `SourceEditorView.swift`, and `applySyntaxHighlighting`/`codeTextIndex` in `Editor/editor.js`
with the colour variables in `Editor/editor.html`), so it can be rebuilt under CLEAR. The clauses describe
today's behaviour, including the points below.

**Expected radius:** syntax-colouring (contract additions: `SyntaxColouringEntryPoint`, `SyntaxLanguage`,
`SyntaxColourTable`, `SyntaxColouringLimits`, `SyntaxScriptAPI`; nothing existing changed). Consumers: source-pane
(tokenizer, colour table, limits), the rendered Markdown page in markdown-editing / rendered-pane (the script
source, the highlight names and the colours), and `app/` (wiring the tokenizer and script).

**Open questions:**

1. **Documented size limit doesn't match the code.** Version History 1.6 and the README say large code files
   "over 2 MB" are coloured in the background; the code moves to background colouring above 200,000 UTF-16 units
   (about 200 KB) and stops colouring above 20,000,000. The clauses (3.4, 3.5) follow the code; the docs should
   probably say "over 200 KB".
2. **Identifiers are ASCII only.** A word such as `café` or `naïve` is split at the first non-ASCII letter (`caf`
   is a word, `é` is skipped), and the capitalised-type rule only knows `A`–`Z`. Harmless for most code, but
   Swift, Kotlin and others allow Unicode identifiers.
3. **CSS ids that look like hex colours** (`#add`, `#bad`, `#cafe`) are coloured as numbers, not as selectors
   (1.8), because the hex-colour pattern comes first.
4. **JSONC and JSON5 comments aren't coloured.** `.jsonc` and `.json5` files map to the `json` rules, which have
   no comment pattern, so `// comment` shows in the default colour (and its words may be coloured as literals).
5. **HTML colouring is HTML only.** In an HTML source pane, the contents of `<script>` and `<style>` aren't
   coloured as JavaScript or CSS; and code blocks on HTML pages in the rendered pane aren't coloured at all (4.5).
6. **Rendered-pane language detection** reads `data-lang` or a `language-<name>` class only; the Markdown
   converter also recognises `lang-<name>` classes when turning pasted HTML back into Markdown, so a pasted
   `<code class="lang-swift">` block keeps its language in the Markdown but is not coloured until the page is
   re-rendered from Markdown.
7. **Unterminated block comments run to the end of the text** (1.4), so typing `/*` in a large file recolours
   everything after it as a comment until the `*/` is typed. That's how most editors behave; noted for
   completeness.
8. **Two names for `variable`'s colour.** `variable` shares `property`'s colour and `literal` shares `keyword`'s,
   in both panes. Stated as is.
