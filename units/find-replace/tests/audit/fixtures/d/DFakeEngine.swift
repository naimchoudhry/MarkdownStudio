// A fake pane for the find controller: a text with an insertion point, searched with the oracle's rules.
import Foundation
import FindReplace
import FindReplaceContract

final class DFakeEngine: FindEngine {
    var text: String
    /// The start of the pane's selection (4.4).
    var insertion = 0
    var selectedValue = ""
    private(set) var search: FindSearch?
    private(set) var matches: [NSRange] = []
    private(set) var current = -1
    /// When set, `find` reports this instead of computing (count, current, error).
    var scripted: FindResult?
    var replaceResult: FindResult?
    var replaceAllResult: FindResult?
    var suspendFinds = false
    private var suspended: [CheckedContinuation<Void, Never>] = []

    private(set) var findCalls: [FindSearch?] = []
    private(set) var selectCalls: [Int] = []
    private(set) var replaceCalls: [(index: Int, replacement: String)] = []
    private(set) var replaceAllCalls: [String] = []
    private(set) var focusCalls = 0
    private(set) var textEdits = 0

    init(text: String = "") { self.text = text }

    /// What the pane would draw: every match while a search is active.
    var highlightedCount: Int {
        guard let s = search, !s.query.isEmpty else { return 0 }
        return scripted?.count ?? matches.count
    }

    private func recompute(keeping index: Int?, atInsertion: Bool) -> FindResult {
        guard let s = search, !s.query.isEmpty else {
            search = nil; matches = []; current = -1
            return FindResult()
        }
        if let scripted { return scripted }
        if s.isRegex {
            guard let m = DMatchOracle.regex(s, in: text) else {
                matches = []; current = -1
                return FindResult(count: 0, current: -1, error: "Invalid regular expression")
            }
            matches = m
        } else {
            matches = DMatchOracle.literal(s, in: text)
        }
        if matches.isEmpty { current = -1 }
        else if let index { current = min(index, matches.count - 1) }
        else if atInsertion { current = matches.firstIndex { $0.location >= insertion } ?? 0 }
        else { current = 0 }
        return FindResult(count: matches.count, current: current)
    }

    func find(_ search: FindSearch?) async -> FindResult {
        findCalls.append(search)
        self.search = search
        let result = recompute(keeping: nil, atInsertion: true)
        if suspendFinds {
            await withCheckedContinuation { suspended.append($0) }
        }
        return result
    }

    func selectMatch(at index: Int) async {
        selectCalls.append(index)
        guard index >= 0, index < matches.count else { return }
        current = index
        insertion = matches[index].location
    }

    func replaceMatch(at index: Int, with replacement: String) async -> FindResult {
        replaceCalls.append((index, replacement))
        if let replaceResult { return replaceResult }
        guard index >= 0, index < matches.count else { return FindResult(count: matches.count, current: current) }
        text = DMatchOracle.apply([(matches[index], replacement)], to: text)
        textEdits += 1
        let result = recompute(keeping: index, atInsertion: false)
        if current >= 0 { insertion = matches[current].location }
        return result
    }

    func replaceAll(with replacement: String) async -> FindResult {
        replaceAllCalls.append(replacement)
        if let replaceAllResult { return replaceAllResult }
        let n = matches.count
        text = DMatchOracle.apply(matches.map { ($0, replacement) }, to: text)
        if n > 0 { textEdits += 1 }
        var result = recompute(keeping: nil, atInsertion: true)
        result.replaced = n
        return result
    }

    func selectedText() async -> String { selectedValue }

    func focusPane() { focusCalls += 1 }

    // MARK: Test control of suspended searches

    var suspendedCount: Int { suspended.count }

    /// Lets the `index`-th suspended `find` return.
    func release(at index: Int) {
        guard index < suspended.count else { return }
        suspended.remove(at: index).resume()
    }

    func releaseAll(reversed: Bool = false) {
        let all = suspended
        suspended = []
        for c in (reversed ? all.reversed() : all) { c.resume() }
    }
}

final class DBeeps {
    var count = 0
}

/// One window's find controller with a source and a rendered fake pane registered.
final class DFindRig {
    let controller: any FindControlling
    let source: DFakeEngine
    let rendered: DFakeEngine
    let beeps = DBeeps()

    init(sourceText: String = "cat dog cat dog cat", renderedText: String = "") {
        source = DFakeEngine(text: sourceText)
        rendered = DFakeEngine(text: renderedText)
        let beeps = self.beeps
        controller = FindReplaceUnit.makeFindController(beep: { beeps.count += 1 })
        controller.register(source, for: .source)
        controller.register(rendered, for: .rendered)
    }

    /// Shows the bar and searches `query` in the source pane.
    func search(_ query: String, replace: Bool = false) async {
        controller.show(replace: replace)
        controller.query = query
        await controller.settle()
    }
}

/// Polls `condition` until it holds or `timeout` passes.
func dWait(timeout: Duration = .seconds(2), _ condition: () -> Bool) async -> Bool {
    let end = ContinuousClock.now + timeout
    while !condition() {
        if ContinuousClock.now > end { return false }
        try? await Task.sleep(for: .milliseconds(5))
    }
    return true
}
