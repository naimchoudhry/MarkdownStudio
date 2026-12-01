import Foundation

/// Slow, obviously correct references written from html-pages Requirement 2 alone.
enum B3Oracle {
    /// 2.4: `&`, `<`, `>` escaped; non-breaking spaces as `&nbsp;`.
    static func escapeText(_ s: String) -> String {
        var out = ""
        for ch in s.unicodeScalars {
            switch ch {
            case "&": out += "&amp;"
            case "<": out += "&lt;"
            case ">": out += "&gt;"
            case "\u{a0}": out += "&nbsp;"
            default: out.unicodeScalars.append(ch)
            }
        }
        return out
    }

    /// 2.5: `&`, `"` and non-breaking spaces escaped.
    static func escapeAttribute(_ s: String) -> String {
        var out = ""
        for ch in s.unicodeScalars {
            switch ch {
            case "&": out += "&amp;"
            case "\"": out += "&quot;"
            case "\u{a0}": out += "&nbsp;"
            default: out.unicodeScalars.append(ch)
            }
        }
        return out
    }

    /// 2.5: `<name attr="value">`, an empty value as the bare attribute name.
    static func startTag(name: String, attributes: [(String, String)]) -> String {
        var s = "<" + name
        for (n, v) in attributes {
            s += v.isEmpty ? " " + n : " \(n)=\"\(escapeAttribute(v))\""
        }
        return s + ">"
    }

    /// The source after typing at the end of, or otherwise replacing, text node `index`: only that node's bytes change.
    static func sourceAfterText(_ page: B3Source, node index: Int, newDecoded: String) -> String {
        let node = page.texts[index]
        return B3Source.prefix(page.source, to: node.range.lowerBound) + escapeText(newDecoded)
            + B3Source.slice(page.source, from: node.range.upperBound)
    }

    /// The source after setting attribute `name` of element `index`: only that start tag changes.
    static func sourceAfterAttribute(_ page: B3Source, element index: Int, name: String, value: String) -> String {
        let e = page.elements[index]
        var attrs = e.attrs.map { ($0.name, $0.decoded) }
        if let at = attrs.firstIndex(where: { $0.0 == name }) { attrs[at].1 = value } else { attrs.append((name, value)) }
        return B3Source.prefix(page.source, to: e.start.lowerBound) + startTag(name: e.name, attributes: attrs)
            + B3Source.slice(page.source, from: e.start.upperBound)
    }

    static func withoutWhitespace(_ s: String) -> String {
        String(s.unicodeScalars.filter { !CharacterSet.whitespacesAndNewlines.contains($0) })
    }

    /// 2.8: every script of the page appears in `result`, in order, byte for byte. Returns the first missing one.
    static func firstScriptMissing(_ page: B3Source, in result: String) -> String? {
        var cursor = result.startIndex
        for script in page.scripts {
            guard let found = result.range(of: script, range: cursor..<result.endIndex) else { return script }
            cursor = found.upperBound
        }
        return nil
    }

    /// 2.2/2.3 for a removal or an addition: the bytes outside the body's content are the same, the elements and
    /// comments that were not touched are reused byte for byte, and the body's content equals `expectedBody` up to
    /// white space. `touched`: the ranges of the nodes that changed or went. Returns a description of the first
    /// violation, or nil.
    static func checkStructuralEdit(page: B3Source, result: String, expectedBody: String, touched: Range<Int>,
                                    ancestorsOfEdit: [B3El]) -> String? {
        let bodyStart = page.bodyContent.lowerBound
        let bodyEndFromEnd = page.source.utf8.count - page.bodyContent.upperBound
        let head = B3Source.prefix(page.source, to: bodyStart)
        let tail = B3Source.slice(page.source, from: page.bodyContent.upperBound)
        guard result.hasPrefix(head) else { return "bytes before the body's content changed" }
        guard result.hasSuffix(tail) else { return "bytes after the body's content changed (\(bodyEndFromEnd) expected)" }
        let resultBytes = Array(result.utf8)
        guard resultBytes.count >= head.utf8.count + tail.utf8.count else { return "result shorter than its unchanged parts" }
        let middle = String(decoding: resultBytes[head.utf8.count..<(resultBytes.count - tail.utf8.count)], as: UTF8.self)
        if withoutWhitespace(middle) != withoutWhitespace(expectedBody) {
            return "body content differs beyond white space: expected \(expectedBody.debugDescription), got \(middle.debugDescription)"
        }
        for e in page.elements {
            let inside = touched.contains(e.start.lowerBound) || (e.whole.lowerBound >= touched.lowerBound && e.whole.upperBound <= touched.upperBound)
            let isAncestor = ancestorsOfEdit.contains { $0 === e }
            if inside || isAncestor || e.omitEnd { continue }
            let whole = page.slice(e.whole)
            // An unchanged element without a changed descendant keeps its source; one that has the edit inside is an ancestor.
            if !result.contains(whole) { return "unchanged element rewritten: \(whole.debugDescription)" }
        }
        for r in page.raws where r.kind == .comment {
            if touched.contains(r.range.lowerBound) { continue }
            if !result.contains(r.raw) { return "comment not kept: \(r.raw.debugDescription)" }
        }
        return nil
    }

    static func ancestors(of e: B3El) -> [B3El] {
        var out: [B3El] = []
        var p = e.parent
        while let q = p { out.append(q); p = q.parent }
        return out
    }
}
