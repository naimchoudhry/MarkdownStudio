// clear-implements: find-replace#4.4
// clear-implements: find-replace#4.6
// clear-implements: find-replace#4.7
// clear-implements: find-replace#6.1
// clear-implements: find-replace#6.3
// clear-implements: find-replace#6.5
// clear-implements: find-replace#6.7
// clear-implements: find-replace#10.1
// clear-implements: find-replace#10.2
// clear-implements: find-replace#10.3
// clear-implements: find-replace#10.5
// clear-implements: find-replace#11.7
// clear-implements: find-replace#12.1
// clear-implements: json-folding#1.1
// clear-implements: json-folding#3.1
// clear-implements: json-folding#3.2
// clear-implements: json-folding#4.1
// clear-implements: linked-scrolling#4.5
// clear-implements: linked-scrolling#7.1
// clear-implements: linked-scrolling#7.2
// clear-implements: linked-scrolling#7.3
// clear-implements: source-pane#1.1
// clear-implements: source-pane#1.2
// clear-implements: source-pane#1.3
// clear-implements: source-pane#1.4
// clear-implements: source-pane#1.5
// clear-implements: source-pane#1.6
// clear-implements: source-pane#1.7
// clear-implements: source-pane#1.8
// clear-implements: source-pane#2.1
// clear-implements: source-pane#2.2
// clear-implements: source-pane#2.3
// clear-implements: source-pane#3.3
// clear-implements: source-pane#3.4
// clear-implements: source-pane#3.5
// clear-implements: source-pane#3.6
// clear-implements: source-pane#3.7
// clear-implements: syntax-colouring#2.1
// clear-implements: syntax-colouring#2.2
// clear-implements: syntax-colouring#3.1
// clear-implements: syntax-colouring#3.2
// clear-implements: syntax-colouring#3.3
// clear-implements: syntax-colouring#3.4
// clear-implements: syntax-colouring#3.5
// clear-implements: syntax-colouring#3.6
// clear-implements: syntax-colouring#3.7
import AppKit
import FindReplaceContract
import JSONFoldingContract
import LinkedScrollingContract
import SourcePaneContract
import SyntaxColouringContract

/// Plain-text source editor backed by `NSTextView` (TextKit 1): the Markdown or HTML pane, or the only pane for
/// other text files. It applies changes from elsewhere as minimal replacements, colours the text, folds JSON,
/// searches, and reports its scroll position as a source line.
///
/// The conformance's main-actor isolation is written out, not inferred: Xcode 26's compiler can reject an inferred
/// one for a protocol that refines others, as `SourceEditorControlling` refines `FindEngine` and `LineScrollable`.
final class SourceEditor: NSObject, @MainActor SourceEditorControlling, NSTextViewDelegate {
    let scrollView: NSScrollView
    private let sourceTextView: SourceTextView
    var textView: NSTextView { sourceTextView }

    /// Receives the whole text after each change made in the pane.
    var onTextChange: @MainActor (String) -> Void

    private var settings: SourcePaneSettings
    private let textMatcher: any TextMatching
    private let tokenizer: any SyntaxTokenizing
    private let clock: any Clock<Duration>
    private weak var findCoordinator: (any FindCoordinating)?
    private weak var scrollCoordinator: (any ScrollCoordinating)?
    /// The window's folding, attached only while the text is JSON.
    private weak var availableFolding: (any JSONFoldingControlling)?
    private weak var folding: (any JSONFoldingControlling)?

    private var isApplyingExternalChange = false
    private var isScrollingProgrammatically = false
    private var scrollObserver: NSObjectProtocol?
    private var cachedLineStarts: [Int]?

    private var colouringTask: Task<Void, Never>?
    /// Counts changes to the text and its language, so tokens for an older text are never applied.
    private var colouringGeneration = 0

    // Find state
    private var activeSearch: FindSearch?
    private var searchError: String?
    private var matches: [NSRange] = []
    private var currentMatch = -1

    init(text: String, settings: SourcePaneSettings, dependencies: SourcePaneDependencies,
         onTextChange: @escaping @MainActor (String) -> Void) {
        let scrollView = SourceTextView.scrollableTextView()
        let textView = scrollView.documentView as! SourceTextView
        scrollView.contentView = SourceClipView()
        scrollView.documentView = textView
        self.scrollView = scrollView
        sourceTextView = textView
        self.onTextChange = onTextChange
        self.settings = settings
        textMatcher = dependencies.textMatcher
        tokenizer = dependencies.tokenizer
        clock = dependencies.clock
        findCoordinator = dependencies.findCoordinator
        scrollCoordinator = dependencies.scrollCoordinator
        availableFolding = dependencies.folding
        super.init()

        // TextKit 1 gives straightforward access to line geometry (scroll alignment) and temporary
        // attributes (colours, find highlighting). Asking for the layout manager switches the view over.
        _ = textView.layoutManager
        textView.delegate = self
        textView.isRichText = false
        textView.importsGraphics = false
        textView.allowsUndo = true
        textView.isAutomaticQuoteSubstitutionEnabled = false
        textView.isAutomaticDashSubstitutionEnabled = false
        textView.isAutomaticTextReplacementEnabled = false
        textView.isAutomaticSpellingCorrectionEnabled = false
        textView.font = Self.font(zoom: settings.zoom)
        textView.textContainerInset = NSSize(width: SourcePaneLayout.horizontalInset, height: SourcePaneLayout.verticalInset)
        // The inset plus the line padding is the space between the pane's edges and the text (17 pt, as in 1.7).
        textView.textContainer?.lineFragmentPadding = SourcePaneLayout.linePadding
        textView.backgroundColor = Self.color(for: settings.background)
        textView.string = text
        scrollView.contentView.postsBoundsChangedNotifications = true

        findCoordinator?.register(self, for: .source)
        scrollCoordinator?.register(self, as: .source)
        textView.onBecomeFirstResponder = { [weak self] in
            self?.findCoordinator?.paneDidBecomeActive(.source)
        }
        observeScrolling()
        colour(after: nil)
        updateFolding()
    }

    // MARK: Updates

    func update(text: String, settings newSettings: SourcePaneSettings) {
        let oldSettings = settings
        settings = newSettings
        updateFolding()
        if newSettings.zoom != oldSettings.zoom {
            let font = Self.font(zoom: newSettings.zoom)
            textView.font = font
            textView.typingAttributes[.font] = font
        }
        if newSettings.background != oldSettings.background {
            textView.backgroundColor = Self.color(for: newSettings.background)
        }
        isApplyingExternalChange = true
        applyDifference(text, keepingSelectionBefore: true)
        isApplyingExternalChange = false
        if newSettings.syntaxLanguage != oldSettings.syntaxLanguage {
            colouringGeneration += 1
            colour(after: nil)
        }
    }

    private static func font(zoom: Double) -> NSFont {
        .monospacedSystemFont(ofSize: CGFloat(SourcePaneLayout.baseFontSize * zoom), weight: .regular)
    }

    private static func color(for background: SourcePaneBackground) -> NSColor {
        background == .paper ? SourceTextView.paneBackground : .textBackgroundColor
    }

    private func updateFolding() {
        guard let availableFolding else { return }
        let foldsCode = settings.syntaxLanguage == JSONFoldingLanguage.name
        if foldsCode, !availableFolding.isAttached {
            availableFolding.attach(to: textView, in: scrollView)
        } else if !foldsCode, availableFolding.isAttached {
            availableFolding.detach()
        }
        folding = foldsCode ? availableFolding : nil
        sourceTextView.folding = folding
    }

    // MARK: Editing

    var text: String { textView.string }

    func textView(_ textView: NSTextView, shouldChangeTextIn range: NSRange, replacementString: String?) -> Bool {
        followRenderedPaneIfEditedElsewhere()
        folding?.textWillChange(in: range, replacementLength: (replacementString as NSString?)?.length ?? 0)
        // Typing a character over the same character changes nothing, so there's nothing to report.
        if let replacementString, let storage = textView.textStorage, NSMaxRange(range) <= storage.length {
            editChangesNothing = (storage.mutableString.substring(with: range) as NSString).isEqual(to: replacementString)
        } else {
            editChangesNothing = false
        }
        return true
    }

    private var editChangesNothing = false

    func textDidChange(_ notification: Notification) {
        textContentDidChange()
        let changedNothing = editChangesNothing
        editChangesNothing = false
        guard !isApplyingExternalChange, !changedNothing else { return }
        onTextChange(textView.string)
    }

    /// Replaces only the range where the pane's text and `newText` differ, so the selection, scroll position
    /// and undo stack stay intact.
    private func applyDifference(_ newText: String, keepingSelectionBefore keepsSelection: Bool = false) {
        let updated = newText as NSString
        guard let difference = SourcePaneUnit.minimalReplacement(from: textView.string as NSString, to: updated)
        else { return }
        let replacement: NSAttributedString
        if Self.splitsSurrogatePair(difference.replacementRange, in: updated) {
            // A Swift string can't hold half a surrogate pair, so take the characters from an attributed string.
            replacement = NSAttributedString(string: newText, attributes: textView.typingAttributes)
                .attributedSubstring(from: difference.replacementRange)
        } else {
            replacement = NSAttributedString(string: updated.substring(with: difference.replacementRange),
                                             attributes: textView.typingAttributes)
        }
        let selection = textView.selectedRange()
        replace(difference.range, with: replacement)
        // A selection that ends where the change begins isn't touched by it, so it stays where it was.
        if keepsSelection, NSMaxRange(selection) <= difference.range.location, textView.selectedRange() != selection {
            textView.setSelectedRange(selection)
        }
    }

    private static func splitsSurrogatePair(_ range: NSRange, in string: NSString) -> Bool {
        guard range.length > 0 else { return false }
        return UTF16.isTrailSurrogate(string.character(at: range.location))
            || UTF16.isLeadSurrogate(string.character(at: NSMaxRange(range) - 1))
    }

    /// An undoable edit that notifies the delegate (and so updates the document) as usual.
    private func replace(_ range: NSRange, with replacement: NSAttributedString) {
        guard textView.shouldChangeText(in: range, replacementString: replacement.string) else { return }
        textView.textStorage?.replaceCharacters(in: range, with: replacement)
        textView.didChangeText()
    }

    private func replace(_ range: NSRange, with replacement: String) {
        replace(range, with: NSAttributedString(string: replacement, attributes: textView.typingAttributes))
    }

    /// Edits that arrive while the user works in the rendered pane (typing, Undo) can shift this pane's
    /// scroll position, for example near the end of the document. Those shifts mustn't scroll the
    /// rendered pane, so it leads for a moment.
    private func followRenderedPaneIfEditedElsewhere() {
        guard textView.window?.firstResponder !== textView else { return }
        scrollCoordinator?.hold(leader: .rendered, for: SourcePaneLayout.renderedLeadAfterOutsideEdit)
    }

    private func textContentDidChange() {
        cachedLineStarts = nil
        colouringGeneration += 1
        folding?.textDidChange()
        scheduleColouring()
        guard activeSearch != nil else { return }
        runSearch(keepingIndex: currentMatch)
        findCoordinator?.engine(self, didUpdate: result())
    }

    // MARK: Syntax colouring

    /// The colour of each token kind, adapting to light and dark mode as it's drawn.
    private static let colours: [SyntaxTokenKind: NSColor] = SyntaxColourTable.colours.mapValues { colour in
        func make(_ hex: UInt32) -> NSColor {
            NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
        }
        let (lightColor, darkColor) = (make(colour.light), make(colour.dark))
        return NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? darkColor : lightColor
        }
    }

    /// Recolours the whole text, after `pause` when given. Without a language the colours are removed.
    private func colour(after pause: Duration?) {
        colouringTask?.cancel()
        guard let language = settings.syntaxLanguage else {
            colouringTask = nil
            applyTokens([])
            return
        }
        // The pause is measured from now, not from when the task starts.
        var sleep: (@Sendable () async throws -> Void)?
        if let pause { sleep = clock.sourcePaneSleep(for: pause) }
        colouringTask = Task { [weak self] in
            if let sleep {
                do { try await sleep() } catch { return }
            }
            await self?.colourText(language: language)
        }
    }

    /// Recolours shortly after typing pauses, rather than on every keystroke (longer for large files).
    private func scheduleColouring() {
        guard settings.syntaxLanguage != nil else { return }
        let isLarge = (textView.textStorage?.length ?? 0) > SyntaxColouringLimits.backgroundTokenizingLength
        colour(after: isLarge ? SourcePaneLayout.largeTextColouringPause : SourcePaneLayout.colouringPause)
    }

    /// Large texts are tokenized in the background (by the tokenizer); the colours are applied only if the
    /// text and language haven't changed meanwhile.
    private func colourText(language: String) async {
        guard !Task.isCancelled else { return }
        let string = textView.string
        let length = (string as NSString).length
        guard length > 0, length <= SyntaxColouringLimits.maximumColouredLength else {
            applyTokens([])
            return
        }
        let generation = colouringGeneration
        let tokens = length > SyntaxColouringLimits.backgroundTokenizingLength
            ? await Self.tokenizeInBackground(tokenizer, string, language)
            : await tokenizer.tokens(in: string, language: language)
        guard !Task.isCancelled, generation == colouringGeneration, settings.syntaxLanguage == language else { return }
        applyTokens(tokens)
    }

    @concurrent
    private nonisolated static func tokenizeInBackground(_ tokenizer: any SyntaxTokenizing, _ code: String,
                                                         _ language: String) async -> [SyntaxToken] {
        await tokenizer.tokens(in: code, language: language)
    }

    /// Replaces the text's colours with `tokens`. Only the layout manager's temporary attributes change, so the
    /// text is untouched.
    private func applyTokens(_ tokens: [SyntaxToken]) {
        guard let layoutManager = textView.layoutManager else { return }
        let length = textView.textStorage?.length ?? 0
        layoutManager.removeTemporaryAttribute(.foregroundColor, forCharacterRange: NSRange(location: 0, length: length))
        for token in tokens where NSMaxRange(token.range) <= length {
            guard let color = Self.colours[token.kind] else { continue }
            layoutManager.addTemporaryAttribute(.foregroundColor, value: color, forCharacterRange: token.range)
        }
    }

    func syntaxColour(atCharacter index: Int) -> SyntaxColour? {
        guard let layoutManager = textView.layoutManager, index >= 0, index < textView.textStorage?.length ?? 0,
              let color = layoutManager.temporaryAttribute(.foregroundColor, atCharacterIndex: index,
                                                           effectiveRange: nil) as? NSColor,
              let kind = Self.colours.first(where: { $0.value === color })?.key else { return nil }
        return SyntaxColourTable.colours[kind]
    }

    func colouringSettled() async {
        await colouringTask?.value
    }

    // MARK: Scrolling

    private func observeScrolling() {
        // No queue: the block runs synchronously as the clip view scrolls (always on the main
        // thread), so programmatic scrolls can be told apart from the user's.
        let clipView = scrollView.contentView
        scrollObserver = NotificationCenter.default.addObserver(
            forName: NSView.boundsDidChangeNotification, object: clipView, queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.didScroll() }
        }
    }

    func tearDown() {
        if let scrollObserver { NotificationCenter.default.removeObserver(scrollObserver) }
        scrollObserver = nil
        findCoordinator = nil
        scrollCoordinator = nil
    }

    /// The clip view's last scroll position, so resizes (which also change its bounds) aren't taken for scrolling.
    private var lastScrollY: CGFloat = 0

    private func didScroll() {
        let y = scrollView.contentView.bounds.origin.y
        guard y != lastScrollY else { return }
        lastScrollY = y
        // Resizing moves the clip view too (as the text is laid out again), but that isn't the user scrolling.
        let isResizing = (scrollView.contentView as? SourceClipView)?.isResizing ?? false
        guard !isScrollingProgrammatically, !isResizing, let scrollCoordinator, scrollCoordinator.isLinked else { return }
        scrollCoordinator.pane(.source, didScrollTo: topLine)
    }

    /// Character offsets at which each source line starts.
    private var lineStarts: [Int] {
        if let cachedLineStarts { return cachedLineStarts }
        let starts = SourcePaneUnit.lineStarts(in: textView.string)
        cachedLineStarts = starts
        return starts
    }

    /// The rect of a whole source line (all of its wrapped fragments), in text container coordinates.
    private func rectForLine(_ line: Int) -> NSRect? {
        guard let layoutManager = textView.layoutManager, let container = textView.textContainer else { return nil }
        let string = textView.string as NSString
        let starts = lineStarts
        guard line < starts.count else { return nil }
        if starts[line] >= string.length {
            return layoutManager.extraLineFragmentRect.isEmpty ? nil : layoutManager.extraLineFragmentRect
        }
        let lineRange = string.lineRange(for: NSRange(location: starts[line], length: 0))
        let glyphs = layoutManager.glyphRange(forCharacterRange: lineRange, actualCharacterRange: nil)
        return layoutManager.boundingRect(forGlyphRange: glyphs, in: container)
    }

    /// The source line (with fraction) at the top of the visible area.
    private var topLine: Double {
        guard let layoutManager = textView.layoutManager, let container = textView.textContainer,
              !textView.string.isEmpty else { return 0 }
        // Work in the text view's own coordinates, independent of where its frame sits in the clip view.
        let y = textView.visibleRect.minY - textView.textContainerOrigin.y
        guard y > 0 else { return 0 }
        let length = (textView.string as NSString).length
        let glyph = layoutManager.glyphIndex(for: NSPoint(x: 0, y: y), in: container)
        let character = min(layoutManager.characterIndexForGlyph(at: glyph), length - 1)
        let line = SourcePaneUnit.line(atCharacter: character, lineStarts: lineStarts)
        guard let rect = rectForLine(line), rect.height > 0 else { return Double(line) }
        return Double(line) + min(max((y - rect.minY) / rect.height, 0), 1)
    }

    func currentLine() async -> Double {
        topLine
    }

    func scroll(toLine line: Double) {
        guard line.isFinite else { return }
        let index = max(Int(line.rounded(.down)), 0)
        let y: CGFloat
        if line <= 0 {
            y = 0 // line 0 is the very top, with the top inset showing (source-pane#3.4)
        } else if let rect = rectForLine(index) {
            y = rect.minY + CGFloat(line - Double(index)) * rect.height + textView.textContainerOrigin.y
        } else {
            y = textView.bounds.height
        }
        let maxY = max(textView.bounds.height - textView.visibleRect.height, 0)
        isScrollingProgrammatically = true
        textView.scroll(NSPoint(x: textView.visibleRect.minX, y: min(max(y, 0), maxY)))
        isScrollingProgrammatically = false
    }

    // MARK: Find

    private func result(replaced: Int? = nil) -> FindResult {
        FindResult(count: matches.count, current: currentMatch, error: searchError, replaced: replaced)
    }

    private func runSearch(keepingIndex preferred: Int? = nil) {
        guard let activeSearch else {
            matches = []
            currentMatch = -1
            searchError = nil
            highlightMatches() // clears the highlights when the search ends
            return
        }
        do {
            matches = try textMatcher.matches(of: activeSearch, in: textView.string).filter { $0.length > 0 }
            searchError = nil
        } catch {
            matches = []
            searchError = Self.errorMessage(for: error)
        }
        if matches.isEmpty {
            currentMatch = -1
        } else if let preferred, preferred >= 0 {
            currentMatch = min(preferred, matches.count - 1)
        } else {
            let caret = textView.selectedRange().location
            currentMatch = matches.firstIndex { $0.location >= caret } ?? 0
        }
        highlightMatches()
    }

    private func highlightMatches() {
        guard let layoutManager = textView.layoutManager else { return }
        let fullRange = NSRange(location: 0, length: textView.textStorage?.length ?? 0)
        layoutManager.removeTemporaryAttribute(.backgroundColor, forCharacterRange: fullRange)
        let color = NSColor.systemYellow.withAlphaComponent(0.35)
        for range in matches {
            layoutManager.addTemporaryAttribute(.backgroundColor, value: color, forCharacterRange: range)
        }
        if matches.indices.contains(currentMatch) {
            layoutManager.addTemporaryAttribute(.backgroundColor, value: NSColor.systemYellow, forCharacterRange: matches[currentMatch])
        }
    }

    private func revealCurrentMatch() {
        guard matches.indices.contains(currentMatch) else { return }
        let range = matches[currentMatch]
        folding?.reveal(range)
        textView.setSelectedRange(range)
        textView.scrollRangeToVisible(range)
        textView.showFindIndicator(for: range)
    }

    func find(_ search: FindSearch?) async -> FindResult {
        activeSearch = search?.query.isEmpty == false ? search : nil
        runSearch()
        revealCurrentMatch()
        return result()
    }

    func selectMatch(at index: Int) async {
        guard matches.indices.contains(index) else { return }
        currentMatch = index
        highlightMatches()
        revealCurrentMatch()
    }

    func replaceMatch(at index: Int, with replacement: String) async -> FindResult {
        guard let activeSearch, matches.indices.contains(index) else { return result() }
        let range = matches[index]
        let text: String
        do {
            text = try textMatcher.replacementText(forMatchAt: range, in: textView.string, search: activeSearch,
                                                   replacement: replacement)
        } catch FindError.tooSlow {
            stopSearch() // the text stays as it was (find-replace#6.7)
            return result()
        } catch {
            return result()
        }
        replace(range, with: text)
        runSearch(keepingIndex: index)
        revealCurrentMatch()
        return result()
    }

    func replaceAll(with replacement: String) async -> FindResult {
        guard let activeSearch, !matches.isEmpty else { return result(replaced: 0) }
        let replaced: (text: String, count: Int)
        do {
            replaced = try textMatcher.replacingAll(of: activeSearch, in: textView.string, with: replacement)
        } catch FindError.tooSlow {
            stopSearch() // the text stays as it was, and no "Replaced N matches" (find-replace#6.7)
            return result()
        } catch {
            return result(replaced: 0)
        }
        // One undoable change covering just the edited span keeps the scroll position.
        applyDifference(replaced.text)
        runSearch()
        return result(replaced: replaced.count)
    }

    /// A Replace or Replace All the matcher stopped for running too long: no matches, no highlights, and the
    /// error (find-replace#4.7, 6.7).
    private func stopSearch() {
        matches = []
        currentMatch = -1
        searchError = Self.errorMessage(for: FindError.tooSlow)
        highlightMatches()
    }

    /// The find bar's message for a search the matcher couldn't run (find-replace#4.6) or stopped (4.7).
    private static func errorMessage(for error: any Error) -> String {
        error as? FindError == .tooSlow ? "Search took too long" : "Invalid regular expression"
    }

    func selectedText() async -> String {
        (textView.string as NSString).substring(with: textView.selectedRange())
    }

    func focusPane() {
        textView.window?.makeFirstResponder(textView)
    }
}

extension Clock where Duration == Swift.Duration {
    /// Sleeping until `pause` after now (not after the sleep starts).
    nonisolated func sourcePaneSleep(for pause: Duration) -> @Sendable () async throws -> Void {
        let deadline = now.advanced(by: pause)
        return { try await self.sleep(until: deadline, tolerance: nil) }
    }
}
