// Slow, obviously correct reference for the matching rules of find-replace#9, written from the clauses alone.
import Foundation
import FindReplaceContract

enum DMatchOracle {
    /// 9.3: letters and numbers of any script, and the underscore. Surrogate units (emoji, rare scripts) are not
    /// used by the generators as word characters.
    static func isWord(_ unit: UInt16) -> Bool {
        if unit == 0x5F { return true }
        guard let scalar = UnicodeScalar(unit) else { return false }
        let p = scalar.properties
        switch p.generalCategory {
        case .uppercaseLetter, .lowercaseLetter, .titlecaseLetter, .modifierLetter, .otherLetter,
             .decimalNumber, .letterNumber, .otherNumber:
            return true
        default:
            return false
        }
    }

    static func lower(_ unit: UInt16) -> UInt16 {
        guard let scalar = UnicodeScalar(unit) else { return unit }
        let l = String(scalar).lowercased().utf16
        return l.count == 1 ? l.first! : unit
    }

    /// How a rejected candidate is treated. The clause leaves open whether a candidate rejected by the mode still
    /// consumes its text for the no-overlap rule; both readings are accepted (see the report's open questions).
    enum Reading { case rejectedDoesNotConsume, filterAfterScan }

    /// Literal matching (isRegex false) under `mode` and `matchCase`.
    static func literal(_ search: FindSearch, in text: String, reading: Reading = .rejectedDoesNotConsume) -> [NSRange] {
        let t = Array(text.utf16)
        let q = Array(search.query.utf16)
        let n = q.count
        guard n > 0, t.count >= n else { return [] }
        func same(_ i: Int) -> Bool {
            for k in 0..<n {
                let a = t[i + k], b = q[k]
                if search.matchCase ? (a != b) : (lower(a) != lower(b)) { return false }
            }
            return true
        }
        func modeOK(_ i: Int) -> Bool {
            let before = i > 0 && isWord(t[i - 1])
            let after = i + n < t.count && isWord(t[i + n])
            switch search.mode {
            case .contains: return true
            case .startsWith: return !before
            case .endsWith: return !after
            case .wholeWord: return !before && !after
            }
        }
        var out: [NSRange] = []
        var i = 0
        switch reading {
        case .rejectedDoesNotConsume:
            while i + n <= t.count {
                if same(i) && modeOK(i) { out.append(NSRange(location: i, length: n)); i += n } else { i += 1 }
            }
        case .filterAfterScan:
            while i + n <= t.count {
                if same(i) {
                    if modeOK(i) { out.append(NSRange(location: i, length: n)) }
                    i += n
                } else { i += 1 }
            }
        }
        return out
    }

    /// Regular-expression matching as 9.13 describes it: ICU syntax, line anchors (multi-line option), empty matches dropped.
    /// Used for the cases where the mode is `.contains`, or where a lookaround reading is unambiguous.
    static func regex(_ search: FindSearch, in text: String) -> [NSRange]? {
        var options: NSRegularExpression.Options = [.anchorsMatchLines]
        if !search.matchCase { options.insert(.caseInsensitive) }
        var pattern = search.query
        let word = "[\\p{L}\\p{N}_]"
        switch search.mode {
        case .contains: break
        case .startsWith: pattern = "(?<!\(word))(?:\(pattern))"
        case .endsWith: pattern = "(?:\(pattern))(?!\(word))"
        case .wholeWord: pattern = "(?<!\(word))(?:\(pattern))(?!\(word))"
        }
        guard let re = try? NSRegularExpression(pattern: pattern, options: options) else { return nil }
        let ns = text as NSString
        return re.matches(in: text, range: NSRange(location: 0, length: ns.length)).map(\.range).filter { $0.length > 0 }
    }

    /// Whether `pattern` compiles as an ICU pattern.
    static func isValidICU(_ pattern: String) -> Bool {
        (try? NSRegularExpression(pattern: pattern)) != nil
    }

    /// Text with `ranges` replaced by `replacements`, applied from the end.
    static func apply(_ replacements: [(NSRange, String)], to text: String) -> String {
        let ns = NSMutableString(string: text)
        for (r, s) in replacements.sorted(by: { $0.0.location > $1.0.location }) {
            ns.replaceCharacters(in: r, with: s)
        }
        return ns as String
    }

    /// 9.8: the source pane's expansion of a replacement for one regular-expression match. `groups[0]` is the whole
    /// match; a group that didn't take part is nil.
    static func expandSource(_ replacement: String, groups: [String?]) -> String {
        let r = Array(replacement.unicodeScalars)
        let groupCount = groups.count - 1
        let maxDigits = String(groupCount).count
        var out = String.UnicodeScalarView()
        func isDigit(_ s: UnicodeScalar) -> Bool { s.value >= 0x30 && s.value <= 0x39 }
        var i = 0
        while i < r.count {
            let c = r[i]
            if c == "\\" {
                if i + 1 < r.count { out.append(r[i + 1]); i += 2 } else { i += 1 }
            } else if c == "$" {
                if i + 1 < r.count, r[i + 1] == "&" {
                    out.append(contentsOf: (groups[0] ?? "").unicodeScalars); i += 2
                } else if i + 1 < r.count, isDigit(r[i + 1]) {
                    var j = i + 1
                    var number = 0
                    var read = 0
                    while j < r.count, isDigit(r[j]), read < maxDigits {
                        number = number * 10 + Int(r[j].value - 0x30); j += 1; read += 1
                    }
                    if number < groups.count, let g = groups[number] { out.append(contentsOf: g.unicodeScalars) }
                    i = j
                } else {
                    out.append(c); i += 1
                }
            } else {
                out.append(c); i += 1
            }
        }
        return String(out)
    }

    /// 9.9: the rendered page's expansion.
    static func expandRendered(_ replacement: String, groups: [String?]) -> String {
        let r = Array(replacement.unicodeScalars)
        var out = String.UnicodeScalarView()
        func isDigit(_ s: UnicodeScalar) -> Bool { s.value >= 0x30 && s.value <= 0x39 }
        var i = 0
        while i < r.count {
            let c = r[i]
            if c == "$" {
                if i + 1 < r.count, r[i + 1] == "$" { out.append("$"); i += 2 }
                else if i + 1 < r.count, r[i + 1] == "&" { out.append(contentsOf: (groups[0] ?? "").unicodeScalars); i += 2 }
                else if i + 1 < r.count, isDigit(r[i + 1]) {
                    var j = i + 1
                    var number = 0
                    while j < r.count, isDigit(r[j]) { number = number &* 10 &+ Int(r[j].value - 0x30); j += 1; if number > 100_000 { number = 100_000 } }
                    if number < groups.count, let g = groups[number] { out.append(contentsOf: g.unicodeScalars) }
                    i = j
                } else { out.append(c); i += 1 }
            } else { out.append(c); i += 1 }
        }
        return String(out)
    }

    /// The capture groups of the match at `range` for an ICU pattern (index 0 is the whole match).
    static func groups(of search: FindSearch, at range: NSRange, in text: String) -> [String?]? {
        var options: NSRegularExpression.Options = [.anchorsMatchLines]
        if !search.matchCase { options.insert(.caseInsensitive) }
        guard let re = try? NSRegularExpression(pattern: search.query, options: options) else { return nil }
        let ns = text as NSString
        for m in re.matches(in: text, range: NSRange(location: 0, length: ns.length)) where m.range == range {
            return (0..<m.numberOfRanges).map { k in
                let r = m.range(at: k)
                return r.location == NSNotFound ? nil : ns.substring(with: r)
            }
        }
        return nil
    }

    /// 9.14: the capture groups of the first match found inside `range`, the pattern seeing the text around it
    /// (transparent bounds, anchors not tied to the range), or nil when there is none.
    static func groupsOfFirstMatch(of search: FindSearch, inside range: NSRange, in text: String) -> [String?]? {
        var options: NSRegularExpression.Options = [.anchorsMatchLines]
        if !search.matchCase { options.insert(.caseInsensitive) }
        guard let re = try? NSRegularExpression(pattern: search.query, options: options) else { return nil }
        let ns = text as NSString
        guard let m = re.firstMatch(in: text, options: [.withTransparentBounds, .withoutAnchoringBounds], range: range) else { return nil }
        return (0..<m.numberOfRanges).map { k in
            let r = m.range(at: k)
            return r.location == NSNotFound ? nil : ns.substring(with: r)
        }
    }
}
