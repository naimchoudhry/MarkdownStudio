# What app/ must wire (collected from the unit builders' reports)

app/ is the composition root (see clear/rules.md): the @main app, scenes, the document window's SwiftUI
composition (the original `MarkdownStudio/ContentView.swift`, `MarkdownStudioApp.swift`, `AppAppearance.swift`'s
AppDelegate, `ActiveDocument.swift`'s WindowReader, and the Commands in `AppCommands.swift`), and nothing else.
It may import implementations. It holds no feature logic: every rule lives in a unit.

## App-wide objects (one each, created at launch)
- Zoom: `ViewOptionsUnit.makeZoom(defaults: .standard)`; pinch: `makePinchToZoom(zoom:)`, call `pinch.start()` in
  `applicationWillFinishLaunching`; appearance: `makeAppearance(defaults: .standard, apply:)` where apply sets
  `NSApp.appearance` (.darkAqua / nil / .aqua), and `applyStoredAppearance()` in `applicationWillFinishLaunching`.
- Window placement: `WindowPlacementUnit.migrateTabBarSetting(defaults:)` at launch;
  `makeWindowPlacement(defaults:readableTypes: DocumentFilesUnit.readableContentTypes, environment:)` with an
  environment: `frontDocumentWindow` from the document-window registry, `makeNewDocument` =
  `NSDocumentController.shared.newDocument(nil)`, `chooseFilesToOpen` = NSOpenPanel (multiple), `openDocument(at:)`
  returns false when already open or failed. Call `launchDidSettle()` after `launchSettleDelay` from
  `applicationDidFinishLaunching`. Per window: `configureTabbing`, `place`, `handleNewTabButton`.
- Document-window registry: `DocumentWindowUnit.makeRegistry(environment: makeAppEnvironment(), isRenderedPaneFocused:)`
  over a per-window Entry class holding that window's controllers; call `registry.startObservingWindows()` once.
  It's an ObservableObject: menus need the concrete type from DocumentWindowUnit for `@ObservedObject`.
- File path settings: `FilePathDisplayUnit.makeSettings(defaults: .standard)`.
- Local files: `LocalFilesUnit.makeFolderAccess(defaults: .standard, bookmarks: makeSystemBookmarks(),
  chooser: makeOpenPanelChooser())` and `makeFileServer(access:readFile: { try Data(contentsOf: $0) })`.
- Rendered page resources: `RenderedPageResources` from `MarkdownEditingUnit.editorPageHTML(converterScript:
  MarkdownFormatUnit.converterScriptSource, tokenizerScript: SyntaxColouringUnit.tokenizerScriptSource)` and
  `HTMLEditingUnit.editingScriptSource`.
- Shared tokenizer and matcher: `SyntaxColouringUnit.makeTokenizer()`, `FindReplaceUnit.makeTextMatcher()`.
- Help: `HelpUnit.makeGuideNavigation()`; Guide and Version History `Window` scenes with the `HelpWindows` ids and
  sizes; `render` = `RenderedPaneUnit.makeReadOnlyView(markdown:zoom: <current zoom>, resources:)`; version from
  `versionText(bundleInfo: Bundle.main.infoDictionary)`; `openWindow` from `@Environment(\.openWindow)`.

## Document scene
`DocumentGroup(newDocument: DocumentFilesUnit.Document())` (the unit's `MarkdownDocument`), default size 1100×720.
Format follows `file.fileURL` via `DocumentFilesUnit.format(for:)` (document-files#4.6). Map it to
`WindowContentKind`: .markdown / .html by kind, .json when syntaxLanguage == "json", otherwise .text.

## Per window (one each per document window/tab)
- Find: `FindReplaceUnit.makeFindController(beep: { NSSound.beep() })`. Find bar (`makeFindBar`) at the top while
  visible, `showsTargetPicker` = two-pane && source pane visible. Toolbar `makeFindToolbarButton`. Force
  `target = .source` for single-pane files (find-replace 8.3); call `sourcePaneDidHide()` when the source pane
  hides (8.4) and focus the rendered pane.
- Linked scrolling: `LinkedScrollingUnit.makeController(defaults: .standard, now: { .now },
  isPinching: { pinch.isPinching })`. Toolbar `makeScrollLinkControl` only for two-pane documents.
- Pane layout: `DocumentWindowUnit.makePaneLayout(split:)`, `attach(layout, to: window)`,
  `layout.configure(formatName:kind:)` when the format changes, `applyInitialSplit()` on appear for two-pane docs.
  When the source pane is shown again: wait 50 ms, `restoreSourcePaneWidth()`, wait 100 ms,
  `scroll.align(to: .rendered)`, again after 400 ms (document-window#2.5/2.6, linked-scrolling 5.2).
- Editor controller: `RenderedPaneUnit.makeEditorController()` (must be this one; the pane downcasts).
  `makeRenderedPane(text:configuration:)` with `leadingAccessory` = `DocumentWindowUnit.makeSourcePaneButton(layout:)`
  while the source pane is hidden, else nil. Recreate the rendered pane if the document's kind changes between
  Markdown and HTML (give it an `.id(kind)`).
- Source pane: `SourcePaneUnit.makeSourceEditorView(text:settings:dependencies:)`; settings: zoom, syntaxLanguage
  from the format ("json" turns folding on; "html" for HTML; nil for Markdown and plain text), background `.paper`
  for Markdown/HTML and `.plain` otherwise; dependencies: the window's find controller, linked-scrolling
  controller, matcher, tokenizer, a clock, and for JSON files a window-owned `JSONFoldingUnit.makeFolding()`
  (keep a strong reference: the pane holds it weakly).
- Source header: `DocumentWindowUnit.makeSourceHeader(text:formatName:kind:layout:foldAll:unfoldAll:)`, passing
  foldAll/unfoldAll only for JSON files; json-folding also offers `makeHeaderButtons(folding:)` (use one, not both:
  check document-window#3.4 and json-folding's header clauses).
- Revert: a `DocumentRevertHost` adapter per tab holding its window weakly: shows the NSAlert sheet with
  `DocumentRevertText`, replaces the text through the document binding (undoable), calls the NSDocument's
  `revertToSaved` / `browseVersions`. `DocumentFilesUnit.makeRevertModel(host:)`.
- Status bar (while `settings.showsStatusBar`): `FilePathDisplayUnit.makeStatusBar(fileURL:accessory:)` with the
  accessory = `makeRevertMenu(model:text:)` only while the text differs from what the tab opened (document-files#7.1).
- Titles: `makeTitleUpdater(fileURL:showsPath:)` as a background view.
- Toolbar (primary action, order per document-window#4.1): Show File Path button, Dark Mode menu, zoom buttons,
  linked-scrolling control (two-pane only), Find button.
- A WindowReader-style NSViewRepresentable passes the window to `DocumentWindowUnit.prepareWindow`,
  `attach(layout, to:)`, `registry.register`, and window placement.

## Menus (Commands)
- File: after New items, `WindowPlacementUnit.makeFileMenuItems(placement:)`; after Save, "Revert to Last Opened…"
  ⌥⌘Z: beep when there's no front document or `await model.revertToLastOpened()` returns `.unavailable`.
- Edit ▸ Find: `CommandGroup(replacing: .textEditing)` built from `FindReplaceUnit.findMenu`, calling `perform` on
  the front window's find controller.
- Format menu and View ▸ Outline: built from `RenderedPaneMenus`, acting on the front window's editor controller;
  Format items enabled only while `formattingState.focused`.
- View (before .toolbar): zoom items, source pane item (`makeSourcePaneMenuItem(frontLayout:)`), path/status bar
  items (`FilePathDisplayUnit.makeMenuItems`), Dark Mode items, linked-scrolling items from
  `LinkedScrollingUnit.viewMenuItems(sourceName:)` (⌥⌘ + key; "Markdown" when there's no front document), Outline.
- Help: `CommandGroup(replacing: .help)` with `HelpUnit.makeHelpMenuItems(navigation:openWindow:)`.

Check each spec's clauses for the menus, toolbar and window (document-window, view-options, file-path-display,
window-placement, help, find-replace, linked-scrolling, rendered-editing, outline-folding, document-files Revert)
so the order, titles and shortcuts match.
