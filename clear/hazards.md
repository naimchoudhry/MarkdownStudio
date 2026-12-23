# Hazards

The situations that have produced late faults in Markdown Studio: faults found after the evidence passed, or in a release.
Every spec delta answers each one under a `**Hazards:**` label, before Gate 1: `- H<n>: <the clauses it bears on and what
they ask for there>`, or `- H<n>, H<m>–H<k>: don't apply, <why>`. Where one bears on the change and no clause covers it,
add the clause, an Example or a Must not line. Keep the list to about ten. A late fault of a new kind adds a line, and a
line that has caught nothing for a long time goes, each with a process delta (CLEAR 0.8, PROC-20).

- H1: An edit still waiting to be written when the document is saved, closed or quit (MS-2: ⌘S, ⌘W and ⌘Q straight
  after typing lost the last edit).
- H2: Something in the document that the rendered pane doesn't edit and must write back exactly: front matter, raw HTML,
  overlapping tags, entities, a byte order mark (MS-1: any edit turned front matter into a heading; others in 2.0).
- H3: Text, a file or a pattern long or awkward enough to hold up the main thread (MS-3: a regular expression that never
  returned froze the app, unsaved changes and all).
- H4: A shortcut or menu item that macOS keeps for itself or changes (MS-4: macOS took ⌘? off the Guide's menu item).
- H5: A file whose name says little or changes: no extension, one not known, renamed while it is open (MS-5: scripts with
  no extension opened without colours).
- H6: Two windows or tabs at once: what they share and what each keeps (2.0: Link Scrolling differed from window to
  window, and a window was placed twice).
- H7: A change in one pane that moves the other's scroll position, insertion point or divider: linked scrolling, undo,
  hiding a pane, collapsing sections (1.3 and 2.0: jumps to the top, a lost insertion point, a divider put back).
- H8: An address or path that comes from the document: a disguised `javascript:` link, a link inside raw HTML, a symbolic
  link out of an allowed folder (2.0).
- H9: The owner's other Mac, with Xcode 26.4 and Swift 6.3.1: code that builds here and not there (2.1.1: `Bundle.module`'s
  isolation, and a compiler crash).
- H10: The largest text size, VoiceOver, the keyboard alone and reduced motion: how a new screen or control is read, worked
  and moved through (CLEAR 0.8 names these; no fault found here yet, as nothing has checked them).
