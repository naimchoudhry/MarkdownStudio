import Foundation

// Slow, obviously correct references written from the clauses alone.

nonisolated enum B1Oracle {
    /// Escapes `&`, `<` and `>` as markdown-conversion#3.3 says.
    static func escapeCode(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;")
            .replacingOccurrences(of: "<", with: "&lt;")
            .replacingOccurrences(of: ">", with: "&gt;")
    }

    /// CRLF and lone CR as LF (markdown-conversion#1.2).
    static func normalizeLineEndings(_ text: String) -> String {
        text.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
    }

    /// The length of the longest run of `character` in `text`.
    static func longestRun(of character: Character, in text: String) -> Int {
        var best = 0, current = 0
        for c in text {
            if c == character { current += 1; best = max(best, current) } else { current = 0 }
        }
        return best
    }

    /// The fence markdown-conversion#11.6 writes: one longer than the longest run of three or more backticks, at
    /// least three.
    static func fence(for code: String) -> String {
        let run = longestRun(of: "`", in: code)
        return String(repeating: "`", count: run >= 3 ? run + 1 : 3)
    }
}
