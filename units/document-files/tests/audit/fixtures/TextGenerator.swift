import Foundation

/// Random text for property tests: ASCII, line endings, combining marks, emoji, CJK, edge scalars around the
/// surrogate gap and the plane limits. Never U+0000, and never U+FEFF as the first scalar.
enum TextGenerator {
    static let pool: [Unicode.Scalar] = [
        0x41, 0x61, 0x7A, 0x30, 0x20, 0x09, 0x0A, 0x0D, 0x7E, 0x7F, 0x80, 0xE9, 0x301, 0x7FF, 0x800, 0x2028, 0xD7FF,
        0xE000, 0xFEFF, 0xFFFD, 0xFFFF, 0x1F389, 0x10000, 0x10FFFF, 0x4E2D,
    ].map { Unicode.Scalar($0)! }

    static func scalars(_ rng: inout SplitMix64, maxCount: Int) -> [Unicode.Scalar] {
        let count = Int.random(in: 0 ... maxCount, using: &rng)
        var result: [Unicode.Scalar] = []
        for _ in 0 ..< count {
            if Int.random(in: 0 ..< 4, using: &rng) == 0 {
                result.append(Unicode.Scalar(UInt8.random(in: 0x21 ... 0x7D, using: &rng)))
            } else {
                result.append(pool.randomElement(using: &rng)!)
            }
        }
        if result.first?.value == 0xFEFF { result[0] = "x" }
        return result
    }

    static func string(_ rng: inout SplitMix64, maxCount: Int) -> String {
        var view = String.UnicodeScalarView()
        view.append(contentsOf: scalars(&rng, maxCount: maxCount))
        return String(view)
    }
}
