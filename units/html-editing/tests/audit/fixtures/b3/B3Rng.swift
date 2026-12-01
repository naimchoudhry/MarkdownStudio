import Foundation

/// Small deterministic generator (SplitMix64). The seed comes from `CLEAR_SEED`, else a fresh random one.
struct B3Rng: RandomNumberGenerator {
    var state: UInt64
    let seed: UInt64

    init(seed: UInt64) {
        self.state = seed
        self.seed = seed
    }

    /// `salt` keeps different tests on different streams under one `CLEAR_SEED`.
    static func fromEnvironment(salt: UInt64 = 0) -> B3Rng {
        if let text = ProcessInfo.processInfo.environment["CLEAR_SEED"], let value = UInt64(text) {
            return B3Rng(seed: value &+ salt)
        }
        return B3Rng(seed: UInt64.random(in: 0...UInt64.max))
    }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func int(_ range: ClosedRange<Int>) -> Int { Int.random(in: range, using: &self) }
    mutating func chance(_ percent: Int) -> Bool { int(1...100) <= percent }
    mutating func pick<T>(_ items: [T]) -> T { items[int(0...(items.count - 1))] }
}
