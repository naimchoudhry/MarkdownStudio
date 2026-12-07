import Foundation

/// Generates Markdown documents written in the converter's own style (markdown-conversion#13.1): every form the
/// clause lists. Output is plain text; `topLevelLines` gives the 0-based line each top-level block starts on.
nonisolated struct B1DocGenerator {
    var rng: B1SplitMix64

    struct Document {
        var text: String
        var topLevelLines: [Int]
    }

    static let words = ["alpha", "beta", "gamma", "delta", "2", "42", "é", "ünïcode", "😀", "naïve", "x", "日本", "résumé", "7up", "Zoë", "a1"]
    static let urls = ["docs/page.md", "http://e.com/path", "https://e.com/a/b", "img.png", "u"]
    static let rawBlocks = [
        "<div>\nhi\n</div>",
        "<div class=\"a\">text</div>",
        "<div onclick=\"x()\">hi<script>bad()</script></div>",
        "<!-- note -->",
        "<details>\n<summary>Sum</summary>\nbody\n</details>",
        "<p>para &amp; <b>bold</b></p>",
        "<div data-x=\"a&quot;b\">q</div>",
    ]
    static let codeLines = ["let a = 1", "  indented", "    four", "func f() { return 1 }", "<b>&amp;</b>", "# not heading", "- not list",
                            "> not quote", "a\tb", "```", "x", ""]

    init(seed: UInt64) { rng = B1SplitMix64(seed: seed) }

    mutating func word() -> String { rng.b1Pick(Self.words) }

    mutating func words(_ count: ClosedRange<Int>) -> String {
        (0..<rng.b1Int(count)).map { _ in word() }.joined(separator: " ")
    }

    /// One inline piece. `bareURLAllowed` is false at the end of a line that a hard break follows.
    mutating func piece(bareURLAllowed: Bool = true, allowLinks: Bool = true) -> String {
        switch rng.b1Int(0...(allowLinks ? 13 : 8)) {
        case 0, 1, 2, 3: return word()
        case 4: return "**\(words(1...3))**"
        case 5: return "*\(words(1...3))*"
        case 6: return "***\(words(1...2))***"
        case 7: return "~~\(words(1...3))~~"
        case 8: return rng.b1Chance(25) ? "``a`b``" : "`\(words(1...2))`"
        case 9: return "[\(words(1...3))](\(rng.b1Pick(Self.urls))\(rng.b1Chance(30) ? " \"T\(word())\"" : ""))"
        case 10: return "[\(word()) **\(word())**](\(rng.b1Pick(Self.urls)))"
        case 11: return "![\(words(1...2))](img.png\(rng.b1Chance(30) ? " \"t\"" : ""))"
        case 12:
            guard bareURLAllowed else { return word() }
            return rng.b1Pick(["https://e.com", "http://e.com/path", "https://e.com/a?b=1"]) + (rng.b1Chance(30) ? "." : "")
        default:
            return rng.b1Chance(50) ? "**\(word()) *\(word())* \(word())**" : "*\(word()) **\(word())** \(word())*"
        }
    }

    mutating func inline(count: ClosedRange<Int> = 1...5, bareURLAllowed: Bool = true, allowLinks: Bool = true) -> String {
        let n = rng.b1Int(count)
        return (0..<n).map { i in piece(bareURLAllowed: bareURLAllowed || i < n - 1, allowLinks: allowLinks) }.joined(separator: " ")
    }

    /// Paragraph lines: inline text joined by backslash hard breaks.
    mutating func paragraphLines(maxLines: Int = 3) -> [String] {
        let n = rng.b1Int(1...maxLines)
        var lines: [String] = []
        for i in 0..<n {
            let last = i == n - 1
            lines.append(inline(bareURLAllowed: last) + (last ? "" : "\\"))
        }
        return lines
    }

    mutating func heading() -> [String] {
        ["\(String(repeating: "#", count: rng.b1Int(1...6))) \(inline(count: 1...3))"]
    }

    mutating func codeBlock() -> [String] {
        var lines: [String] = []
        let n = rng.b1Int(1...4)
        for i in 0..<n {
            var line = rng.b1Pick(Self.codeLines)
            if (i == 0 || i == n - 1) && line.isEmpty { line = "x" }
            lines.append(line)
        }
        let language = rng.b1Chance(60) ? rng.b1Pick(["swift", "js", "python", "c"]) : ""
        let fence: String = {
            var run = 0, best = 0
            for c in lines.joined(separator: "\n") { if c == "`" { run += 1; best = max(best, run) } else { run = 0 } }
            return String(repeating: "`", count: best >= 3 ? best + 1 : 3)
        }()
        return [fence + language] + lines + [fence]
    }

    mutating func table() -> [String] {
        let columns = rng.b1Int(1...4)
        let alignments = (0..<columns).map { _ in rng.b1Pick(["---", ":---", ":---:", "---:"]) }
        func row() -> String {
            "| " + (0..<columns).map { _ in inline(count: 1...2, bareURLAllowed: true, allowLinks: true) }.joined(separator: " | ") + " |"
        }
        var lines = [row(), "| " + alignments.joined(separator: " | ") + " |"]
        for _ in 0..<rng.b1Int(0...3) { lines.append(row()) }
        return lines
    }

    /// A list's lines. A nested list is never loose inside a tight one (13.1).
    mutating func list(depth: Int, parentLoose: Bool = true, nestedOrderedStart1: Bool = false) -> [String] {
        let ordered = rng.b1Chance(45)
        let bullet = rng.b1Pick(["-", "*", "+"])
        let delimiter = rng.b1Pick([".", ")"])
        var number = nestedOrderedStart1 ? 1 : rng.b1Pick([1, 1, 1, 2, 3, 7, 9, 10, 99])
        let loose = parentLoose && rng.b1Chance(40)
        var lines: [String] = []
        let items = rng.b1Int(1...3)
        for index in 0..<items {
            let marker = ordered ? "\(number)\(delimiter)" : bullet
            number += 1
            let indent = String(repeating: " ", count: marker.count + 1)
            var item: [String] = []
            var textLines = paragraphLines(maxLines: 2)
            if rng.b1Chance(20) { textLines[0] = (rng.b1Chance(50) ? "[ ] " : "[x] ") + textLines[0] }
            item += textLines
            if loose && rng.b1Chance(30) { item += ["", inline(count: 1...2)] }
            if depth < 2 && rng.b1Chance(35) {
                let nested = list(depth: depth + 1, parentLoose: loose, nestedOrderedStart1: true)
                if loose { item.append("") }
                item += nested
            }
            for (i, line) in item.enumerated() {
                if i == 0 { lines.append(marker + " " + line) } else { lines.append(line.isEmpty ? "" : indent + line) }
            }
            if loose && index < items - 1 { lines.append("") }
        }
        return lines
    }

    mutating func quote(depth: Int) -> [String] {
        var children: [[String]] = []
        for _ in 0..<rng.b1Int(1...2) {
            switch rng.b1Int(0...(depth < 1 ? 5 : 4)) {
            case 0, 1: children.append(paragraphLines())
            case 2: children.append(heading())
            case 3: children.append(list(depth: 1))
            case 4: children.append(codeBlock())
            default: children.append(quote(depth: depth + 1))
            }
            // adjacent lists would merge, so never put two together
            if children.count == 2, children[0].first.map(Self.isListLine) == true, children[1].first.map(Self.isListLine) == true {
                children.removeLast()
            }
        }
        var lines: [String] = []
        for (i, child) in children.enumerated() {
            if i > 0 { lines.append(">") }
            lines += child.map { $0.isEmpty ? ">" : "> " + $0 }
        }
        return lines
    }

    static func isListLine(_ line: String) -> Bool {
        let first = line.first
        if first == "-" || first == "*" || first == "+" { return line.dropFirst().first == " " }
        let digits = line.prefix { $0.isNumber }
        return !digits.isEmpty && (line.dropFirst(digits.count).first == "." || line.dropFirst(digits.count).first == ")")
    }

    mutating func block(allowTable: Bool = true) -> (kind: String, lines: [String]) {
        switch rng.b1Int(0...(allowTable ? 8 : 7)) {
        case 0, 1, 2: return ("p", paragraphLines())
        case 3: return ("h", heading())
        case 4: return ("code", codeBlock())
        case 5: return ("list", list(depth: 0))
        case 6: return rng.b1Chance(50) ? ("quote", quote(depth: 0)) : ("rule", ["---"])
        case 7: return ("raw", Self.rawBlocks[rng.b1Int(0...(Self.rawBlocks.count - 1))].components(separatedBy: "\n"))
        default: return ("table", table())
        }
    }

    mutating func document() -> Document {
        var lines: [String] = []
        var starts: [Int] = []
        var previous = ""
        for _ in 0..<rng.b1Int(1...6) {
            var next = block()
            if (previous == "list" && next.kind == "list") || (previous == "quote" && next.kind == "quote") {
                next = ("p", paragraphLines())
            }
            if !lines.isEmpty { lines.append("") }
            starts.append(lines.count)
            lines += next.lines
            previous = next.kind
        }
        // markdown-conversion#15.1: a first line `---` with a later `---` or `...` line starts front matter, not a rule.
        // A document may start with a rule only when no later line is `---` or `...`; otherwise the rule becomes a word.
        if lines.first == "---", lines.dropFirst().contains(where: { $0 == "---" || $0 == "..." }) { lines[0] = word() }
        return Document(text: lines.joined(separator: "\n") + "\n", topLevelLines: starts)
    }
}
