// clear-implements: find-replace#1.1
// clear-implements: find-replace#1.2
// clear-implements: find-replace#1.3
// clear-implements: find-replace#1.4
// clear-implements: find-replace#1.5
// clear-implements: find-replace#1.8
// clear-implements: find-replace#2.3
// clear-implements: find-replace#3.3
// clear-implements: find-replace#4.1
// clear-implements: find-replace#4.2
// clear-implements: find-replace#4.3
// clear-implements: find-replace#4.5
// clear-implements: find-replace#5.1
// clear-implements: find-replace#5.2
// clear-implements: find-replace#5.3
// clear-implements: find-replace#5.4
// clear-implements: find-replace#5.5
// clear-implements: find-replace#6.1
// clear-implements: find-replace#6.2
// clear-implements: find-replace#6.3
// clear-implements: find-replace#6.4
// clear-implements: find-replace#6.6
// clear-implements: find-replace#6.7
// clear-implements: find-replace#7.1
// clear-implements: find-replace#7.2
// clear-implements: find-replace#7.3
// clear-implements: find-replace#8.1
// clear-implements: find-replace#8.2
// clear-implements: find-replace#8.4
// clear-implements: find-replace#8.5
import Foundation
import Observation
import FindReplaceContract

/// Drives the find bar for one document window.
///
/// The conformance's main-actor isolation is written out, not inferred: Xcode 26's compiler can reject an inferred
/// one for a protocol that refines another, as `FindControlling` refines `FindCoordinating`.
@Observable
final class FindController: @MainActor FindControlling {
    private(set) var isVisible = false
    var showsReplace = false
    var query = "" { didSet { if query != oldValue { search() } } }
    var replacement = ""
    var matchCase = false { didSet { if matchCase != oldValue { search() } } }
    var usesRegularExpression = false { didSet { if usesRegularExpression != oldValue { search() } } }
    var mode = FindMode.contains { didSet { if mode != oldValue { search() } } }
    var wrapsAround = true
    var target = FindTarget.source {
        didSet {
            guard target != oldValue else { return }
            let oldEngine = engine(for: oldValue)
            enqueue { _ = await oldEngine?.find(nil) }
            search()
        }
    }

    private(set) var matchCount = 0
    private(set) var currentIndex: Int?
    private(set) var errorMessage: String?
    private(set) var statusMessage: String?
    /// Incremented to ask the find bar to focus its search field.
    private(set) var focusRequest = 0

    @ObservationIgnored private weak var sourceEngine: FindEngine?
    @ObservationIgnored private weak var renderedEngine: FindEngine?
    @ObservationIgnored private var searchTask: Task<Void, Never>?
    /// The last search, selection or replacement started. Each one waits for the one before, so results arrive
    /// in the order they were asked for.
    @ObservationIgnored private var lastOperation: Task<Void, Never>?
    @ObservationIgnored private let beep: () -> Void

    init(beep: @escaping () -> Void) {
        self.beep = beep
    }

    var matchDescription: String {
        if let errorMessage { return errorMessage }
        guard !query.isEmpty else { return "" }
        switch (matchCount, currentIndex) {
        case (0, _): return "No matches"
        case (let count, let index?): return "\(index + 1) of \(count)"
        case (1, nil): return "1 match"
        case (let count, nil): return "\(count) matches"
        }
    }

    private var currentSearch: FindSearch? {
        guard isVisible, !query.isEmpty else { return nil }
        return FindSearch(query: query, isRegex: usesRegularExpression, matchCase: matchCase, mode: mode)
    }

    private func engine(for target: FindTarget) -> FindEngine? {
        target == .source ? sourceEngine : renderedEngine
    }

    private var activeEngine: FindEngine? { engine(for: target) }

    @discardableResult
    private func enqueue(_ operation: @escaping @MainActor () async -> Void) -> Task<Void, Never> {
        let previous = lastOperation
        let task = Task {
            await previous?.value
            await operation()
        }
        lastOperation = task
        return task
    }

    func settle() async {
        // Operations can start others (Use Selection for Find sets the query), so wait until none is left.
        while let task = lastOperation {
            await task.value
            if lastOperation == task { return }
        }
    }

    // MARK: Showing and hiding

    func show(replace: Bool) {
        if replace { showsReplace = true }
        let wasVisible = isVisible
        isVisible = true
        focusRequest += 1
        if !wasVisible { search() }
    }

    /// ⌘F: shows the find bar, or hides it if it's already showing.
    func toggle() {
        if isVisible { close() } else { show(replace: false) }
    }

    /// ⌥⌘F: shows find and replace, or hides the bar if the replace field is already showing.
    func toggleReplace() {
        if isVisible && showsReplace { close() } else { show(replace: true) }
    }

    func close() {
        if isVisible { activeEngine?.focusPane() }
        isVisible = false
        searchTask?.cancel()
        statusMessage = nil
        // No search runs while the bar is hidden.
        apply(FindResult())
        enqueue { [weak self] in
            _ = await self?.sourceEngine?.find(nil)
            _ = await self?.renderedEngine?.find(nil)
        }
    }

    // MARK: Panes

    func register(_ engine: FindEngine, for pane: FindTarget) {
        switch pane {
        case .source: sourceEngine = engine
        case .rendered: renderedEngine = engine
        }
    }

    /// Called when a pane gains focus, so searches apply to the pane being edited.
    func paneDidBecomeActive(_ pane: FindTarget) {
        target = pane
    }

    func sourcePaneDidHide() {
        // Searches can only run in the pane that's still showing.
        target = .rendered
        renderedEngine?.focusPane()
    }

    // MARK: Searching

    private func search() {
        searchTask?.cancel()
        statusMessage = nil
        let search = currentSearch
        let engine = activeEngine
        searchTask = enqueue { [weak self] in
            // A newer search replaces this one before it runs.
            guard !Task.isCancelled, let engine else { return }
            let result = await engine.find(search)
            guard !Task.isCancelled else { return }
            self?.apply(result)
        }
    }

    /// Called by an engine when its content changed and it re-ran the active search.
    func engine(_ engine: FindEngine, didUpdate result: FindResult) {
        guard isVisible, engine === activeEngine else { return }
        apply(result)
    }

    private func apply(_ result: FindResult) {
        matchCount = result.count
        currentIndex = result.current >= 0 ? result.current : nil
        errorMessage = result.error
    }

    func findNext() {
        move(by: 1)
    }

    func findPrevious() {
        move(by: -1)
    }

    private func move(by step: Int) {
        if !isVisible { show(replace: false); return }
        guard matchCount > 0, let engine = activeEngine else { beep(); return }
        var index = (currentIndex ?? (step > 0 ? -1 : matchCount)) + step
        if index < 0 || index >= matchCount {
            guard wrapsAround else { beep(); return }
            index = (index + matchCount) % matchCount
        }
        currentIndex = index
        statusMessage = nil
        enqueue { await engine.selectMatch(at: index) }
    }

    func replaceCurrent() {
        guard let index = currentIndex, currentSearch != nil, let engine = activeEngine else { beep(); return }
        // The engine expands `$1`-style references itself for a regular expression.
        let replacement = replacement
        enqueue { [weak self] in
            let result = await engine.replaceMatch(at: index, with: replacement)
            self?.apply(result)
            self?.statusMessage = nil
        }
    }

    func replaceAll() {
        guard matchCount > 0, currentSearch != nil, let engine = activeEngine else { beep(); return }
        let replacement = replacement
        enqueue { [weak self] in
            let result = await engine.replaceAll(with: replacement)
            self?.apply(result)
            // A pane that stopped before replacing says why, with no count, and gets no status (find-replace#6.7).
            guard result.replaced != nil || result.error == nil else { self?.statusMessage = nil; return }
            let replaced = result.replaced ?? 0
            self?.statusMessage = replaced == 1 ? "Replaced 1 match" : "Replaced \(replaced) matches"
        }
    }

    func useSelectionForFind() {
        guard let engine = activeEngine else { return }
        enqueue { [weak self] in
            let text = await engine.selectedText()
            guard let self else { return }
            guard !text.isEmpty else { beep(); return }
            if !isVisible {
                isVisible = true
                focusRequest += 1
            }
            // Searches only if the text differs from the query already there.
            query = text
        }
    }

    // MARK: Menu

    func perform(_ command: FindCommand) {
        switch command {
        case .find: toggle()
        case .findAndReplace: toggleReplace()
        case .findNext: findNext()
        case .findPrevious: findPrevious()
        case .useSelectionForFind: useSelectionForFind()
        case .replace: replaceCurrent()
        case .replaceAll: replaceAll()
        case .hideFindBar: close()
        }
    }
}
