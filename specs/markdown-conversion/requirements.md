---
clear: 0.2
spec: markdown-conversion
tier: 2
owners:
  spec: "@naimchoudhry"
  product: "@naimchoudhry"
units: [markdown-format]
evidence: tests/audit/markdown-conversion/
run: "cd units && swift test --filter 'MarkdownFormatAudit'"
setup: none
---

# Markdown conversion

The Markdown converter (`markdown.js`) turns a Markdown document into the HTML the rendered pane shows, and the
edited rendered document back into Markdown. It supports a CommonMark subset with the common GitHub (GFM)
extensions. Rendering a document never changes its Markdown; only edits made in the rendered pane write Markdown
through this converter, in a consistent style (Requirement 13).
A document may start with YAML front matter, which isn't Markdown: the converter lists its fields and
writes it back exactly as it was (Requirement 15).

Examples write Markdown and HTML as JSON-style strings: `"a\nb"` is two lines. `toHTML(x)` is
`Markdown.toHTML(x)`; `fromHTML(h)` is `Markdown.fromDOM` of a connected element whose `innerHTML` is `h`;
`roundTrip(x)` is `fromHTML(toHTML(x))` (`MarkdownHarnessScriptAPI`). In HTML examples, every block's `data-line`
attribute is shown only where it matters, unless the example shows the whole output.

A blank line is one that is empty or holds only spaces and tabs.

Subjects: THE Markdown_Converter (the script), THE Converter_Host (`MarkdownConverting`).

### Requirement 1: Conversion as a whole

- [1.1] THE Markdown_Converter SHALL provide `Markdown.toHTML(markdown)`, returning the HTML for a Markdown
  document, and `Markdown.fromDOM(root)`, returning the Markdown for the content of a DOM element, on one global
  object `Markdown`.
  - Must not: define other globals the page could collide with.
  - Example: `toHTML("# Title")` → `<h1 data-line="0">Title</h1>` (the whole output).
  - Example: `fromHTML("<h1>Title</h1>")` → `"# Title\n"`.

- [1.2] WHEN converting Markdown, THE Markdown_Converter SHALL treat CRLF and lone CR line endings as LF.
  - Must not: leave a CR in the output.
  - Example: `toHTML("x\r\ny")` → `<p data-line="0">x\ny</p>`.

- [1.3] WHEN a line begins with whitespace containing tabs, THE Markdown_Converter SHALL count each tab in that
  leading whitespace as four spaces. Tabs after the first non-blank character are left alone.
  - Must not: change tabs after the first non-blank character.
  - Example: `toHTML("\tindented tab")` → `<pre data-line="0"><code>indented tab</code></pre>` (indented code).
  - Example: `toHTML("a\tb")` → `<p data-line="0">a\tb</p>`.

- [1.4] WHEN the Markdown is empty or only blank lines, THE Markdown_Converter SHALL return the empty string from
  `toHTML`.
  - Must not: return an empty paragraph (the editor adds one itself: rendered-editing#1.2).
  - Example: `toHTML("")` → `""`; `toHTML("\n\n  \n")` → `""`.

- [1.5] THE Markdown_Converter SHALL convert any text without throwing, and an unterminated construct SHALL run to
  the end of the document or stay literal text.
  - Must not: throw, hang, or drop text that follows an unterminated construct.
  - Example: `toHTML("```\nunterminated")` → `<pre data-line="0"><code>unterminated</code></pre>`.
  - Example: `toHTML("**bold*")` → `<p data-line="0"><em>*bold</em></p>`.

### Requirement 2: Headings, paragraphs and breaks

- [2.1] WHEN a line has up to three spaces, then 1 to 6 `#` characters, then a space, tab or the end of the line,
  THE Markdown_Converter SHALL make it a heading of that level (`<h1>`…`<h6>`), removing a closing sequence of `#`
  characters preceded by whitespace and formatting the rest as inline text (Requirement 8).
  - Must not: treat `#` followed directly by text, or seven or more `#`, as a heading.
  - Example: `toHTML("## Closing ##")` → `<h2 data-line="0">Closing</h2>`.
  - Example: `toHTML("#Not")` → `<p data-line="0">#Not</p>`; `toHTML("####### seven")` →
    `<p data-line="0">####### seven</p>`.

- [2.2] WHEN a paragraph's lines are followed by a line of only `=` characters (or only `-` characters), with up to
  three spaces before and trailing whitespace after, THE Markdown_Converter SHALL make the paragraph a level 1 (or
  level 2) heading.
  - Must not: make a heading from a `=` or `-` line that doesn't follow a paragraph.
  - Example: `toHTML("Title\n=====")` → `<h1 data-line="0">Title</h1>`.
  - Example: `toHTML("Sub\n---")` → `<h2 data-line="0">Sub</h2>` (a heading, not a rule).
  - Example: `toHTML("a\n===\nb")` → `<h1 data-line="0">a</h1><p data-line="2">b</p>`.

- [2.3] THE Markdown_Converter SHALL make consecutive non-blank lines that start no other block into one paragraph
  `<p>`, removing each line's leading whitespace and the paragraph's trailing whitespace, and keeping the line
  breaks between its lines as `"\n"` characters.
  - Must not: join lines with spaces or drop the line breaks between them.
  - Example: `toHTML("a\nb")` → `<p data-line="0">a\nb</p>`.
  - Example: `toHTML("  indented para")` → `<p data-line="0">indented para</p>`.
  - Example: `toHTML("Hello\n    not code")` → `<p data-line="0">Hello\nnot code</p>` (an indented line continues a
    paragraph).

- [2.4] WHILE reading a paragraph, THE Markdown_Converter SHALL end it at a blank line or at a line that starts a
  code fence, an ATX heading, a thematic break, a block quote, a bullet item with text, an ordered item numbered 1
  with text, or an HTML block of a known block tag or comment (7.1).
  - Must not: end a paragraph at an ordered item numbered other than 1, or at an empty list item.
  - Example: `toHTML("a\n- b")` → `<p data-line="0">a</p><ul data-line="1" data-marker="-"><li data-line="1">b</li></ul>`.
  - Example: `toHTML("a\n2. b")` → `<p data-line="0">a\n2. b</p>`.
  - Example: `toHTML("a\n1. b")` → `<p data-line="0">a</p><ol data-line="1" data-marker="."><li data-line="1">b</li></ol>`.

- [2.5] WHEN a line has up to three spaces, then three or more of the same character `-`, `*` or `_` (optionally
  separated by spaces or tabs) and nothing else, THE Markdown_Converter SHALL make it a thematic break `<hr>`, also
  where the line could be read as a list item.
  - Must not: make a list item from a line that is a thematic break.
  - Example: `toHTML("***")` → `<hr data-line="0">`; `toHTML("- - -")` → `<hr data-line="0">`.

- [2.6] WHEN a line ends with two or more spaces, or with a backslash, and another line of the same paragraph
  follows, THE Markdown_Converter SHALL put a hard line break `<br>` there. `<br>`, `<br/>` and `<br />` (any
  case) written inside paragraph text are also hard line breaks.
  - Must not: add a break for a backslash at the end of the paragraph's last line.
  - Example: `toHTML("a  \nb")` → `<p data-line="0">a<br>b</p>`; `toHTML("a\\\nb")` → `<p data-line="0">a<br>b</p>`.
  - Example: `toHTML("a<br>b<BR />c")` → `<p data-line="0">a<br>b<br>c</p>`; `toHTML("line\\")` →
    `<p data-line="0">line\</p>`.

### Requirement 3: Code blocks

- [3.1] WHEN a line has up to three spaces then three or more backticks or tildes, THE Markdown_Converter SHALL
  start a fenced code block, unless the fence is backticks and the rest of the line contains a backtick. The first
  word of the rest of the line becomes the block's `data-lang` (attribute-escaped). The block ends at a line with
  a fence of the same character at least as long and nothing else but whitespace, or at the end of the document.
  Each code line loses up to as many leading spaces as the opening fence was indented. Output:
  `<pre data-lang="…"><code>…</code></pre>`, without `data-lang` when there is no info string.
  - Must not: format, link or unescape anything inside the code.
  - Example: `toHTML("```swift\nlet a = 1\n```")` → `<pre data-line="0" data-lang="swift"><code>let a = 1</code></pre>`.
  - Example: `toHTML("````\n```\n````")` → `<pre data-line="0"><code>```</code></pre>`.
  - Example: `toHTML("  ```\n  x\n   y\n  ```")` → `<pre data-line="0"><code>x\n y</code></pre>`.
  - Example: `toHTML("```a\"b\nx\n```")` → `<pre data-line="0" data-lang="a&quot;b"><code>x</code></pre>`.

- [3.2] WHEN a line starts with four or more spaces and isn't continuing a paragraph, THE Markdown_Converter SHALL
  start an indented code block of the following lines that start with four spaces or are blank, removing four
  spaces from each and dropping trailing blank lines.
  - Must not: start an indented code block inside a paragraph.
  - Example: `toHTML("    code\n    more")` → `<pre data-line="0"><code>code\nmore</code></pre>`.

- [3.3] THE Markdown_Converter SHALL escape `&`, `<` and `>` in code block content as `&amp;`, `&lt;` and `&gt;`.
  - Must not: show code content as HTML.
  - Example: `toHTML("```\n<b>&amp;</b>\n```")` → `<pre data-line="0"><code>&lt;b&gt;&amp;amp;&lt;/b&gt;</code></pre>`.

### Requirement 4: Block quotes

- [4.1] WHEN a line has up to three spaces then `>`, THE Markdown_Converter SHALL start a block quote of the
  following non-blank lines, removing `>` and one following space from each quoted line, taking in lazy
  continuation lines that start no other block, and converting the quoted lines as blocks inside `<blockquote>`.
  - Must not: keep the `>` markers in the quoted text.
  - Example: `toHTML("> quote\n> more")` → `<blockquote data-line="0"><p data-line="0">quote\nmore</p></blockquote>`.
  - Example: `toHTML("> - a\n> - b")` → a `<blockquote>` holding `<ul data-marker="-">` with items `a` and `b`.
  - Example: `toHTML(">> a")` → `<blockquote data-line="0"><blockquote data-line="0"><p data-line="0">a</p></blockquote></blockquote>`.

### Requirement 5: Lists

- [5.1] WHEN a line has up to three spaces, then a bullet `-`, `*` or `+` or 1–9 digits followed by `.` or `)`,
  then whitespace or the end of the line, THE Markdown_Converter SHALL start a list item. Bullet items make a
  `<ul data-marker="X">` (X the bullet character), ordered items an `<ol data-marker="D">` (D the delimiter), with
  `start="N"` when the first number N isn't 1.
  - Must not: make a list from a marker without following whitespace (`-a`, `1.a`).
  - Example: `toHTML("* a\n* b")` → `<ul data-line="0" data-marker="*"><li data-line="0">a</li><li data-line="1">b</li></ul>`.
  - Example: `toHTML("3. a\n4. b")` → `<ol data-line="0" data-marker="." start="3"><li data-line="0">a</li><li data-line="1">b</li></ol>`.
  - Example: `toHTML("1) a")` → `<ol data-line="0" data-marker=")"><li data-line="0">a</li></ol>`.

- [5.2] WHEN the next item has a different bullet character, a different ordered delimiter, or switches between
  bullet and ordered, or a thematic break follows, THE Markdown_Converter SHALL end the list there.
  - Must not: merge lists with different markers.
  - Example: `toHTML("- a\n* b")` → `<ul data-line="0" data-marker="-">…a…</ul><ul data-line="1" data-marker="*">…b…</ul>`.

- [5.3] THE Markdown_Converter SHALL give a list item the lines indented at least to its content column (the
  marker's indentation, the marker's width and the spaces after it, counting at most four), lazy continuation
  lines, and nested list items indented at least two spaces more than its own marker even when that is less than
  its content column. A blank line followed by a less-indented line ends the item.
  - Must not: nest a line that isn't indented enough into the item.
  - Example: `toHTML("- a\n  - b")` → `<ul data-line="0" data-marker="-"><li data-line="0">a<ul data-line="1" data-marker="-"><li data-line="1">b</li></ul></li></ul>`.
  - Example: `toHTML("1. a\n  - b")` → the `<ul>` of `b` nested inside the item `a`.

- [5.4] THE Markdown_Converter SHALL make a list loose when items are separated by blank lines or an item has a
  blank line between two of its blocks, wrapping each item's paragraphs in `<p>`; otherwise the list is tight and
  item text is not wrapped.
  - Must not: wrap a tight list's text in `<p>`.
  - Example: `toHTML("- a\n\n- b")` → `<ul data-line="0" data-marker="-"><li data-line="0"><p data-line="0">a</p></li><li data-line="2"><p data-line="2">b</p></li></ul>`.
  - Example: `toHTML("- a\n\n  b")` → one item holding `<p data-line="0">a</p><p data-line="2">b</p>`.

- [5.5] WHEN an item's text starts with `[ ]`, `[x]` or `[X]` followed by whitespace or the end of the line, THE
  Markdown_Converter SHALL make it a task item `<li class="task">` whose first child is
  `<input type="checkbox" contenteditable="false">` (with `checked` for x or X), and remove the box from the text.
  Task items can be in bullet or ordered lists.
  - Must not: make a task box from `[ ]` outside a list item.
  - Example: `toHTML("- [ ] todo\n- [x] done")` → `<ul data-line="0" data-marker="-"><li class="task" data-line="0"><input type="checkbox" contenteditable="false">todo</li><li class="task" data-line="1"><input type="checkbox" contenteditable="false" checked>done</li></ul>`.
  - Example: `toHTML("1. [x] done")` → an `<ol>` whose item is `<li class="task" data-line="0"><input type="checkbox" contenteditable="false" checked>done</li>`.

### Requirement 6: Tables

- [6.1] WHEN a line containing `|` is followed by a delimiter row (cells of one or more `-`, each with an optional
  leading and/or trailing `:`, separated by `|`), THE Markdown_Converter SHALL make a table: the first line is the
  header row, and the following non-blank lines containing `|` are body rows. Leading and trailing pipes are
  optional, cells are trimmed and formatted as inline text, and `\|` is a literal pipe. Output:
  `<table><thead><tr>…</tr></thead><tbody>…</tbody></table>`, without `<tbody>` when there are no body rows.
  - Must not: make a table when the second line isn't a delimiter row.
  - Example: `toHTML("a | b\n--|--\n1 | 2")` → `<table data-line="0"><thead><tr data-line="0"><th>a</th><th>b</th></tr></thead><tbody><tr data-line="2"><td>1</td><td>2</td></tr></tbody></table>`.
  - Example: `toHTML("| a | b |\n|---|---|\n| x \\| y | z |")` → body cells `<td>x | y</td><td>z</td>`.
  - Example: `toHTML("| a | b |\nnot sep")` → `<p data-line="0">| a | b |\nnot sep</p>`.

- [6.2] THE Markdown_Converter SHALL align each column from its delimiter cell (`:--` left, `--:` right, `:-:`
  center) with `style="text-align: left|right|center"` on every header and body cell of that column, and give
  every body row exactly as many cells as the header, adding empty cells or dropping extra ones.
  - Must not: leave a body row with more or fewer cells than the header.
  - Example: `toHTML("| a | b |\n| :-- | --: |\n| 1 | 2 |")` → `<table data-line="0"><thead><tr data-line="0"><th style="text-align: left">a</th><th style="text-align: right">b</th></tr></thead><tbody><tr data-line="2"><td style="text-align: left">1</td><td style="text-align: right">2</td></tr></tbody></table>`.
  - Example: `toHTML("| a | b |\n|---|---|\n| 1 |")` → body row `<td>1</td><td></td>`.
  - Example: `toHTML("| a |\n|---|\n| 1 | 2 |")` → body row `<td>1</td>` only.

### Requirement 7: Raw HTML

- [7.1] WHEN a line has up to three spaces then `<!--`, or an opening or closing tag of a known block element
  (address article aside blockquote body center details dialog dd div dl dt fieldset figcaption figure footer form
  h1–h6 header hr html legend li main menu nav ol p pre section summary table tbody td tfoot th thead tr ul, any
  case), or the line is a single tag of any name and nothing else, THE Markdown_Converter SHALL make it and the
  following lines up to a blank line a raw HTML block:
  `<div class="md-raw" contenteditable="false" data-raw="SOURCE">SANITISED</div>`, where SOURCE is the block's
  exact lines (attribute-escaped) and SANITISED is that HTML made safe (web-content-safety, Requirement 3).
  - Must not: change the block's source in `data-raw`.
  - Example: `toHTML("<div>\nhi\n</div>")` → `<div data-line="0" class="md-raw" contenteditable="false" data-raw="&lt;div&gt;\nhi\n&lt;/div&gt;"><div>\nhi\n</div></div>`.
  - Example: `toHTML("<!-- a -->\ntext\n\nafter")` → a raw block whose `data-raw` is `"<!-- a -->\ntext"`, then
    `<p data-line="3">after</p>`.
  - Example: `toHTML("<custom-el>")` → a raw block; `toHTML("<custom-el>text")` → `<p data-line="0">&lt;custom-el&gt;text</p>`.

- [7.2] THE Markdown_Converter SHALL show HTML tags inside paragraph text as literal text, except the line breaks of
  2.6.
  - Must not: render inline HTML elements.
  - Example: `toHTML("text <b>x</b>")` → `<p data-line="0">text &lt;b&gt;x&lt;/b&gt;</p>`.
  - Example: `toHTML("<span>inline</span>")` → `<p data-line="0">&lt;span&gt;inline&lt;/span&gt;</p>`.

### Requirement 8: Inline formatting

- [8.1] THE Markdown_Converter SHALL format `**x**` and `__x__` as `<strong>`, `*x*` and `_x_` as `<em>`,
  `***x***` and `___x___` as `<strong><em>`, and `~~x~~` as `<del>`, where the text just inside each delimiter is
  not whitespace, and `_`/`__` delimiters count only when not between a letter or digit and the text outside.
  Formatting can span lines and nest.
  - Must not: format `snake_case` words or a `*` with whitespace on its inner side.
  - Example: `toHTML("**b** *i* ~~s~~ `c`")` → `<p data-line="0"><strong>b</strong> <em>i</em> <del>s</del> <code>c</code></p>`.
  - Example: `toHTML("__b__ _i_ ***bi***")` → `<p data-line="0"><strong>b</strong> <em>i</em> <strong><em>bi</em></strong></p>`.
  - Example: `toHTML("*a **b** c*")` → `<p data-line="0"><em>a <strong>b</strong> c</em></p>`.
  - Example: `toHTML("snake_case_word")`, `toHTML("2 * 3 * 4")` and `toHTML("~~ s ~~")` stay plain text.

- [8.2] THE Markdown_Converter SHALL make a run of backticks, up to the next run of exactly the same length, a code
  span `<code>`, turning line breaks inside into spaces, removing one space from each end when both ends have one
  and the content isn't only spaces, and escaping its content with no formatting inside.
  - Must not: format text inside a code span.
  - Example: `toHTML("`` a`b ``")` → `<p data-line="0"><code>a`b</code></p>`.
  - Example: `toHTML("` a `")` → `<p data-line="0"><code>a</code></p>`; `toHTML("`a\nb`")` → `<code>a b</code>`.

- [8.3] WHEN a backslash precedes an ASCII punctuation character, THE Markdown_Converter SHALL show that character
  literally, with no formatting meaning. A backslash before any other character stays.
  - Must not: remove a backslash before a letter or digit.
  - Example: `toHTML("\\*not\\*")` → `<p data-line="0">*not*</p>`; `toHTML("\\<b>")` → `<p data-line="0">&lt;b&gt;</p>`.
  - Example: `toHTML("\\a")` → `<p data-line="0">\a</p>`.

- [8.4] THE Markdown_Converter SHALL show `<`, `>` and `&` in text literally, except an `&` that starts an entity
  reference (`&name;`, `&#123;`), which is kept so the entity shows as its character.
  - Must not: double-escape entity references.
  - Example: `toHTML("a & b < c")` → `<p data-line="0">a &amp; b &lt; c</p>`.
  - Example: `toHTML("&#169; &amp; &nbsp;")` → `<p data-line="0">&#169; &amp; &nbsp;</p>`.

### Requirement 9: Links and images

- [9.1] THE Markdown_Converter SHALL make `[text](url)`, `[text](url "title")` and `[text](url 'title')` a link
  `<a href="url" title="title">` with the text formatted (8.1). The URL may be written in `<…>` (then it may
  contain spaces) and may contain balanced parentheses; quotes in it are written `&quot;`.
  - Must not: format the URL or title.
  - Example: `toHTML("[x](http://e.com \"T\")")` → `<p data-line="0"><a href="http://e.com" title="T">x</a></p>`.
  - Example: `toHTML("[a](<my url>)")` → `<a href="my url">a</a>`; `toHTML("[a](u(1))")` → `<a href="u(1)">a</a>`.

- [9.2] THE Markdown_Converter SHALL make `![alt](src)` and `![alt](src "title")` an image `<img src alt title>`,
  with `alt` the alt text without formatting.
  - Must not: put formatting markup into `alt`.
  - Example: `toHTML("![alt](img.png)")` → `<p data-line="0"><img src="img.png" alt="alt"></p>`.
  - Example: `toHTML("![a *b*](x.png)")` → `<img src="x.png" alt="a *b*">`.

- [9.3] WHEN a line outside fenced code has up to three spaces then `[label]:` and a URL (optionally in `<…>`) and
  an optional title in `"…"`, `'…'` or `(…)`, THE Markdown_Converter SHALL take it as a reference definition: the
  line is removed from the output, and `[text][label]`, `[text][]`, `[label]` and the image forms `![…]` use it.
  Labels match ignoring case and with runs of whitespace as one space; the first definition of a label wins. A
  reference to an undefined label stays as text.
  - Must not: show definition lines, or take definitions from inside fenced code.
  - Example: `toHTML("[r][id]\n\n[id]: http://e.com \"Title\"")` → `<p data-line="0"><a href="http://e.com" title="Title">r</a></p>`.
  - Example: `toHTML("[r][]\n\n[R]: http://x")` → `<a href="http://x">r</a>`; `toHTML("[ID]\n\n[id]: http://x")` →
    `<a href="http://x">ID</a>`.
  - Example: `toHTML("[undefined][nope]")` → `<p data-line="0">[undefined][nope]</p>`.

- [9.4] THE Markdown_Converter SHALL make `<scheme:…>` with scheme `http`, `https`, `ftp` or `mailto` (any case) a
  link whose text is the URL.
  - Must not: link other schemes written in angle brackets.
  - Example: `toHTML("<https://e.com>")` → `<p data-line="0"><a href="https://e.com">https://e.com</a></p>`.

- [9.5] WHEN text at the start, or after whitespace or `(`, begins with `http://`, `https://` or `www.`, THE
  Markdown_Converter SHALL link the URL up to the next whitespace or `<`, leaving out trailing `. , : ; " ' ) ] * _ ~`
  characters; a `www.` link gets `http://` in its `href`.
  - Must not: include trailing punctuation in the link.
  - Example: `toHTML("see https://e.com.")` → `<p data-line="0">see <a href="https://e.com">https://e.com</a>.</p>`.
  - Example: `toHTML("www.e.com")` → `<a href="http://www.e.com">www.e.com</a>`.
  - Example: `toHTML("x https://e.com?a=1&b=2")` → `x <a href="https://e.com?a=1&amp;b=2">https://e.com?a=1&amp;b=2</a>`.
  - Example: `toHTML("(https://e.com)")` → `(<a href="https://e.com">https://e.com</a>)`.

### Requirement 10: Source line annotations

- [10.1] THE Markdown_Converter SHALL give every block element it writes for the document (headings, paragraphs,
  code blocks, rules, quotes, lists, tables and raw HTML blocks, at the top level and inside quotes and list
  items), every `<li>` and every table `<tr>` a `data-line` attribute: the 0-based number of the source line the
  block starts on, counting every line of the original text, including blank lines and removed reference
  definitions. It is the first attribute after the tag name, except on a task item, where `class="task"` comes
  first and `data-line` second (5.5).
  - Must not: renumber lines after a reference definition was removed; put any attribute but a task item's
    `class="task"` before `data-line`.
  - Example: `toHTML("line1\n\nline2")` → `<p data-line="0">line1</p><p data-line="2">line2</p>`.
  - Example: `toHTML("[id]: u\n\n# H")` → `<h1 data-line="2">H</h1>`.
  - Example: `toHTML("- a\n- b\n\n\n- c")` → items with `data-line` 0, 1 and 4.
  - Example: `toHTML("- a\n- [ ] b")` → `<ul data-line="0" data-marker="-"><li data-line="0">a</li><li class="task" data-line="1"><input type="checkbox" contenteditable="false">b</li></ul>`.
  - Decided: 2026-12-02. Task items keep 5.5's form, `<li class="task" data-line="0">`, which the code and the
    evidence already follow (D5, delta REV-2).

### Requirement 11: Writing blocks (DOM → Markdown)

- [11.1] THE Markdown_Converter SHALL write the root's blocks separated by one blank line, ending with a single
  `"\n"`, and SHALL return `""` when nothing has content.
  - Must not: end the Markdown with more than one line break.
  - Example: `fromHTML("<p>line1</p><p>line2</p>")` → `"line1\n\nline2\n"`.
  - Example: `fromHTML("<p>  </p>")` → `""`; `fromHTML("<h1></h1>")` → `""`; `fromHTML("<blockquote></blockquote>")` → `""`.

- [11.2] THE Markdown_Converter SHALL write a heading as its level of `#`, a space and its inline text (12.x), with
  line breaks inside it as spaces, and SHALL leave out an empty heading.
  - Must not: write a heading over more than one line.
  - Example: `fromHTML("<h2>a<br>b</h2>")` → `"## a b\n"`; `fromHTML("<h3>t <code>c</code></h3>")` → `"### t `c`\n"`.

- [11.3] THE Markdown_Converter SHALL write paragraphs and other containers (`div`, `section`, `article` and
  similar) as their content, and inline content that sits between blocks as a paragraph of its own.
  - Must not: drop text that isn't inside a block element.
  - Example: `fromHTML("<div>plain div</div>")` → `"plain div\n"`; `fromHTML("text only")` → `"text only\n"`.

- [11.4] WHEN a line of paragraph text would otherwise start a block, THE Markdown_Converter SHALL escape its start:
  `#`…`######` followed by a space or the line end → `\#`; `>` → `\>`; `-` or `+` followed by a space or the line
  end → `\-`, `\+`; a line of only `-` or only `=` → `\---`, `\===`; digits then `.` or `)` followed by a space or
  the line end → `1\.`, `1\)`. (A leading `*` is escaped by 12.5.)
  - Must not: escape `#tag`, or text where the character isn't at a line start.
  - Example: `fromHTML("<p>1. x</p>")` → `"1\\. x\n"`; `fromHTML("<p>+ x</p>")` → `"\\+ x\n"`;
    `fromHTML("<p>&gt; x</p>")` → `"\\> x\n"`; `fromHTML("<p>===</p>")` → `"\\===\n"`.
  - Example: `fromHTML("<p>#tag</p>")` → `"#tag\n"`.

- [11.5] THE Markdown_Converter SHALL write `<hr>` as `---`.
  - Must not: write other rule styles.
  - Example: `fromHTML("<hr>")` → `"---\n"`.

- [11.6] THE Markdown_Converter SHALL write a `<pre>` as a backtick-fenced code block: the fence is one backtick
  longer than the longest run of three or more backticks in the code, and at least three; the language after the
  opening fence comes from `data-lang`, or else a `lang-X` or `language-X` class on the inner `<code>`; the code is
  the block's text as displayed, with non-breaking spaces as spaces and trailing line breaks removed. An empty code
  block is the opening fence (with its language) and the closing fence.
  - Must not: write a fence that a line of the code would close.
  - Example: `fromHTML("<pre><code>has ``` inside</code></pre>")` → `"````\nhas ``` inside\n````\n"`.
  - Example: `fromHTML("<pre data-lang=\"js\"><code>x\n\n</code></pre>")` → `"```js\nx\n```\n"`.
  - Example: `fromHTML("<pre><code class=\"language-py\">x</code></pre>")` → `"```py\nx\n```\n"`.
  - Example: `fromHTML("<pre><code></code></pre>")` → `"```\n```\n"`.

- [11.7] THE Markdown_Converter SHALL write a list's items each starting with its marker: bullets use the list's
  `data-marker` (`-`, `*` or `+`, else `-`); ordered items are numbered consecutively from the `start` attribute
  (else 1) with the delimiter `)` when `data-marker` is `)`, else `.`. Continuation lines are indented by the
  marker's width. A task item writes `[x] ` or `[ ] ` after the marker, from its own checkbox's checked state.
  A list nested in an item, or directly inside a list (as WebKit makes when indenting), belongs to the item
  before it. A list is loose when any of its items holds a `<p>`: then items, and blocks within an item, are
  separated by blank lines. An empty item is its marker alone.
  - Must not: repeat the first number for every ordered item, or lose a task box's state.
  - Example: `fromHTML("<ul><li>a</li><ul><li>b</li></ul></ul>")` → `"- a\n  - b\n"`.
  - Example: `fromHTML("<ol start=\"5\"><li>a</li></ol>")` → `"5. a\n"`; `fromHTML("<ol data-marker=\")\"><li>a</li></ol>")` → `"1) a\n"`.
  - Example: `fromHTML("<ul data-marker=\"+\"><li>a</li></ul>")` → `"+ a\n"`.
  - Example: `fromHTML("<ul><li><p>a</p></li><li><p>b</p></li></ul>")` → `"- a\n\n- b\n"`.
  - Example: `fromHTML("<ul><li><input type=\"checkbox\">a<ul><li><input type=\"checkbox\" checked>b</li></ul></li></ul>")` → `"- [ ] a\n  - [x] b\n"`.
  - Example: `fromHTML("<ul><li></li></ul>")` → `"-\n"`; `fromHTML("<li>stray</li>")` → `"- stray\n"`.

- [11.8] THE Markdown_Converter SHALL write a block quote as its blocks, separated by blank lines, with every line
  prefixed `> ` and blank lines written as `>`.
  - Must not: leave a quoted line without its `>`.
  - Example: `fromHTML("<blockquote><p>a</p><p>b</p></blockquote>")` → `"> a\n>\n> b\n"`.

- [11.9] THE Markdown_Converter SHALL write a table as a pipe table: a header line from the first row, a delimiter
  line from the first row's cells' alignment (`text-align` style or `align` attribute: `:---` left, `:---:`
  center, `---:` right, else `---`), then one line per further row, as `| a | b |`. Every line has as many cells
  as the longest row (missing cells empty); pipes in cell text are written `\|`, line breaks in a cell `<br>`, and
  other newlines spaces.
  - Must not: leave an unescaped `|` in a cell.
  - Example: `fromHTML("<table><tr><td>a|b</td><td>c<br>d</td></tr></table>")` → `"| a\\|b | c<br>d |\n| --- | --- |\n"`.
  - Example: `fromHTML("<table><tr><th style=\"text-align: center\">a</th><th align=\"right\">b</th></tr><tr><td>1</td></tr></table>")` → `"| a | b |\n| :---: | ---: |\n| 1 |  |\n"`.

- [11.10] THE Markdown_Converter SHALL write a raw HTML block (`div.md-raw`) as its `data-raw` source exactly.
  - Must not: write its sanitised rendering, or reformat its source.
  - Example: `roundTrip("<div onclick=\"x()\">hi<script>bad()</script></div>\n")` →
    `"<div onclick=\"x()\">hi<script>bad()</script></div>\n"`.

### Requirement 12: Writing inline text (DOM → Markdown)

- [12.1] THE Markdown_Converter SHALL write `strong`/`b` as `**…**`, `em`/`i` as `*…*`, `del`/`s`/`strike` as
  `~~…~~` and `code`/`kbd`/`samp`/`tt` as a code span; a `span` styled bold (`font-weight` bold or 600 and above),
  italic, with a line-through decoration, or with a monospace font family (containing mono, menlo, courier or
  consolas) is written the same way. A `b`/`strong` whose `font-weight` is normal or 100–500, or an `em`/`i` whose
  `font-style` is normal, is plain text; other inline elements (such as `u`) write only their content.
  - Must not: write formatting for elements styled back to normal.
  - Example: `fromHTML("<p><span style=\"font-weight: bold\">x</span></p>")` → `"**x**\n"`.
  - Example: `fromHTML("<p><span style=\"font-family: Menlo\">x</span></p>")` → `` "`x`\n" ``.
  - Example: `fromHTML("<p><b style=\"font-weight: normal\">x</b></p>")` → `"x\n"`; `fromHTML("<p><u>under</u></p>")` → `"under\n"`.
  - Example: `fromHTML("<p><em><strong>x</strong></em></p>")` → `"***x***\n"`.

- [12.2] THE Markdown_Converter SHALL merge adjacent elements of the same formatting into one run, and SHALL not
  repeat a formatting already open around it.
  - Must not: write `****` between adjacent bold elements.
  - Example: `fromHTML("<p><b>a</b><b>b</b></p>")` → `"**ab**\n"`; `fromHTML("<p><del>x</del><s>y</s></p>")` → `"~~xy~~\n"`.
  - Example: `fromHTML("<p><strong>a<strong>b</strong></strong></p>")` → `"**ab**\n"`.

- [12.3] THE Markdown_Converter SHALL move whitespace at the inner edges of a formatted run outside its delimiters,
  and SHALL write no delimiters for a run with no text.
  - Must not: write a delimiter next to whitespace on its inner side.
  - Example: `fromHTML("<p><strong>a </strong>b</p>")` → `"**a** b\n"`.

- [12.4] THE Markdown_Converter SHALL write a code span with a backtick fence one longer than the longest run of
  backticks in its text, padded with a space on each side when the text starts or ends with a backtick or is
  wrapped in spaces, with line breaks and non-breaking spaces as spaces; an empty code element writes nothing.
  - Must not: write a code span that its own backticks would close early.
  - Example: `fromHTML("<p><code>a`b</code></p>")` → ``"``a`b``\n"``; `fromHTML("<p><code>`a</code></p>")` → ``"`` `a ``\n"``.

- [12.5] THE Markdown_Converter SHALL escape text so it reads back as the same text: `\` and `` ` `` always;
  `~~` as `\~\~`; `*` unless it has a space on both sides; `_` unless it has a letter or digit on both sides;
  `[` and `]` when the text contains a bracketed pair or `](`; `<` before a letter, `/`, `!` or `?`; and `&`
  starting an entity-like `&name;`.
  - Must not: escape characters that can't be read as Markdown syntax, such as `a * b`, `x_y` or a lone `<`.
  - Example: `fromHTML("<p>a*b</p>")` → `"a\\*b\n"`; `fromHTML("<p>a * b</p>")` → `"a * b\n"`.
  - Example: `fromHTML("<p>a_b _c</p>")` → `"a_b \\_c\n"`; `fromHTML("<p>a [b] c</p>")` → `"a \\[b\\] c\n"`.
  - Example: `fromHTML("<p>&lt;div&gt;</p>")` → `"\\<div>\n"`; `fromHTML("<p>&amp;copy;</p>")` → `"\\&copy;\n"`.
  - Example: `fromHTML("<p>~~x~~</p>")` → `"\\~\\~x\\~\\~\n"`; `fromHTML("<p>\\ back</p>")` → `"\\\\ back\n"`.

- [12.6] THE Markdown_Converter SHALL write runs of spaces and tabs as one space and non-breaking spaces as spaces,
  drop spaces at the start and end of lines and of each block, and collapse several line breaks in text into one.
  - Must not: keep runs of spaces that Markdown would collapse anyway.
  - Example: `fromHTML("<p>  lots   of   space  </p>")` → `"lots of space\n"`; `fromHTML("<p>x\n\n\ny</p>")` → `"x\ny\n"`.

- [12.7] THE Markdown_Converter SHALL write `<br>` as a backslash hard break (`\` then a line break), dropping
  breaks at the end of a block.
  - Must not: write trailing-space hard breaks.
  - Example: `fromHTML("<p>a<br>b</p>")` → `"a\\\nb\n"`; `fromHTML("<p>a<br></p>")` → `"a\n"`.

- [12.8] THE Markdown_Converter SHALL write a link as `[text](href)` or `[text](href "title")`, with spaces in the
  address as `%20`, `(` and `)` as `%28` and `%29` when they aren't balanced, and `"` in the title as `&quot;`.
  A link whose text is exactly its `href`, which starts `http://` or `https://` and doesn't end in
  `. , : ; " ' ) ] * _ ~`, is written as the bare URL. A link without `href` writes only its text.
  - Must not: write an address that Markdown would end early (a space or unbalanced parenthesis).
  - Example: `fromHTML("<p><a href=\"https://e.com\">https://e.com</a></p>")` → `"https://e.com\n"`.
  - Example: `fromHTML("<p><a href=\"https://e.com/x.\">https://e.com/x.</a></p>")` → `"[https://e.com/x.](https://e.com/x.)\n"`.
  - Example: `fromHTML("<p><a href=\"u v\">x</a></p>")` → `"[x](u%20v)\n"`; `fromHTML("<p><a href=\"u(1\">x</a></p>")` → `"[x](u%281)\n"`.
  - Example: `fromHTML("<p><a>no href</a></p>")` → `"no href\n"`.

- [12.9] THE Markdown_Converter SHALL write an image as `![alt](src)` or `![alt](src "title")`, with the alt text
  escaped (12.5) and the address encoded as for links.
  - Must not: lose an image's title.
  - Example: `fromHTML("<p><img src=\"a b.png\" alt=\"x*\" title='q\"t'></p>")` → `"![x\\*](a%20b.png \"q&quot;t\")\n"`.
  - Example: `fromHTML("<p><img src=\"a.png\"></p>")` → `"![](a.png)\n"`.

- [12.10] THE Markdown_Converter SHALL write nothing for `input`, `script`, `style` and `template` elements in
  inline content.
  - Must not: write script or style content as text.
  - Example: `fromHTML("<p>x<script>bad</script>y</p>")` → `"xy\n"`.

- [12.11] THE Markdown_Converter SHALL report through `Markdown.isInlineCode(node)` whether a node is an element it
  writes as a code span (12.1).
  - Must not: report true for code blocks' text or for non-element nodes.
  - Example: `isInlineCode(<code>)`, `isInlineCode(<kbd>)` and `isInlineCode(<span style="font-family: Menlo">)` →
    true; `isInlineCode(<b>)` and `isInlineCode(text node)` → false.

### Requirement 13: Round trip

- [13.1] WHEN a document is written in the converter's own style, THE Markdown_Converter SHALL give it back byte for
  byte from `roundTrip`. Its own style is: ATX headings `# Title`; paragraphs whose lines don't start with a block
  marker, with single spaces and no trailing spaces; hard breaks as a trailing backslash; `**`, `*`, `***` and `~~`
  emphasis; code spans; inline links and images with URL-safe addresses; bare `http(s)` URLs; backtick-fenced code
  with an optional language; `---` rules; `> ` quotes (with `>` on blank lines); lists with `-`, `*` or `+` bullets
  or `.`/`)` numbers counting up by one from their start, continuation indented by the marker width, nested
  ordered lists starting at 1, task boxes, tight or loose (a loose nested list makes its parent loose); pipe tables
  as `| a | b |` with a `---`, `:---`, `:---:` or `---:` delimiter row; raw HTML blocks; blocks separated by one
  blank line; and a final line break.
  - Must not: change any byte of such a document.
  - Example: `roundTrip("**b** *i* ~~s~~ `c`\n")` → the same; `roundTrip("```swift\nlet a = 1\n```\n")` → the same.
  - Example: `roundTrip("- [ ] todo\n- [x] done\n")`, `roundTrip("3. a\n4. b\n")`, `roundTrip("1) a\n2) b\n")`,
    `roundTrip("- a\n\n- b\n")`, `roundTrip("> - a\n> - b\n")` and `roundTrip("1. a\n   - b\n")` → each the same.
  - Example: `roundTrip("| a | b |\n| :--- | ---: |\n| 1 | 2 |\n")` → the same.
  - Example: `roundTrip("[x](http://e.com \"T\")\n")`, `roundTrip("![alt](img.png)\n")`,
    `roundTrip("see https://e.com.\n")` and `roundTrip("[link **bold**](u)\n")` → each the same.
  - Example: `roundTrip("\\*not\\*\n")`, `roundTrip("\\# not heading\n")`, `roundTrip("1\\. not list\n")`,
    `roundTrip("a & b < c\n")`, `roundTrip("a_b_c\n")` and `roundTrip("emoji 😀 and ünïcode\n")` → each the same.
  - Example: `roundTrip("````\n```\n````\n")` and `roundTrip("a\\\nb\n")` → each the same; `roundTrip("")` → `""`.

- [13.2] WHEN a document is generated at random from the forms in 13.1 (headings, paragraphs of words with
  letters, digits, accents and emoji, emphasis, code spans, links, images, hard breaks, lists of every marker with
  nesting and task boxes, quotes, fenced code, tables of every alignment, rules and raw `<div>` blocks), THE
  Markdown_Converter SHALL give it back unchanged from `roundTrip`, over at least 100 generated documents.
  - Must not: rely on the generator avoiding a form listed in 13.1.
  - Example: `"# ~~alpha 2 beta~~\n\n```js\n  indented\n```\n\n##### [alpha é 😀](docs/page.md)\n"` → the same.

- [13.3] WHEN a document uses other forms, THE Markdown_Converter's `roundTrip` SHALL rewrite them in its own style
  and keep how the document renders.
  - Must not: change how the document renders.
  - Example: setext `"Title\n=====\n"` → `"# Title\n"`; `"## Closing ##\n"` → `"## Closing\n"`.
  - Example: `"__b__ _i_ ***bi***\n"` → `"**b** *i* ***bi***\n"`; `"**a****b**\n"` → `"**ab**\n"`.
  - Example: `"~~~\nx\n~~~\n"` → `"```\nx\n```\n"`; `"    code\n    more\n"` → `"```\ncode\nmore\n```\n"`.
  - Example: `"***\n"` → `"---\n"`; `"a  \nb\n"` → `"a\\\nb\n"`; `"trailing  \n"` → `"trailing\n"`.
  - Example: `"[r][id]\n\n[id]: http://e.com\n"` → `"[r](http://e.com)\n"`; `"<https://e.com>\n"` → `"https://e.com\n"`;
    `"www.e.com\n"` → `"[www.e.com](http://www.e.com)\n"`; `"[a](<my url>)\n"` → `"[a](my%20url)\n"`.
  - Example: `"&copy;\n"` → `"©\n"`; `"Tab\there\n"` → `"Tab here\n"`; `"a  b\n"` → `"a b\n"`;
    `"text\n\n\n\nmore\n"` → `"text\n\nmore\n"`; `"  indented para\n"` → `"indented para\n"`.
  - Example: `"|a|b|\n|-|-|\n|1|2|\n"` → `"| a | b |\n| --- | --- |\n| 1 | 2 |\n"`; `"1. a\n1. b\n"` → `"1. a\n2. b\n"`.
  - Example: `"> # h\n> para\n"` → `"> # h\n>\n> para\n"`; `"`` a`b ``\n"` → `"``a`b``\n"`; `"[ ] not task\n"` →
    `"\\[ \\] not task\n"`.

### Requirement 14: Running the converter

- [14.1] THE Converter_Host SHALL give, for `html(for:)`, `markdown(fromHTML:)` and `roundTrip(_:)`, exactly what
  the harness page's `harnessToHTML`, `harnessFromHTML` and `harnessRoundTrip` give for the same input, and SHALL
  report a script exception as `MarkdownConversionError.scriptFailed` with its message.
  - Must not: return a result that differs from the script's.
  - Example: `try await converter.html(for: "# T")` → `"<h1 data-line=\"0\">T</h1>"`.
  - Example: `try await converter.roundTrip("__b__\n")` → `"**b**\n"`.

### Requirement 15: Front matter

- [15.1] WHEN a document's first line is `---` and a later line is `---` or `...`, each with nothing after it but
  spaces or tabs, THE Markdown_Converter SHALL make those two lines and the lines between them the document's
  front matter, one block before the rest: `<div data-line="0" class="md-raw md-front-matter"
  contenteditable="false" data-raw="SOURCE">FIELDS</div>`, where SOURCE is the front matter's lines exactly as
  written (attribute-escaped, joined by `"\n"`) and FIELDS is the list of its fields (15.2). The lines after it
  are converted as the rest of the document (Requirements 2–9) and keep their own line numbers (Requirement 10);
  the front matter's own lines are not Markdown, so none of those requirements reads them.
  - Must not: change SOURCE, its tabs and trailing spaces included; start front matter at a `---` that isn't the
    document's first line, or at a first line with spaces before the `---`; take a reference definition (9.3)
    from the front matter.
  - Example: `toHTML("---\nkind: add\n---\nWhy")` → `<div data-line="0" class="md-raw md-front-matter"
    contenteditable="false" data-raw="---\nkind: add\n---"><dl><dt>kind</dt><dd>add</dd></dl></div><p
    data-line="3">Why</p>` (the whole output).
  - Example: `toHTML("--- \na: 1\n...\t\n\n# T")` → a front matter block whose `data-raw` is `"--- \na: 1\n...\t"`,
    then `<h1 data-line="4">T</h1>`.
  - Example: `toHTML("---\nno end")` → `<hr data-line="0"><p data-line="1">no end</p>`;
    `toHTML(" ---\na: 1\n---")` → `<hr data-line="0"><h2 data-line="1">a: 1</h2>`; `toHTML("x\n\n---\na: 1\n---")` → `<p data-line="0">x</p><hr
    data-line="2"><h2 data-line="3">a: 1</h2>` (no front matter in any of them).
  - Example: `toHTML("---\n[id]: http://e.com\n---\n[r][id]")` → a front matter block, then `<p
    data-line="3">[r][id]</p>` (the definition isn't read).
  - Example: `toHTML("---\n\tkey: a\n---")` → a front matter block whose `data-raw` is `"---\n\tkey: a\n---"`;
    `toHTML("---\n---")` → `<div data-line="0" class="md-raw md-front-matter" contenteditable="false"
    data-raw="---\n---"><dl></dl></div>`.
  - Decided: 2026-12-07. Front matter is marked as YAML and Jekyll mark it, so a document that starts with a rule
    and has a later `---` line is read as front matter too, and kept exactly. It is a raw block (`md-raw`), so the
    editor shows it but doesn't edit it, and writes it back as its source, as it does raw HTML (7.1, 11.10).

- [15.2] THE Markdown_Converter SHALL list the front matter's fields as FIELDS (15.1): one `<dl>`, in order, made
  from the lines between its first and last lines:
  - a line that starts with neither a space, a tab, `#` nor `-`, and has a `:` followed by a space, a tab or the
    line's end, starts a field: its `<dt>` is the text before the first such `:`, and its `<dd>` the text after
    it, trimmed;
  - a line that starts with a space, a tab or `-` and isn't blank adds a line to the `<dd>` of the entry before it,
    if there is one, and an entry's added lines lose the leading spaces and tabs they all start with, compared
    character by character;
  - any other line that isn't blank is an entry of its own: an empty `<dt>`, and the line, trimmed, as its `<dd>`.

  The lines of a `<dd>` are joined by `"\n"`, leaving out an empty first line. Trimming removes spaces and tabs at
  both ends, nothing else. All text is escaped and shown as written, with no formatting, links or entity references.
  - Must not: drop or format the text of a line that isn't blank; list a blank line; read YAML values, so quotes,
    comments and brackets stay as written.
  - Example: `toHTML("---\nclear: 0.3\nowners:\n  spec: \"@a\"\n  product: \"@b\"\nunits: [x, y]\n---")` → FIELDS
    `<dl><dt>clear</dt><dd>0.3</dd><dt>owners</dt><dd>spec: "@a"\nproduct: "@b"</dd><dt>units</dt><dd>[x,
    y]</dd></dl>`.
  - Example: `"---\nvisible: true  # docs\nrun: \"cd u && swift test\"\n---"` → `<dt>visible</dt><dd>true  #
    docs</dd><dt>run</dt><dd>"cd u &amp;&amp; swift test"</dd>`.
  - Example: `"---\n# note\ntags:\n- a\n-   b\n\ntext only\nurl: http://e.com/x\nkey:value\n---"` →
    `<dt></dt><dd># note</dd><dt>tags</dt><dd>- a\n-   b</dd><dt></dt><dd>text only</dd><dt>url</dt><dd>http://e.com/x</dd><dt></dt><dd>key:value</dd>`.
  - Example: `"---\ndescription: >\n  first\n    second\n---"` → `<dt>description</dt><dd>&gt;\nfirst\n  second</dd>`;
    `"---\n  indented: x\nkey:\n---"` → `<dt></dt><dd>indented: x</dd><dt>key</dt><dd></dd>`.
  - Example: `"---\nowners:\n  # who signs\n  spec: a\n# end\n  more\n---"` → `<dt>owners</dt><dd># who signs\nspec:
    a</dd><dt></dt><dd># end\nmore</dd>`.
  - Example: `"---\ntitle: <b>*x*</b> &amp; y\n---"` → `<dt>title</dt><dd>&lt;b&gt;*x*&lt;/b&gt; &amp;amp; y</dd>`.

- [15.3] THE Markdown_Converter SHALL write the first front matter block (`div.md-raw.md-front-matter`) among the root's
  children as its `data-raw` source exactly, before every other block, wherever it is among them. Any other front
  matter block is a raw block like any other, written where it stands (11.10).
  - Must not: write the fields' text in place of the source; write anything before the front matter.
  - Example: `fromHTML("<div class=\"md-raw md-front-matter\" contenteditable=\"false\" data-raw=\"---\na:
    1\n---\"><dl><dt>a</dt><dd>2</dd></dl></div><p>x</p>")` → `"---\na: 1\n---\n\nx\n"`.
  - Example: `fromHTML("<p>typed</p><div class=\"md-raw md-front-matter\" contenteditable=\"false\" data-raw=\"---\na:
    1\n---\"><dl></dl></div><p>x</p>")` → `"---\na: 1\n---\n\ntyped\n\nx\n"`.
  - Example: `fromHTML("<div class=\"md-raw md-front-matter\" contenteditable=\"false\" data-raw=\"---\na:
    1\n---\"><dl></dl></div><p>x</p><div class=\"md-raw md-front-matter\" contenteditable=\"false\"
    data-raw=\"---\nb: 2\n---\"><dl></dl></div>")` → `"---\na: 1\n---\n\nx\n\n---\nb: 2\n---\n"`.
  - Decided: 2026-12-07. A document keeps its front matter only while the front matter comes first, so text typed
    above the block is written after it. A document pasted as plain text (rendered-editing#7.5) brings its front
    matter block with it: written first when the document had none, and as its exact source where it was pasted
    when it had.

- [15.4] WHEN a document starts with front matter, THE Markdown_Converter's `roundTrip` SHALL give back the front
  matter byte for byte, then, if anything follows it, one blank line and the rest of the document as Requirement 13
  writes it.
  - Must not: change any byte of the front matter.
  - Example: `roundTrip("---\nclear: 0.3\nspec: x\n---\n\n# T\n")` → the same.
  - Example: `roundTrip("---\nkind: add\n---\nWhy\n")` → `"---\nkind: add\n---\n\nWhy\n"`.
  - Example: `roundTrip("---\n# c\n\tx:  y \n...\n")` → the same.
  - Example: a document of random front matter (fields, indented and `-` lines, comments, blank lines, quotes,
    tabs, trailing spaces, closed by `---` or `...`) followed by a document generated as in 13.2 → its front
    matter comes back byte for byte and the rest as `roundTrip` gives the rest alone, over at least 100 documents.
