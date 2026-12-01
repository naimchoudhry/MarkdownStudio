import Foundation

// A tiny model of an HTML source: it renders itself to a string and remembers the UTF-8 byte range of every
// start tag, content, end tag, text node, comment and script, so the evidence can say exactly which bytes an edit
// may change.

struct B3Attr {
    var name: String
    /// The value as the DOM has it; nil for a bare attribute.
    var decoded: String
    /// The value as written (entities unresolved); nil for a bare attribute.
    var raw: String?
    var quote: Character?
}

final class B3TextNode {
    let raw: String
    let decoded: String
    var range = 0..<0
    /// The element the text sits in (set when rendered).
    weak var parent: B3El?
    init(raw: String) { self.raw = raw; self.decoded = B3Entities.decode(raw) }
    var isBlank: Bool {
        !decoded.unicodeScalars.contains { !CharacterSet.whitespacesAndNewlines.contains($0) && $0 != "\u{a0}" }
    }
}

final class B3Raw {
    enum Kind { case comment, script }
    let kind: Kind
    let raw: String
    var range = 0..<0
    init(_ kind: Kind, _ raw: String) { self.kind = kind; self.raw = raw }
}

final class B3El {
    let name: String
    var attrs: [B3Attr]
    var children: [B3Node]
    let omitEnd: Bool
    let isVoid: Bool
    weak var parent: B3El?
    var start = 0..<0
    var content = 0..<0
    var end = 0..<0
    init(_ name: String, attrs: [B3Attr] = [], children: [B3Node] = [], omitEnd: Bool = false, isVoid: Bool = false) {
        self.name = name; self.attrs = attrs; self.children = children; self.omitEnd = omitEnd; self.isVoid = isVoid
    }
    /// The element's whole source range.
    var whole: Range<Int> { start.lowerBound..<(omitEnd || isVoid ? content.upperBound : end.upperBound) }
}

enum B3Node {
    case text(B3TextNode)
    case raw(B3Raw)
    case el(B3El)
}

enum B3Entities {
    static let table: [(String, String)] = [
        ("&amp;", "&"), ("&lt;", "<"), ("&gt;", ">"), ("&copy;", "©"), ("&nbsp;", "\u{a0}"), ("&quot;", "\""), ("&eacute;", "é"),
    ]
    static func decode(_ raw: String) -> String {
        var out = ""
        var rest = Substring(raw)
        while let first = rest.first {
            if first == "&", let hit = table.first(where: { rest.hasPrefix($0.0) }) {
                out += hit.1
                rest = rest.dropFirst(hit.0.count)
            } else {
                out.append(first)
                rest = rest.dropFirst()
            }
        }
        return out
    }
}

struct B3Source {
    var source = ""
    var isFragment = false
    /// The body's descendants that are elements (not scripts), in document order: `B3elements()` in the page.
    var elements: [B3El] = []
    /// The non-blank text nodes of the body (not in scripts), in document order: `B3textNodes()` in the page.
    var texts: [B3TextNode] = []
    var raws: [B3Raw] = []
    var scripts: [String] { raws.filter { $0.kind == .script }.map(\.raw) }
    /// The byte range of the body's content (the whole source for a fragment).
    var bodyContent = 0..<0
    var hasHTMLTags: Bool { !isFragment }

    func slice(_ range: Range<Int>) -> String { B3Source.slice(source, range) }

    static func slice(_ s: String, _ range: Range<Int>) -> String {
        String(decoding: Array(s.utf8)[range], as: UTF8.self)
    }
    static func slice(_ s: String, from: Int) -> String {
        String(decoding: Array(s.utf8)[from...], as: UTF8.self)
    }
    static func prefix(_ s: String, to: Int) -> String {
        String(decoding: Array(s.utf8)[..<to], as: UTF8.self)
    }
}

/// Renders nodes into a source string while recording ranges.
final class B3Writer {
    var out = ""
    var position = 0
    func put(_ s: String) { out += s; position += s.utf8.count }

    func write(_ node: B3Node, parent: B3El?) {
        switch node {
        case .text(let t):
            t.parent = parent
            let from = position; put(t.raw); t.range = from..<position
        case .raw(let r):
            let from = position; put(r.raw); r.range = from..<position
        case .el(let e):
            e.parent = parent
            let from = position
            put("<" + e.name)
            for a in e.attrs {
                put(" " + a.name)
                if let raw = a.raw {
                    if let q = a.quote { put("=\(q)\(raw)\(q)") } else { put("=" + raw) }
                }
            }
            put(">")
            e.start = from..<position
            let contentStart = position
            if !e.isVoid { for child in e.children { write(child, parent: e) } }
            e.content = contentStart..<position
            if e.omitEnd || e.isVoid {
                e.end = position..<position
            } else {
                let endStart = position
                put("</\(e.name)>")
                e.end = endStart..<position
            }
        }
    }
}

/// Generates sources of the shapes the spec talks about.
struct B3PageGenerator {
    var rng: B3Rng

    private let words = ["alpha", "beta", "gamma", "delta", "x1", "Hello", "world", "note", "item", "Second"]
    private let entityBits = ["&amp;", "&lt;", "&gt;", "&copy;", "&nbsp;", "&eacute;", "é", "&quot;"]
    private let scriptSources = [
        "<script>var x = 1 < 2;</script>",
        "<script src='a.js'></script>",
        "<script type=\"application/ld+json\">{\"a\": \"<b>&amp;\"}</script>",
        "<script>\n  if (a < b && c > d) { document.write('<p>hi</p>'); }\n</script>",
        "<script>var s = \"&copy; <!-- not a comment -->\";</script>",
    ]

    init(rng: B3Rng) { self.rng = rng }

    // MARK: Pieces

    mutating func textRaw(trailingNewline: Bool = false) -> String {
        var parts: [String] = []
        for _ in 0..<rng.int(1...4) {
            var w = rng.pick(words)
            if rng.chance(25) { w += rng.pick(entityBits) }
            parts.append(w)
        }
        var s = parts.joined(separator: rng.chance(10) ? "  " : " ")
        if rng.chance(30) { s = " " + s }
        if rng.chance(20) { s += " " + rng.pick(["more", "end"]) }
        if trailingNewline { s += "\n" }
        return s
    }

    mutating func attrs(allow: [String] = ["class", "id", "title", "data-k", "data-flag"]) -> [B3Attr] {
        var names = allow
        var out: [B3Attr] = []
        for _ in 0..<rng.int(0...2) where !names.isEmpty {
            let name = names.remove(at: rng.int(0...(names.count - 1)))
            if name == "data-flag" { out.append(B3Attr(name: name, decoded: "", raw: nil, quote: nil)); continue }
            let style = rng.int(0...2)
            let value = rng.pick(["x", "main", "a1", "box"])
            switch style {
            case 0: out.append(B3Attr(name: name, decoded: value, raw: value, quote: "'"))
            case 1: out.append(B3Attr(name: name, decoded: value, raw: value, quote: "\""))
            default:
                if rng.chance(50) { out.append(B3Attr(name: name, decoded: value, raw: value, quote: nil)) }
                else { out.append(B3Attr(name: name, decoded: "\(value) & \(value)", raw: "\(value) &amp; \(value)", quote: "'")) }
            }
        }
        return out
    }

    mutating func inline(depth: Int = 0) -> [B3Node] {
        var nodes: [B3Node] = []
        var lastWasText = false
        for _ in 0..<rng.int(1...4) {
            let kind = rng.int(0...9)
            switch kind {
            case 0...4:
                if lastWasText { continue }
                nodes.append(.text(B3TextNode(raw: textRaw())))
                lastWasText = true
            case 5...7:
                let name = rng.pick(depth == 0 ? ["b", "i", "em", "code", "span", "a"] : ["b", "i", "em", "code", "span"])
                var a = attrs()
                if name == "a" { a.insert(B3Attr(name: "href", decoded: "https://example.com", raw: "https://example.com", quote: rng.pick(["'", "\""])), at: 0) }
                let inner: [B3Node] = depth == 0 && rng.chance(25) ? inline(depth: 1) : [.text(B3TextNode(raw: textRaw()))]
                nodes.append(.el(B3El(name, attrs: a, children: inner)))
                lastWasText = false
            default:
                nodes.append(.raw(B3Raw(.comment, "<!-- " + rng.pick(words) + " -->")))
                lastWasText = false
            }
        }
        if nodes.allSatisfy({ if case .text = $0 { false } else { true } }) { nodes.append(.text(B3TextNode(raw: textRaw()))) }
        return nodes
    }

    /// Blocks inside a container whose lines are indented by `indent`, separated by line breaks.
    mutating func blocks(count: Int, indent: String, unit: String, depth: Int) -> [B3Node] {
        var nodes: [B3Node] = []
        for index in 0..<count {
            let separator = rng.chance(20) ? "\n\n" + indent : "\n" + indent
            nodes.append(.text(B3TextNode(raw: separator)))
            _ = index
            let kind = rng.int(0...11)
            switch kind {
            case 0...4:
                nodes.append(.el(B3El("p", attrs: attrs(), children: inline())))
            case 5:
                nodes.append(.el(B3El("h2", attrs: attrs(), children: [.text(B3TextNode(raw: textRaw()))])))
            case 6 where depth < 2:
                let inner = indent + unit
                var children = blocks(count: rng.int(1...3), indent: inner, unit: unit, depth: depth + 1)
                children.append(.text(B3TextNode(raw: "\n" + indent)))
                nodes.append(.el(B3El("div", attrs: attrs(), children: children)))
            case 7:
                let inner = indent + unit
                var children: [B3Node] = []
                for _ in 0..<rng.int(1...3) {
                    children.append(.text(B3TextNode(raw: "\n" + inner)))
                    children.append(.el(B3El("li", attrs: attrs(), children: inline())))
                }
                children.append(.text(B3TextNode(raw: "\n" + indent)))
                nodes.append(.el(B3El("ul", attrs: attrs(), children: children)))
            case 8:
                nodes.append(.raw(B3Raw(.comment, "<!-- " + rng.pick(words) + " " + rng.pick(["<p>", "&amp;", "--x"]) + " -->")))
            case 9:
                nodes.append(.raw(B3Raw(.script, rng.pick(scriptSources))))
            case 10:
                nodes.append(.el(B3El("blockquote", attrs: attrs(), children: [.text(B3TextNode(raw: textRaw()))])))
            default:
                nodes.append(.el(B3El("p", attrs: attrs(), children: inline())))
            }
        }
        return nodes
    }

    // MARK: Pages

    /// A complete document: doctype, `html`, `head` with a script, `body` with blocks. Always has a text to edit
    /// whose last character isn't white space.
    mutating func fullPage() -> B3Source {
        let unit = rng.pick(["  ", "    ", "\t"])
        let head: [B3Node] = [
            .text(B3TextNode(raw: "\n" + unit + unit)),
            .el(B3El("title", children: [.text(B3TextNode(raw: "T"))])),
            .text(B3TextNode(raw: "\n" + unit + unit)),
            .raw(B3Raw(.script, rng.chance(50) ? "<script src='a.js'></script>" : rng.pick(scriptSources))),
            .text(B3TextNode(raw: "\n" + unit)),
        ]
        var bodyChildren = blocks(count: rng.int(2...6), indent: unit + unit, unit: unit, depth: 0)
        bodyChildren.append(.text(B3TextNode(raw: "\n" + unit)))
        let headEl = B3El("head", children: head)
        let bodyEl = B3El("body", children: bodyChildren)
        let writer = B3Writer()
        let doctype = rng.pick(["<!doctype html>", "<!DOCTYPE html>", "<!DOCTYPE html >"])
        writer.put(doctype + "\n")
        let html = B3El("html", children: [.text(B3TextNode(raw: "\n" + unit)), .el(headEl), .text(B3TextNode(raw: "\n" + unit)), .el(bodyEl), .text(B3TextNode(raw: "\n"))])
        writer.write(.el(html), parent: nil)
        writer.put("\n")
        var page = finish(writer, body: bodyEl, isFragment: false)
        page.index(bodyChildren)
        page.collectRaws([.el(html)])
        return page
    }

    /// Fragments that rely on omitted end tags and tags the browser adds.
    mutating func fragment() -> B3Source {
        let writer = B3Writer()
        var top: [B3Node] = []
        switch rng.int(0...3) {
        case 0:
            for i in 0..<rng.int(2...4) {
                top.append(.el(B3El("p", attrs: attrs(), children: [.text(B3TextNode(raw: textRaw(trailingNewline: i < 2 && rng.chance(50))))], omitEnd: true)))
            }
        case 1:
            var items: [B3Node] = [.text(B3TextNode(raw: "\n  "))]
            let count = rng.int(2...4)
            for i in 0..<count {
                let last = i == count - 1
                items.append(.el(B3El("li", children: [.text(B3TextNode(raw: textRaw() + (last ? "\n" : "\n  ")))], omitEnd: true)))
            }
            top.append(.el(B3El("ul", attrs: attrs(), children: items)))
        case 2:
            for i in 0..<rng.int(2...3) {
                if i > 0 { top.append(.text(B3TextNode(raw: rng.pick(["\n", "\n\n"])))) }
                top.append(.el(B3El("p", attrs: attrs(), children: inline())))
            }
        default:
            top.append(.el(B3El("div", attrs: attrs(), children: [
                .text(B3TextNode(raw: "\n    ")),
                .el(B3El("p", attrs: attrs(), children: inline())),
                .text(B3TextNode(raw: "\n    ")),
                .el(B3El("p", attrs: attrs(), children: [.text(B3TextNode(raw: textRaw()))], omitEnd: true)),
            ], omitEnd: false)))
        }
        for node in top { writer.write(node, parent: nil) }
        var page = finish(writer, body: nil, isFragment: true)
        page.bodyContent = 0..<page.source.utf8.count
        page.index(top)
        page.collectRaws(top)
        return page
    }

    private func finish(_ writer: B3Writer, body: B3El?, isFragment: Bool) -> B3Source {
        var page = B3Source()
        page.source = writer.out
        page.isFragment = isFragment
        page.bodyContent = body?.content ?? 0..<writer.position
        return page
    }
}

extension B3Source {
    mutating func collectRaws(_ nodes: [B3Node]) {
        for node in nodes {
            switch node {
            case .text: break
            case .raw(let r): raws.append(r)
            case .el(let e): collectRaws(e.children)
            }
        }
    }

    /// Walks the model to fill `elements`, `texts` and `raws` from the nodes under `root` (the body, or the
    /// fragment's top-level nodes).
    mutating func index(_ nodes: [B3Node]) {
        for node in nodes {
            switch node {
            case .text(let t): if !t.isBlank { texts.append(t) }
            case .raw: break
            case .el(let e):
                elements.append(e)
                index(e.children)
            }
        }
    }
}
