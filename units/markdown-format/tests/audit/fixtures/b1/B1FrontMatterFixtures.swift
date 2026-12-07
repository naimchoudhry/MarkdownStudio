import Foundation
import Testing
import MarkdownFormatContract
import MarkdownFormat

/// Random YAML front matter for markdown-conversion Requirement 15.
nonisolated struct B1FrontMatterGenerator {
    var rng: B1SplitMix64

    /// `plain`: indentation is spaces and a name is followed by `:` (the forms 15.2's oracle reads
    /// exactly). Otherwise tabs, trailing spaces, white-space-only lines, and odd characters are mixed in as well (15.4).
    var plain: Bool

    init(seed: UInt64, plain: Bool) {
        rng = B1SplitMix64(seed: seed)
        self.plain = plain
    }

    static let names = ["clear", "spec", "tier", "owners", "units", "kind", "ticket", "approved_by", "run", "title", "tags", "date", "layout", "ünï", "x-1", "A.b"]
    static let values = ["0.3", "markdown-conversion", "true  # docs", "[x, y]", "\"@a\"", "'single'", "cd u && swift test", "<b>*x*</b> &amp; y", "http://e.com/x",
                         "MS-1", ">", "|", "2026-12-07", "naïve 😀", "a\\b", "{a: 1, b: [2]}", "key:value", "# not a comment", "`code` [l](u) **b**", "~", "- dash"]
    static let comments = ["# note", "# who signs", "#no space", "# a: b", "#"]

    /// White space other than spaces and tabs, at the ends of a value (markdown-conversion#15.2: trimming removes spaces and tabs only).
    static let otherWhiteSpace = ["\u{A0}nb\u{A0}", "\u{2003}em", "ideo\u{3000}", "\u{0B}vt", "ff\u{0C}", "\u{FEFF}bom", "\u{A0}", " \u{A0} x \u{A0} "]

    mutating func word() -> String {
        if !plain && rng.b1Chance(12) { return rng.b1Pick(Self.otherWhiteSpace) }
        return rng.b1Pick(Self.values)
    }

    /// One or more lines.
    mutating func entry() -> [String] {
        var lines: [String] = []
        switch rng.b1Int(0...9) {
        case 0, 1, 2, 3:
            lines.append("\(rng.b1Pick(Self.names)): \(word())")
        case 4:
            lines.append("\(rng.b1Pick(Self.names)):")
        case 5:
            lines.append(rng.b1Pick(Self.comments))
        case 6:
            lines.append(word())                      // text only (it may hold a colon with no space after it)
        case 7:
            lines.append(rng.b1Pick(["", " ", "\t", "  \t "]))
        case 8:
            lines.append("\(rng.b1Pick(Self.names)):\(plain ? "" : "\t")\(plain ? "" : word())")
        default:
            lines.append("\(rng.b1Pick(Self.names)): \(word())")
        }
        // lines added under the entry
        if rng.b1Chance(45) {
            let indent = String(repeating: " ", count: rng.b1Int(1...4))
            for _ in 0..<rng.b1Int(1...3) {
                switch rng.b1Int(0...4) {
                case 0: lines.append("- \(word())")
                case 1: lines.append("-   \(word())")
                case 2: lines.append(indent + rng.b1Pick(Self.comments))
                case 3 where !plain: lines.append("\t\(rng.b1Pick(Self.names)):  \(word()) ")
                case 4: lines.append(rng.b1Pick(["  \t ", " ", "\t\t"]))
                default: lines.append(indent + "\(rng.b1Pick(Self.names)): \(word())")
                }
                if rng.b1Chance(15) { lines.append("") }
            }
        }
        if !plain, rng.b1Chance(20), let last = lines.last, !last.isEmpty { lines[lines.count - 1] = last + (rng.b1Chance(50) ? " " : "\t") }
        return lines
    }

    /// The lines of random front matter: the opening line, the body, and the closing line.
    mutating func lines() -> [String] {
        var body: [String] = []
        for _ in 0..<rng.b1Int(0...7) { body += entry() }
        // a body line may never be a closing line
        body = body.map { line in
            let stripped = line.reversed().drop { $0 == " " || $0 == "\t" }.reversed()
            return (String(stripped) == "---" || String(stripped) == "...") ? "x" + line : line
        }
        let trailing = (!plain && rng.b1Chance(30)) ? rng.b1Pick([" ", "\t", "  ", " \t"]) : ""
        let close = rng.b1Chance(70) ? "---" : "..."
        let closeTrailing = (!plain && rng.b1Chance(30)) ? rng.b1Pick([" ", "\t", "  ", " \t"]) : ""
        return ["---" + trailing] + body + [close + closeTrailing]
    }

}

/// What `toHTML` wrote for a document's front matter, read from the DOM.
struct B1FrontMatterBlock: Decodable {
    var source: String
    var inner: String
    var fields: [[String]]        // pairs [dt text, dd text], in order
    var childTags: [String]       // the tags directly inside the block
    var className: String
    var contenteditable: String?
    var dataLine: String?
    var count: Int                // how many div.md-front-matter the page holds
    var isFirstChild: Bool
    var rawSourceHTMLAttributes: [String]
}

extension B1Harness {
    /// The first front matter block of `toHTML(markdown)`, or nil without one.
    func frontMatter(_ markdown: String) async throws -> B1FrontMatterBlock? {
        let json = try await string("""
        const doc = b1Parse(harnessToHTML(m));
        const all = doc.querySelectorAll('div.md-front-matter');
        const fm = all[0];
        if (!fm) return 'null';
        const fields = [];
        const dl = fm.querySelector('dl');
        if (dl) {
          let name = null;
          for (const child of Array.from(dl.children)) {
            if (child.tagName === 'DT') { name = child.textContent; }
            else if (child.tagName === 'DD') { fields.push([name === null ? '' : name, child.textContent]); name = null; }
          }
        }
        return JSON.stringify({
          source: fm.getAttribute('data-raw'), inner: fm.innerHTML, fields: fields,
          childTags: Array.from(fm.children).map(e => e.tagName.toLowerCase()),
          className: fm.getAttribute('class'), contenteditable: fm.getAttribute('contenteditable'), dataLine: fm.getAttribute('data-line'),
          count: all.length, isFirstChild: doc.body.firstElementChild === fm,
          rawSourceHTMLAttributes: Array.from(fm.attributes).map(a => a.name)
        });
        """, ["m": markdown])
        if json == "null" { return nil }
        return try JSONDecoder().decode(B1FrontMatterBlock.self, from: Data(json.utf8))
    }

    /// Batch form of `frontMatter`: one result per input.
    func frontMatters(_ inputs: [String]) async throws -> [B1FrontMatterBlock?] {
        var results: [B1FrontMatterBlock?] = []
        for chunk in stride(from: 0, to: inputs.count, by: 50) {
            let part = inputs[chunk..<min(chunk + 50, inputs.count)]
            let json = try await string("""
            return JSON.stringify(list.map(m => {
              const doc = b1Parse(harnessToHTML(m));
              const all = doc.querySelectorAll('div.md-front-matter');
              const fm = all[0];
              if (!fm) return null;
              const fields = [];
              const dl = fm.querySelector('dl');
              if (dl) {
                let name = null;
                for (const child of Array.from(dl.children)) {
                  if (child.tagName === 'DT') { name = child.textContent; }
                  else if (child.tagName === 'DD') { fields.push([name === null ? '' : name, child.textContent]); name = null; }
                }
              }
              return {
                source: fm.getAttribute('data-raw'), inner: fm.innerHTML, fields: fields,
                childTags: Array.from(fm.children).map(e => e.tagName.toLowerCase()),
                className: fm.getAttribute('class'), contenteditable: fm.getAttribute('contenteditable'), dataLine: fm.getAttribute('data-line'),
                count: all.length, isFirstChild: doc.body.firstElementChild === fm,
                rawSourceHTMLAttributes: Array.from(fm.attributes).map(a => a.name)
              };
            }));
            """, ["list": Array(part)])
            results += try JSONDecoder().decode([B1FrontMatterBlock?].self, from: Data(json.utf8))
        }
        return results
    }
}
