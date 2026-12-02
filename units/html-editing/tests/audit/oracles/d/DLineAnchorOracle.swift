// Slow reference for find-replace#9.13: line anchors, `.` that stops at a line break, no empty matches.
// Patterns are sequences of items, so the oracle needs no regular-expression engine.
import Foundation

enum DLineAnchorOracle {
    enum Item: Equatable {
        case lineStart, lineEnd, any, char(Character)

        /// The item as regular-expression source (ICU and JavaScript agree on these).
        var source: String {
            switch self {
            case .lineStart: "^"
            case .lineEnd: "$"
            case .any: "."
            case .char(let c): c == "\n" ? "\\n" : String(c)
            }
        }
    }

    static func pattern(_ items: [Item]) -> String { items.map(\.source).joined() }

    /// The ranges (UTF-16 offsets; the alphabets used are ASCII) of the non-empty, non-overlapping matches of
    /// `items` in `text`, scanning from the start. A line break is "\n" only.
    /// `startMatchesAfterFinalBreak` is false for the Text_Matcher (ICU: the end of a text that ends with a line
    /// break is not the start of another line, 9.13) and may be either for the rendered page.
    static func matches(_ items: [Item], in text: String, startMatchesAfterFinalBreak: Bool = false) -> [NSRange] {
        let t = Array(text)
        var out: [NSRange] = []
        var i = 0
        while i <= t.count {
            if let end = match(items, at: i, in: t, startAfterFinalBreak: startMatchesAfterFinalBreak), end > i {
                out.append(NSRange(location: i, length: end - i)); i = end
            } else { i += 1 }
        }
        return out
    }

    private static func match(_ items: [Item], at start: Int, in t: [Character], startAfterFinalBreak: Bool) -> Int? {
        var i = start
        for item in items {
            switch item {
            case .lineStart:
                let atLineStart = i == 0 || (t[i - 1] == "\n" && (i < t.count || startAfterFinalBreak))
                if !atLineStart { return nil }
            case .lineEnd: if !(i == t.count || t[i] == "\n") { return nil }
            case .any:
                guard i < t.count, t[i] != "\n" else { return nil }
                i += 1
            case .char(let c):
                guard i < t.count, t[i] == c else { return nil }
                i += 1
            }
        }
        return i
    }

    /// A random item list of 1...4 items from anchors, `.`, a, b and (for the source pane) the line feed.
    static func randomItems<G: RandomNumberGenerator>(_ g: inout G, allowNewline: Bool) -> [Item] {
        var pool: [Item] = [.lineStart, .lineEnd, .any, .char("a"), .char("b"), .char("a"), .char("b")]
        if allowNewline { pool.append(.char("\n")) }
        return (0..<Int.random(in: 1...4, using: &g)).map { _ in pool.randomElement(using: &g)! }
    }
}
