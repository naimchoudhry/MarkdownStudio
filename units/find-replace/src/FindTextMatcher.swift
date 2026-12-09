// clear-implements: find-replace#9.1
// clear-implements: find-replace#9.2
// clear-implements: find-replace#9.3
// clear-implements: find-replace#9.4
// clear-implements: find-replace#9.6
// clear-implements: find-replace#9.7
// clear-implements: find-replace#9.8
// clear-implements: find-replace#9.10
// clear-implements: find-replace#9.11
// clear-implements: find-replace#9.12
// clear-implements: find-replace#9.13
// clear-implements: find-replace#9.14
import Foundation
import FindReplaceContract

extension FindSearch {
    /// The search as an ICU regular expression: the query (escaped unless it's a regular expression), wrapped in
    /// word-boundary lookarounds for the mode. Letters and numbers of any script and `_` count as word characters;
    /// `^` and `$` are line anchors.
    nonisolated func regularExpression() throws(FindError) -> NSRegularExpression {
        var pattern = isRegex ? query : NSRegularExpression.escapedPattern(for: query)
        // ICU rejects an empty pattern; an empty group matches only empty ranges, which are never reported.
        if pattern.isEmpty { pattern = "(?:)" }
        let word = #"[\p{L}\p{N}_]"#
        if mode == .startsWith || mode == .wholeWord { pattern = "(?<!\(word))(?:\(pattern))" }
        if mode == .endsWith || mode == .wholeWord { pattern = "(?:\(pattern))(?!\(word))" }
        do {
            return try NSRegularExpression(pattern: pattern, options: matchCase ? [.anchorsMatchLines] : [.anchorsMatchLines, .caseInsensitive])
        } catch {
            throw .invalidPattern
        }
    }

    /// The text replacing `match`: the replacement as typed for a literal search; for a regular expression, with
    /// `$n` (as many digits as the group count has), `$&` and backslash escapes expanded.
    nonisolated func expandedReplacement(_ replacement: String, for match: NSTextCheckingResult, in text: String) -> String {
        guard isRegex else { return replacement }
        let string = text as NSString
        func group(_ number: Int) -> String {
            guard number < match.numberOfRanges else { return "" }
            let range = match.range(at: number)
            return range.location == NSNotFound ? "" : string.substring(with: range)
        }
        let maxDigits = String(match.numberOfRanges - 1).count
        let digits: ClosedRange<Unicode.Scalar> = "0"..."9"
        let scalars = Array(replacement.unicodeScalars)
        var expanded = String.UnicodeScalarView()
        var index = 0
        while index < scalars.count {
            let scalar = scalars[index]
            let next = index + 1 < scalars.count ? scalars[index + 1] : nil
            if scalar == "\\" {
                // The next character is literal; a backslash at the end is dropped.
                if let next { expanded.append(next) }
                index += 2
            } else if scalar == "$", next == "&" {
                expanded.append(contentsOf: group(0).unicodeScalars)
                index += 2
            } else if scalar == "$", let next, digits.contains(next) {
                var number = 0
                var end = index + 1
                while end < scalars.count, end - index - 1 < maxDigits, digits.contains(scalars[end]) {
                    number = number * 10 + Int(scalars[end].value - 0x30)
                    end += 1
                }
                expanded.append(contentsOf: group(number).unicodeScalars)
                index = end
            } else {
                expanded.append(scalar)
                index += 1
            }
        }
        return String(expanded)
    }
}

/// The source pane's matching rules, over plain text with UTF-16 ranges.
nonisolated struct FindTextMatcher: TextMatching {
    func matches(of search: FindSearch, in text: String) throws(FindError) -> [NSRange] {
        let regex = try search.regularExpression()
        return Self.matches(of: regex, in: text).map(\.range)
    }

    func replacementText(forMatchAt range: NSRange, in text: String, search: FindSearch,
                         replacement: String) throws(FindError) -> String {
        let regex = try search.regularExpression()
        guard search.isRegex else { return replacement }
        // Transparent bounds, so lookarounds and anchors see the text around the match as they did when it was found.
        guard let match = regex.firstMatch(in: text, options: [.withTransparentBounds, .withoutAnchoringBounds], range: range)
        // No match inside the range: the replacement as typed, unexpanded (find-replace#9.14).
        else { return replacement }
        return search.expandedReplacement(replacement, for: match, in: text)
    }

    func replacingAll(of search: FindSearch, in text: String,
                      with replacement: String) throws(FindError) -> (text: String, count: Int) {
        let regex = try search.regularExpression()
        let found = Self.matches(of: regex, in: text)
        let mutable = NSMutableString(string: text)
        for match in found.reversed() {
            mutable.replaceCharacters(in: match.range, with: search.expandedReplacement(replacement, for: match, in: text))
        }
        return (mutable as String, found.count)
    }

    /// Non-empty matches, without overlap, from the start of the text.
    private static func matches(of regex: NSRegularExpression, in text: String) -> [NSTextCheckingResult] {
        regex.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
            .filter { $0.range.length > 0 }
    }
}
