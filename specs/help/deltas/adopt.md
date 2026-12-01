---
kind: adopt
ticket: adopt
clauses: { add: [all] }
tier: 3
emergency: false
---
**Why:** adopting existing behaviour. These clauses describe release 1.7's Help menu (`HelpCommands` in
`AppCommands.swift`), the guide window (`Guide/GuideView.swift`, the structure of `Guide/GuideContent.swift`) and
Version History (`Guide/VersionHistory.swift`), and the two windows declared in `MarkdownStudioApp.swift`.

**Expected radius:** help. Consumers: app/ (Help menu, the two `Window` scenes, wiring the renderer from
rendered-pane's `makeReadOnlyView(markdown:zoom:)` into `render: (String) -> AnyView` at the current zoom).
Help does not import RenderedPane.

**Open questions:**

1. **Search also matches Markdown syntax (3.2):** the text searched is the section's Markdown source, so a search
   for "|" or "**" matches tables or bold text, and a word split by formatting (`**bo**ld`) doesn't match "bold".
2. **Searching doesn't select a result (3.3):** the detail keeps showing a section the search has hidden.
3. **Trimming (3.2)** removes spaces and tabs but not newlines, so a pasted query ending in a newline matches
   almost nothing. Harmless, recorded.
4. **Version History content** (the releases' text) is content, kept in `src/`; 4.2 fixes its shape and heading
   order only. CLAUDE.md requires every user-visible change to add to it: that stays a process rule.
5. **The guide's Welcome page** still says every document window has two panes, which is no longer true for text
   files (since 1.3). Content fix, outside these clauses.
