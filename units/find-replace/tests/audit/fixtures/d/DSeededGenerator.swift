// Synthetic-data generator shared by the audit evidence of group D.
import Foundation

/// SplitMix64: small, deterministic, seedable.
struct DSeededGenerator: RandomNumberGenerator {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

enum DSeed {
    /// `CLEAR_SEED` from the environment, else a fresh random seed.
    static func current() -> UInt64 {
        if let text = ProcessInfo.processInfo.environment["CLEAR_SEED"], let value = UInt64(text) { return value }
        return UInt64.random(in: 0...UInt64.max)
    }
}

extension DSeededGenerator {
    mutating func int(_ range: ClosedRange<Int>) -> Int { Int.random(in: range, using: &self) }
    mutating func bool() -> Bool { Bool.random(using: &self) }
    mutating func pick<T>(_ items: [T]) -> T { items[Int.random(in: 0..<items.count, using: &self)] }
    mutating func string(from alphabet: [String], length: ClosedRange<Int>) -> String {
        let n = int(length)
        var out = ""
        for _ in 0..<n { out += pick(alphabet) }
        return out
    }
}
