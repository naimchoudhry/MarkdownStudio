// clear-implements: find-replace#9.1, find-replace#9.2, find-replace#9.3, find-replace#9.4, find-replace#9.5, find-replace#9.6, find-replace#9.7, find-replace#9.8, find-replace#9.10, find-replace#9.11, find-replace#9.12
import Foundation
import FindReplaceContract

extension FindSearch {
    /// The search as an ICU regular expression: the query (escaped unless it's a regular expression), wrapped in
    /// word-boundary lookarounds for the mode. Letters and numbers of any script and `_` count as word characters.
    nonisolated func regularExpression() throws(FindError) -> NSRegularExpression {
        var pattern = isRegex ? query : NSRegularExpression.escapedPattern(for: query)
        let word = #"[\p{L}\p{N}_]"#
        if mode == .startsWith || mode == .wholeWord { pattern = "(?<!\(word))(?:\(pattern))" }
        if mode == .endsWith || mode == .wholeWord { pattern = "(?:\(pattern))(?!\(word))" }
        do {
            return try NSRegularExpression(pattern: pattern, options: matchCase ? [] : [.caseInsensitive])
        } catch {
            throw .invalidPattern
        }
    }

    /// The replacement template for `NSRegularExpression`: literal text, or `$1`-style references (with
    /// JavaScript's `$&` accepted as an alias for `$0`, unless its `$` is escaped by a backslash).
    nonisolated func replacementTemplate(for replacement: String) -> String {
        guard isRegex else { return NSRegularExpression.escapedTemplate(for: replacement) }
        let characters = Array(replacement)
        var template = ""
        var index = 0
        while index < characters.count {
            let character = characters[index]
            if character == "\\" {
                // Copied with the character it escapes, which then can't start a reference.
                template += String(characters[index..<min(index + 2, characters.count)])
                index += 2
            } else if character == "$", index + 1 < characters.count, characters[index + 1] == "&" {
                template += "$0"
                index += 2
            } else {
                template.append(character)
                index += 1
            }
        }
        return template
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
        else { return replacement }
        return regex.replacementString(for: match, in: text, offset: 0, template: search.replacementTemplate(for: replacement))
    }

    func replacingAll(of search: FindSearch, in text: String,
                      with replacement: String) throws(FindError) -> (text: String, count: Int) {
        let regex = try search.regularExpression()
        let template = search.replacementTemplate(for: replacement)
        let found = Self.matches(of: regex, in: text)
        let mutable = NSMutableString(string: text)
        for match in found.reversed() {
            let replacement = regex.replacementString(for: match, in: text, offset: 0, template: template)
            mutable.replaceCharacters(in: match.range, with: replacement)
        }
        return (mutable as String, found.count)
    }

    /// Non-empty matches, without overlap, from the start of the text.
    private static func matches(of regex: NSRegularExpression, in text: String) -> [NSTextCheckingResult] {
        regex.matches(in: text, range: NSRange(location: 0, length: (text as NSString).length))
            .filter { $0.range.length > 0 }
    }
}
