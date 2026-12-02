import Foundation

/// SplitMix64: small deterministic generator for property tests.
struct SplitMix64: RandomNumberGenerator {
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

/// The seed of this test run: `CLEAR_SEED` (an unsigned integer) or a fresh random one. Put `AuditSeed.note`
/// in every property test's failure message so a failure can be reproduced.
enum AuditSeed {
    static let value: UInt64 = {
        if let text = ProcessInfo.processInfo.environment["CLEAR_SEED"], let seed = UInt64(text) { return seed }
        return UInt64.random(in: UInt64.min ... UInt64.max)
    }()
    static var note: String { "CLEAR_SEED=\(value)" }
    /// A generator for one test; `salt` keeps different tests' streams apart.
    static func generator(salt: UInt64) -> SplitMix64 { SplitMix64(seed: value &+ salt &* 0x1000_0000_01B3) }
}
