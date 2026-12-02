import Foundation

/// Small deterministic generator for the property tests. Seed: `CLEAR_SEED` or a fresh random one.
nonisolated struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    init(seed: UInt64) { state = seed }
    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

nonisolated func auditSeed() -> UInt64 {
    if let text = ProcessInfo.processInfo.environment["CLEAR_SEED"], let seed = UInt64(text) { return seed }
    return UInt64.random(in: .min ... .max)
}

/// A random string over a small alphabet that includes line breaks, surrogate pairs and combining marks.
nonisolated func randomText(_ rng: inout SplitMix64, maxLength: Int, alphabet: [String] = ["a", "b", "c", " ", "\n", "\r\n", "\r", "é", "😀", "😁", "e\u{301}", "\u{2028}", "x"]) -> String {
    let n = Int.random(in: 0...maxLength, using: &rng)
    var s = ""
    for _ in 0..<n { s += alphabet.randomElement(using: &rng)! }
    return s
}
