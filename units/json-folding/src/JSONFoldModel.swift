// clear-implements: json-folding#1.2
// clear-implements: json-folding#1.3
// clear-implements: json-folding#2.2
// clear-implements: json-folding#2.3
// clear-implements: json-folding#2.5
// clear-implements: json-folding#2.6
// clear-implements: json-folding#3.1
// clear-implements: json-folding#3.2
// clear-implements: json-folding#4.1
import Foundation
import JSONFoldingContract

/// The folding state of one JSON text, without any view: an object or array that spans several lines can be
/// folded to `{…}` or `[…]`. Offsets are UTF-16, as `NSString` uses.
final class JSONFoldModel: JSONFoldModelling {
    private(set) var text: String
    private(set) var blocks: [JSONBlock] = []
    /// The line (counting line feeds) on which each of `blocks` opens.
    private var blockLines: [Int] = []

    /// Folded blocks: opening bracket offset → closing bracket offset.
    private var folded: [Int: Int] = [:]
    /// The outermost folded blocks, in order, which are the ones that decide what's hidden.
    private(set) var visibleFolds: [JSONFold] = []

    init(text: String) {
        self.text = text
        findBlocks()
    }

    var folds: [JSONFold] {
        folded.sorted { $0.key < $1.key }.map { JSONFold(open: $0.key, close: $0.value) }
    }

    // MARK: Blocks

    /// Every bracketed block spanning more than one line, in order of their opening brackets.
    private func findBlocks() {
        var result: [(block: JSONBlock, line: Int)] = []
        var stack: [(offset: Int, line: Int)] = []
        var line = 0
        var inString = false
        var escaped = false
        for (offset, unit) in text.utf16.enumerated() {
            if inString {
                if unit == 0x0A { line += 1 } // an escaped line feed still ends its line
                if escaped { escaped = false }
                else if unit == 0x5C { escaped = true } // backslash
                else if unit == 0x22 { inString = false }
                continue
            }
            switch unit {
            case 0x22: inString = true
            case 0x0A: line += 1
            case 0x7B, 0x5B: stack.append((offset, line)) // { [
            case 0x7D, 0x5D: // } ]
                if let open = stack.popLast(), open.line < line {
                    result.append((JSONBlock(open: open.offset, close: offset, depth: stack.count), open.line))
                }
            default: break
            }
        }
        result.sort { $0.block.open < $1.block.open }
        blocks = result.map(\.block)
        blockLines = result.map(\.line)
    }

    /// The blocks with an arrow in the margin: the first to open on each line, unless it's hidden.
    func markers(in characterRange: NSRange) -> [JSONFoldMarker] {
        var result: [JSONFoldMarker] = []
        for (index, block) in blocks.enumerated() where NSLocationInRange(block.open, characterRange) {
            guard index == 0 || blockLines[index - 1] != blockLines[index] else { continue }
            guard !isHidden(block.open) else { continue }
            result.append(JSONFoldMarker(block: block, isFolded: folded[block.open] != nil))
        }
        return result
    }

    // MARK: Folding

    func toggle(_ block: JSONBlock, selection: NSRange) -> NSRange {
        if folded[block.open] != nil {
            folded[block.open] = nil
            foldsDidChange()
            return selection
        }
        folded[block.open] = block.close
        foldsDidChange()
        return selectionOutside(JSONFold(open: block.open, close: block.close), selection)
    }

    /// Folds every block inside the outermost one, so the top level stays open.
    func foldAll(selection: NSRange) -> NSRange {
        for block in blocks where block.depth > 0 { folded[block.open] = block.close }
        foldsDidChange()
        guard let first = visibleFolds.first else { return selection }
        return selectionOutside(first, selection)
    }

    func unfoldAll() {
        guard !folded.isEmpty else { return }
        folded.removeAll()
        foldsDidChange()
    }

    /// Unfolds whatever hides any of `range`, such as a find match.
    func reveal(_ range: NSRange) -> Bool {
        let hiding = folded.filter { open, close in
            NSIntersectionRange(NSRange(location: open + 1, length: close - open - 1), range).length > 0
                || NSLocationInRange(range.location, NSRange(location: open + 1, length: close - open - 1))
        }
        guard !hiding.isEmpty else { return false }
        for open in hiding.keys { folded[open] = nil }
        foldsDidChange()
        return true
    }

    /// The visible fold whose `…` is at `index`, so clicking it unfolds the block.
    func fold(atEllipsis index: Int) -> JSONFold? {
        visibleFolds.first { $0.open + 1 == index }
    }

    /// An insertion point just after `fold`'s closing bracket if the selection starts inside it.
    private func selectionOutside(_ fold: JSONFold, _ selection: NSRange) -> NSRange {
        guard selection.location > fold.open, selection.location <= fold.close else { return selection }
        return NSRange(location: fold.close + 1, length: 0)
    }

    private func foldsDidChange() {
        var result: [JSONFold] = []
        for (open, close) in folded.sorted(by: { $0.key < $1.key }) {
            if let last = result.last, open < last.close { continue } // inside an outer fold
            result.append(JSONFold(open: open, close: close))
        }
        visibleFolds = result
    }

    // MARK: Editing

    /// Keeps the folds in place as text is inserted or removed around them, and unfolds any block
    /// that the edit touches.
    func textWillChange(in range: NSRange, replacementLength: Int) {
        guard !folded.isEmpty else { return }
        let delta = replacementLength - range.length
        var updated: [Int: Int] = [:]
        for (open, close) in folded {
            if NSMaxRange(range) <= open {
                updated[open + delta] = close + delta
            } else if range.location > close {
                updated[open] = close
            }
        }
        folded = updated
        foldsDidChange()
    }

    func textDidChange(to text: String) {
        self.text = text
        findBlocks()
        // Drop folds whose brackets no longer pair up after the edit.
        let valid = Dictionary(blocks.map { ($0.open, $0.close) }, uniquingKeysWith: { first, _ in first })
        let stale = folded.filter { valid[$0.key] != $0.value }
        guard !stale.isEmpty else { return }
        for open in stale.keys { folded[open] = nil }
        foldsDidChange()
    }

    // MARK: Hiding

    /// Whether the character is hidden by a fold (the `…` itself is not).
    func isHidden(_ index: Int) -> Bool {
        guard let fold = fold(containing: index) else { return false }
        return index != fold.open + 1
    }

    /// The outermost fold whose hidden part (between its brackets) contains `index`.
    func fold(containing index: Int) -> JSONFold? {
        var low = 0, high = visibleFolds.count - 1
        while low <= high {
            let mid = (low + high) / 2
            let fold = visibleFolds[mid]
            if index <= fold.open { high = mid - 1 }
            else if index >= fold.close { low = mid + 1 }
            else { return fold }
        }
        return nil
    }
}
