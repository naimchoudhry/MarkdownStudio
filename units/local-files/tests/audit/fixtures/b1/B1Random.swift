import Foundation

// Seeded random numbers for the property tests. The seed comes from CLEAR_SEED, else a fresh random one; every
// failure message prints it.

nonisolated struct B1SplitMix64: RandomNumberGenerator {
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

nonisolated func b1Seed() -> UInt64 {
    if let text = ProcessInfo.processInfo.environment["CLEAR_SEED"], let value = UInt64(text) { return value }
    return UInt64.random(in: 0...UInt64.max)
}

nonisolated extension RandomNumberGenerator {
    mutating func b1Int(_ range: ClosedRange<Int>) -> Int {
        range.lowerBound + Int(next() % UInt64(range.upperBound - range.lowerBound + 1))
    }
    mutating func b1Pick<T>(_ items: [T]) -> T { items[b1Int(0...(items.count - 1))] }
    /// True `percent` times in a hundred.
    mutating func b1Chance(_ percent: Int) -> Bool { b1Int(0...99) < percent }
}
