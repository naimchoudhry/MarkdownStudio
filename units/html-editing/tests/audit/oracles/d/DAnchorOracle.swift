// Reference for linked-scrolling#8.1-8.3: anchors (source line, page offset) and the interpolation between them.
import Foundation

struct DAnchorOracle {
    var anchors: [(line: Double, offset: Double)]

    /// 8.1 / 8.2: the top anchor, each element kept only when both its line and offset exceed the last kept, and the bottom.
    init(elements: [(line: Int, offset: Double)], lineCount: Int, bottomOffset: Double) {
        var a: [(line: Double, offset: Double)] = [(0, 0)]
        for e in elements where Double(e.line) > a[a.count - 1].line && e.offset > a[a.count - 1].offset {
            a.append((Double(e.line), e.offset))
        }
        a.append((Double(lineCount), bottomOffset))
        anchors = a
    }

    /// 8.3: the line at scroll offset `y`, interpolated; the last anchor's line past it.
    func line(atOffset y: Double) -> Double {
        for i in 0..<(anchors.count - 1) {
            let lo = anchors[i], hi = anchors[i + 1]
            if y >= lo.offset && y < hi.offset {
                guard hi.offset > lo.offset else { return lo.line }
                return lo.line + (hi.line - lo.line) * (y - lo.offset) / (hi.offset - lo.offset)
            }
        }
        return anchors[anchors.count - 1].line
    }

    /// 8.3: the offset for `line`, interpolated the same way; the last anchor's offset past it.
    func offset(forLine line: Double) -> Double {
        for i in 0..<(anchors.count - 1) {
            let lo = anchors[i], hi = anchors[i + 1]
            if line >= lo.line && line < hi.line {
                guard hi.line > lo.line else { return lo.offset }
                return lo.offset + (hi.offset - lo.offset) * (line - lo.line) / (hi.line - lo.line)
            }
        }
        return anchors[anchors.count - 1].offset
    }
}
