import Foundation

// Slow, obviously correct references for markdown-conversion Requirement 15, written from the clause text alone.

nonisolated enum B1FrontMatterOracle {
    struct Field: Equatable {
        var name: String
        var value: String
    }

    /// Spaces and tabs.
    private static func isBlankCharacter(_ c: Character) -> Bool { c == " " || c == "\t" }

    private static func trimmed(_ text: String) -> String {
        var scalars = Substring(text)
        while let first = scalars.first, isBlankCharacter(first) { scalars = scalars.dropFirst() }
        while let last = scalars.last, isBlankCharacter(last) { scalars = scalars.dropLast() }
        return String(scalars)
    }

    /// The line without its trailing spaces and tabs.
    private static func withoutTrailingBlanks(_ line: String) -> String {
        var s = Substring(line)
        while let last = s.last, isBlankCharacter(last) { s = s.dropLast() }
        return String(s)
    }

    /// The lines of the front matter (opening and closing line included) at the start of `markdown`, or nil: markdown-conversion#15.1.
    /// A first line `---`, then the first later line that is `---` or `...`, each with nothing after it but spaces or tabs.
    static func frontMatterLines(of markdown: String) -> [String]? {
        let lines = markdown.components(separatedBy: "\n")
        guard let first = lines.first, withoutTrailingBlanks(first) == "---" else { return nil }
        for index in lines.indices.dropFirst() {
            let line = withoutTrailingBlanks(lines[index])
            if line == "---" || line == "..." { return Array(lines[0...index]) }
        }
        return nil
    }

    /// The front matter's source: its lines joined by "\n".
    static func source(of markdown: String) -> String? {
        frontMatterLines(of: markdown).map { $0.joined(separator: "\n") }
    }

    /// The fields markdown-conversion#15.2 lists for the front matter's lines (opening and closing line included).
    /// A blank line is one that is empty or holds only spaces and tabs (the spec's introduction).
    static func fields(ofFrontMatterLines all: [String]) -> [Field] {
        let body = Array(all.dropFirst().dropLast())
        // an entry: its name, the first value line, and the lines added under it
        struct Entry { var name: String; var first: String; var added: [String] }
        var entries: [Entry] = []
        for line in body where !line.allSatisfy(isBlankCharacter) {
            let first = line.first!
            let startsIndented = first == " " || first == "\t" || first == "-"
            if startsIndented, !entries.isEmpty {
                entries[entries.count - 1].added.append(line)
            } else if !(startsIndented || first == "#"), let colon = fieldColon(in: line) {
                let name = String(line[line.startIndex..<colon])
                let value = trimmed(String(line[line.index(after: colon)...]))
                entries.append(Entry(name: name, first: value, added: []))
            } else {
                entries.append(Entry(name: "", first: trimmed(line), added: []))
            }
        }
        return entries.map { entry in
            let common = commonIndentation(entry.added)
            let added = entry.added.map { String($0.dropFirst(common)) }
            let lines = (entry.first.isEmpty ? [] : [entry.first]) + added
            return Field(name: entry.name, value: lines.joined(separator: "\n"))
        }
    }

    /// The index of the first `:` followed by a space, a tab or the line's end.
    private static func fieldColon(in line: String) -> String.Index? {
        var index = line.startIndex
        while index < line.endIndex {
            if line[index] == ":" {
                let next = line.index(after: index)
                if next == line.endIndex || isBlankCharacter(line[next]) { return index }
            }
            index = line.index(after: index)
        }
        return nil
    }

    /// The number of leading spaces and tabs all the lines share (the clause's "indentation they all have in common").
    private static func commonIndentation(_ lines: [String]) -> Int {
        guard var common = lines.first.map({ $0.prefix { isBlankCharacter($0) } }) else { return 0 }
        for line in lines.dropFirst() {
            let indent = line.prefix { isBlankCharacter($0) }
            var shared = common.startIndex
            var other = indent.startIndex
            while shared < common.endIndex, other < indent.endIndex, common[shared] == indent[other] {
                shared = common.index(after: shared)
                other = indent.index(after: other)
            }
            common = common[common.startIndex..<shared]
        }
        return common.count
    }

    /// Text escaped as the clause says: "&", "<" and ">" only.
    static func escape(_ text: String) -> String {
        text.replacingOccurrences(of: "&", with: "&amp;").replacingOccurrences(of: "<", with: "&lt;").replacingOccurrences(of: ">", with: "&gt;")
    }

    /// The `<dl>` markdown-conversion#15.2 writes for the fields.
    static func listHTML(_ fields: [Field]) -> String {
        "<dl>" + fields.map { "<dt>\(escape($0.name))</dt><dd>\(escape($0.value))</dd>" }.joined() + "</dl>"
    }
}
