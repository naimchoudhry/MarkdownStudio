import Foundation

/// Slow reference for source-pane#2.1, written from the clause: longest common prefix, then the longest common
/// suffix that doesn't overlap it, in UTF-16 units.
nonisolated func oracleReplacement(from old: String, to new: String) -> (range: NSRange, replacement: NSRange)? {
    let a = Array(old.utf16), b = Array(new.utf16)
    if a == b { return nil }
    var p = 0
    while p < a.count && p < b.count && a[p] == b[p] { p += 1 }
    var s = 0
    while s < a.count - p && s < b.count - p && a[a.count - 1 - s] == b[b.count - 1 - s] { s += 1 }
    return (NSRange(location: p, length: a.count - p - s), NSRange(location: p, length: b.count - p - s))
}

/// Slow reference for source-pane#3.1: a line starts at 0 and just after each U+000A.
nonisolated func oracleLineStarts(_ text: String) -> [Int] {
    var starts = [0]
    for (i, u) in text.utf16.enumerated() where u == 0x0A { starts.append(i + 1) }
    return starts
}

/// Slow reference for source-pane#3.2: the last line whose start is at or before `index` (never negative).
nonisolated func oracleLine(atCharacter index: Int, lineStarts: [Int]) -> Int {
    var line = 0
    for (i, s) in lineStarts.enumerated() where s <= index { line = i }
    return line
}

/// Applies `replacement` (from `old` to `new`) to `old` and returns the result, as UTF-16 units.
nonisolated func applyReplacement(_ r: (range: NSRange, replacement: NSRange), old: String, new: String) -> [UInt16] {
    let a = Array(old.utf16), b = Array(new.utf16)
    return Array(a[0..<r.range.location]) + Array(b[r.replacement.location..<(r.replacement.location + r.replacement.length)])
        + Array(a[(r.range.location + r.range.length)...])
}
