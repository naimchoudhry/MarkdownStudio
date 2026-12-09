// find-replace#9.15, 9.12, 9.11: a regular-expression search that runs too long is stopped (TextMatching).
// Each wait below is a real 5-second limit, so the number of them is kept small (5 in this file, one per test:
// exampleLazyAnchor, exampleBacktracking, replacingAllStops, replacementTextStops and the seed regression).
import Foundation
import Testing
import FindReplace
import FindReplaceContract

/// Runs `body` and returns its outcome with the seconds it took.
func dTimed<T>(_ body: () throws -> T) -> (outcome: Result<T, any Error>, seconds: Double) {
    let start = ContinuousClock.now
    let outcome: Result<T, any Error>
    do { outcome = .success(try body()) } catch { outcome = .failure(error) }
    let d = ContinuousClock.now - start
    return (outcome, Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18)
}

func dFailure<T>(_ outcome: Result<T, any Error>) -> FindError? {
    if case .failure(let e) = outcome { return e as? FindError }
    return nil
}

/// The instrument check: a known 0.2 s wait must read between 0.15 and 1 s, or the timings below mean nothing.
func dTimingInstrumentReads() async -> Bool {
    let start = ContinuousClock.now
    try? await Task.sleep(for: .milliseconds(200))
    let d = ContinuousClock.now - start
    let s = Double(d.components.seconds) + Double(d.components.attoseconds) / 1e18
    return s > 0.15 && s < 1.0
}

@Suite("find-replace TextMatching, running too long")
struct DTextMatchingTooSlowTests {
    let matcher = FindReplaceUnit.makeTextMatcher()

    /// Seconds a stopped search may take: about 5, never under 4, and well before 15.
    private func checkStopped(_ seconds: Double, _ what: String) {
        #expect(seconds >= 4.0 && seconds < 15.0, "clause 9.15: \(what) expected to stop after about 5 s (between 4 and 15), took \(seconds) s")
    }

    // clear-clause: find-replace#9.15
    @Test("find-replace#9.15: `^+?é` over \"x\" throws tooSlow after about 5 seconds")
    func exampleLazyAnchor() async {
        #expect(await dTimingInstrumentReads(), "instrument fault: a 0.2 s sleep did not read as about 0.2 s")
        let search = dSearch("^+?é", regex: true)
        let (outcome, seconds) = dTimed { try matcher.matches(of: search, in: "x") }
        #expect(dFailure(outcome) == .tooSlow, "clause 9.15: matches(of: `^+?é`, in: \"x\") expected to throw .tooSlow, got \(outcome)")
        checkStopped(seconds, "matches(of: `^+?é`, in: \"x\")")
    }

    // clear-clause: find-replace#9.15
    @Test("find-replace#9.15: `(a+)+b` over 40 \"a\"s throws tooSlow")
    func exampleBacktracking() {
        let text = String(repeating: "a", count: 40)
        let (outcome, seconds) = dTimed { try matcher.matches(of: dSearch("(a+)+b", regex: true), in: text) }
        #expect(dFailure(outcome) == .tooSlow, "clause 9.15: `(a+)+b` over 40 \"a\"s expected to throw .tooSlow, got \(outcome)")
        checkStopped(seconds, "matches(of: `(a+)+b`) over 40 \"a\"s")
    }

    // clear-clause: find-replace#9.15
    @Test("find-replace#9.15: `abc` over a text of a million characters returns its matches, well inside the limit")
    func exampleLargeText() {
        let filler = String(repeating: "x", count: 499_997)
        let text = filler + "abc" + filler + "abc"   // 2 x (499_997 + 3) = 1_000_000 characters
        #expect((text as NSString).length == 1_000_000, "test premise: a million characters, got \((text as NSString).length)")
        let (outcome, seconds) = dTimed { try matcher.matches(of: dSearch("abc", regex: true), in: text) }
        guard case .success(let ranges) = outcome else {
            Issue.record("clause 9.15: `abc` over a million characters expected its matches, got \(outcome)")
            return
        }
        #expect(ranges == [NSRange(location: 499_997, length: 3), NSRange(location: 999_997, length: 3)],
                "clause 9.15: expected the two matches {499997, 3} and {999997, 3}, got \(ranges)")
        #expect(seconds < 4.0, "clause 9.15: expected well inside the 5 s limit (under 4 s), took \(seconds) s")
    }

    // clear-clause: find-replace#9.15
    @Test("find-replace#9.15: replacingAll stops too, and returns neither the text nor the count found before it stopped")
    func replacingAllStops() {
        // "ab" matches at once; the 40 "a"s after it never finish.
        let text = "ab " + String(repeating: "a", count: 40)
        let (outcome, seconds) = dTimed { try matcher.replacingAll(of: dSearch("(a+)+b", regex: true), in: text, with: "X") }
        #expect(dFailure(outcome) == .tooSlow, "clause 9.15: replacingAll expected to throw .tooSlow, not a partial result, got \(outcome)")
        checkStopped(seconds, "replacingAll of `(a+)+b`")
    }

    // clear-clause: find-replace#9.15
    @Test("find-replace#9.15: replacementText stops too when its search never finishes")
    func replacementTextStops() {
        let (outcome, seconds) = dTimed {
            try matcher.replacementText(forMatchAt: NSRange(location: 0, length: 1), in: "x", search: dSearch("^+?é", regex: true), replacement: "r")
        }
        #expect(dFailure(outcome) == .tooSlow, "clause 9.15: replacementText expected to throw .tooSlow, not the replacement, got \(outcome)")
        checkStopped(seconds, "replacementText for `^+?é`")
    }

    // clear-clause: find-replace#9.15, find-replace#9.12
    @Test("find-replace#9.12: with Regular Expression off, the same queries never throw and finish at once")
    func literalNeverTooSlow() {
        let start = ContinuousClock.now
        for (query, text) in [("^+?é", "x"), ("(a+)+b", String(repeating: "a", count: 40)), ("^+?é", "x ^+?é y")] {
            let search = dSearch(query)
            do {
                let found = try matcher.matches(of: search, in: text)
                let expected = (text as NSString).range(of: query, options: .caseInsensitive)
                #expect(found == (expected.location == NSNotFound ? [] : [expected]), "clause 9.12: literal \(query.debugDescription) in \(text.debugDescription) expected \(expected), got \(found)")
                _ = try matcher.replacingAll(of: search, in: text, with: "r")
                _ = try matcher.replacementText(forMatchAt: NSRange(location: 0, length: 1), in: text, search: search, replacement: "r")
            } catch {
                Issue.record("clause 9.12/9.15: literal \(query.debugDescription) in \(text.debugDescription) must never throw, threw \(error)")
            }
        }
        let d = ContinuousClock.now - start
        #expect(d < .seconds(2), "clause 9.12: literal searches expected to finish at once, took \(d)")
    }

    // clear-clause: find-replace#9.15, find-replace#9.11
    @Test("find-replace#9.11: an invalid pattern throws invalidPattern at once, not tooSlow")
    func invalidIsNotTooSlow() {
        let (outcome, seconds) = dTimed { try matcher.matches(of: dSearch("(^+?é", regex: true), in: "x") }
        #expect(dFailure(outcome) == .invalidPattern, "clause 9.11: an invalid pattern expected .invalidPattern, got \(outcome)")
        #expect(seconds < 2.0, "clause 9.11: an invalid pattern expected to throw at once, took \(seconds) s")
    }

    // clear-clause: find-replace#9.15, find-replace#9.11
    @Test("find-replace#9.15: regression, seed 10945748754293 of regexFuzz hung: `^+?é` (Match Case off, Contains) over its generated text throws tooSlow")
    func regressionSeed10945748754293() {
        // The fuzz test in DTextMatchingRegexTests generated this pattern and text on that seed, and ICU never returned.
        let text = "1b٣.\n1c(٣(日٣_1$"
        let search = FindSearch(query: "^+?é", isRegex: true, matchCase: false, mode: .contains)
        let (outcome, seconds) = dTimed { try matcher.matches(of: search, in: text) }
        #expect(dFailure(outcome) == .tooSlow, "clause 9.15 (broke 9.11's fuzz test, seed 10945748754293): expected .tooSlow, got \(outcome)")
        checkStopped(seconds, "the seed 10945748754293 search")
        // With Regular Expression off, the same query is only text (9.12).
        let literal = FindSearch(query: "^+?é", isRegex: false, matchCase: false, mode: .contains)
        #expect((try? matcher.matches(of: literal, in: text)) == [], "clause 9.12: the literal query must return no matches, not throw")
    }
}
