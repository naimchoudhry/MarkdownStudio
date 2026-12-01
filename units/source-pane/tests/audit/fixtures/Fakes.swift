import AppKit
import Foundation
import FindReplaceContract
import JSONFoldingContract
import LinkedScrollingContract
import SyntaxColouringContract

// MARK: - Find bar

final class FakeFindCoordinator: FindCoordinating {
    struct Registration { weak var engine: FindEngine?; let pane: FindTarget }
    var registrations: [Registration] = []
    var activePanes: [FindTarget] = []
    var updates: [FindResult] = []

    func engine(_ engine: FindEngine, didUpdate result: FindResult) { updates.append(result) }
    func paneDidBecomeActive(_ pane: FindTarget) { activePanes.append(pane) }
    func register(_ engine: FindEngine, for pane: FindTarget) { registrations.append(Registration(engine: engine, pane: pane)) }
}

// MARK: - Linked scrolling

final class FakeScrollCoordinator: ScrollCoordinating {
    struct Registration { weak var pane: LineScrollable?; let role: ScrollPane }
    var isLinked = false
    var registrations: [Registration] = []
    var scrolls: [(pane: ScrollPane, line: Double)] = []
    var holds: [(pane: ScrollPane, duration: Duration)] = []
    var reloads = 0

    func register(_ pane: LineScrollable, as role: ScrollPane) { registrations.append(Registration(pane: pane, role: role)) }
    func pane(_ pane: ScrollPane, didScrollTo line: Double) { scrolls.append((pane, line)) }
    func hold(leader pane: ScrollPane, for duration: Duration) { holds.append((pane, duration)) }
    func renderedPaneDidReload() { reloads += 1 }
}

// MARK: - Text matching: plain substring search, enough to drive the pane's find engine

nonisolated struct FakeMatcher: TextMatching {
    func matches(of search: FindSearch, in text: String) throws(FindError) -> [NSRange] {
        if search.isRegex { throw .invalidPattern }
        if search.query.isEmpty { return [] }
        let ns = text as NSString
        var result: [NSRange] = []
        var from = 0
        while from <= ns.length {
            let r = ns.range(of: search.query, options: search.matchCase ? [] : .caseInsensitive,
                             range: NSRange(location: from, length: ns.length - from))
            if r.location == NSNotFound { break }
            result.append(r)
            from = r.location + max(r.length, 1)
        }
        return result
    }
    func replacementText(forMatchAt range: NSRange, in text: String, search: FindSearch,
                         replacement: String) throws(FindError) -> String { replacement }
    func replacingAll(of search: FindSearch, in text: String, with replacement: String) throws(FindError) -> (text: String, count: Int) {
        let ms = try matches(of: search, in: text)
        var ns = text as NSString
        for r in ms.reversed() { ns = ns.replacingCharacters(in: r, with: replacement) as NSString }
        return (ns as String, ms.count)
    }
}

// MARK: - Tokenizer

/// A tokenizer the test steers: it records each call, can say whether it ran on the main thread, and can hold one
/// call until the test lets it go.
nonisolated final class FakeTokenizer: SyntaxTokenizing, @unchecked Sendable {
    struct Call: Sendable { let code: String; let language: String; let onMainThread: Bool }

    private let lock = NSLock()
    private var recorded: [Call] = []
    private var holdNext = false
    private var waiters: [CheckedContinuation<Void, Never>] = []
    private var handlers: [String: @Sendable (String) -> [SyntaxToken]] = [:]
    private var fallback: @Sendable (String) -> [SyntaxToken]

    init(fallback: @escaping @Sendable (String) -> [SyntaxToken] = FakeTokenizer.keywords(["let", "func"])) {
        self.fallback = fallback
    }

    /// Tokens for every occurrence of each word, as keywords.
    static func keywords(_ words: [String], kind: SyntaxTokenKind = .keyword) -> @Sendable (String) -> [SyntaxToken] {
        return { code in
            let ns = code as NSString
            var tokens: [SyntaxToken] = []
            for w in words {
                var from = 0
                while from < ns.length {
                    let r = ns.range(of: w, range: NSRange(location: from, length: ns.length - from))
                    if r.location == NSNotFound { break }
                    tokens.append(SyntaxToken(range: r, kind: kind))
                    from = r.location + r.length
                }
            }
            return tokens.sorted { $0.range.location < $1.range.location }
        }
    }

    func setHandler(for language: String, _ handler: @escaping @Sendable (String) -> [SyntaxToken]) {
        lock.withLock { handlers[language.lowercased()] = handler }
    }
    var calls: [Call] { lock.withLock { recorded } }
    var waitingCount: Int { lock.withLock { waiters.count } }
    /// The next call waits in `tokens(in:language:)` until `release()`.
    func holdNextCall() { lock.withLock { holdNext = true } }
    func release() {
        let w = lock.withLock { () -> [CheckedContinuation<Void, Never>] in let w = waiters; waiters = []; return w }
        for c in w { c.resume() }
    }

    func tokens(in code: String, language: String) async -> [SyntaxToken] {
        let (handler, hold) = lock.withLock { () -> (@Sendable (String) -> [SyntaxToken], Bool) in
            recorded.append(Call(code: code, language: language, onMainThread: Thread.isMainThread))
            let h = holdNext
            holdNext = false
            return (handlers[language.lowercased()] ?? fallback, h)
        }
        let result = handler(code)
        if hold {
            await withCheckedContinuation { (c: CheckedContinuation<Void, Never>) in lock.withLock { waiters.append(c) } }
        }
        return result
    }
}

// MARK: - JSON folding (records what the pane tells it)

final class FakeFolding: JSONFoldingControlling {
    var isAttached = false
    var attachments: [(textView: NSTextView, scrollView: NSScrollView)] = []
    var detachCount = 0
    var foldAllCount = 0
    var unfoldAllCount = 0
    var revealed: [NSRange] = []
    var willChange: [(range: NSRange, replacementLength: Int)] = []
    var didChangeCount = 0
    var clickResult = false
    var clicks: [Int] = []

    func attach(to textView: NSTextView, in scrollView: NSScrollView) {
        isAttached = true
        attachments.append((textView, scrollView))
    }
    func detach() { isAttached = false; detachCount += 1 }
    func foldAll() { foldAllCount += 1 }
    func unfoldAll() { unfoldAllCount += 1 }
    func reveal(_ range: NSRange) { revealed.append(range) }
    func textWillChange(in range: NSRange, replacementLength: Int) { willChange.append((range, replacementLength)) }
    func textDidChange() { didChangeCount += 1 }
    func handleClick(atCharacter characterIndex: Int) -> Bool { clicks.append(characterIndex); return clickResult }
}

// MARK: - Waiting

/// Polls until `condition` holds or `timeout` passes. Returns whether it held.
@discardableResult
func waitUntil(timeout: Duration = .seconds(3), _ condition: () -> Bool) async -> Bool {
    let end = ContinuousClock.now.advanced(by: timeout)
    while !condition() {
        if ContinuousClock.now > end { return false }
        try? await Task.sleep(for: .milliseconds(2))
    }
    return true
}

/// Gives pending main-actor work and short real-time timers a moment to run, before asserting that nothing happened.
func letThingsHappen() async {
    for _ in 0..<10 { await Task.yield() }
    try? await Task.sleep(for: .milliseconds(40))
}
