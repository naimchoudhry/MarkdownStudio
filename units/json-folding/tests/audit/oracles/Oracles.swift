import Foundation
import JSONFoldingContract

/// Slow reference for json-folding#1.2, written from the clause alone.
nonisolated func oracleBlocks(_ text: String) -> [JSONBlock] {
    let u = Array(text.utf16)
    var lineOf = [Int](repeating: 0, count: u.count + 1)
    var line = 0
    for i in 0..<u.count { lineOf[i] = line; if u[i] == 0x0A { line += 1 } }
    var stack: [Int] = []
    var result: [JSONBlock] = []
    var inString = false
    var i = 0
    while i < u.count {
        let c = u[i]
        if inString {
            if c == 0x5C { i += 1 } else if c == 0x22 { inString = false }
        } else if c == 0x22 {
            inString = true
        } else if c == 0x7B || c == 0x5B {
            stack.append(i)
        } else if (c == 0x7D || c == 0x5D), let open = stack.popLast() {
            if lineOf[open] != lineOf[i] { result.append(JSONBlock(open: open, close: i, depth: stack.count)) }
        }
        i += 1
    }
    return result.sorted { $0.open < $1.open }
}

/// What the pane shows for `text` with `folds` (the outermost ones decide): hidden characters left out, and `…`
/// in place of the character right after a visible fold's opening bracket (json-folding#2.2).
nonisolated func oracleDisplay(_ text: String, folds: [JSONFold]) -> String {
    let u = Array(text.utf16)
    var hidden = [Bool](repeating: false, count: u.count)
    var ellipsis = Set<Int>()
    var coveredUntil = -1
    for f in folds.sorted(by: { $0.open < $1.open }) {
        if f.open <= coveredUntil { continue }      // inside an outer fold
        ellipsis.insert(f.open + 1)
        if f.open + 2 <= f.close - 1 { for k in (f.open + 2)...(f.close - 1) { hidden[k] = true } }
        coveredUntil = f.close
    }
    var out: [UInt16] = []
    for i in 0..<u.count where !hidden[i] { out.append(ellipsis.contains(i) ? 0x2026 : u[i]) }
    return String(decoding: out, as: UTF16.self)
}

/// What becomes of a fold when `range` is replaced by `newLength` units (json-folding#3.1), ignoring the later
/// re-check of 3.2: nil when the edit touches it.
nonisolated func oracleFoldAfterEdit(_ f: JSONFold, range: NSRange, newLength: Int) -> JSONFold? {
    let s = range.location, end = range.location + range.length
    if range.length == 0 {
        if s >= f.open + 1 && s <= f.close { return nil }
    } else if s <= f.close && end > f.open {
        return nil
    }
    if f.close < s { return f }
    let delta = newLength - range.length
    return JSONFold(open: f.open + delta, close: f.close + delta)
}

/// The folds that remain after revealing `range` (json-folding#4.1).
nonisolated func oracleFoldsAfterReveal(_ folds: [JSONFold], range: NSRange) -> [JSONFold] {
    folds.filter { f in
        let start = f.open + 1, end = f.close           // interior [start, end)
        let overlaps = range.length > 0 && range.location < end && range.location + range.length > start
        let containsStart = range.location >= start && range.location < end
        return !(overlaps || containsStart)
    }
}

/// `text` with `range` replaced by `with`.
nonisolated func replacing(_ text: String, _ range: NSRange, with s: String) -> String {
    var u = Array(text.utf16)
    u.replaceSubrange(range.location..<(range.location + range.length), with: Array(s.utf16))
    return String(decoding: u, as: UTF16.self)
}
