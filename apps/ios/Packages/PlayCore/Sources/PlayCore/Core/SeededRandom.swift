import Foundation

/// Deterministic SplitMix64 generator. Stored inside game states so every phone and every resume
/// produces the same dice, decks and boards.
public struct SeededRandom: RandomNumberGenerator, Codable, Sendable, Equatable {
    public private(set) var state: UInt64

    public init(seed: UInt64) { self.state = seed }

    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        return Self.mix(state)
    }

    public static func mix(_ value: UInt64) -> UInt64 {
        var z = value
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform integer in `range`.
    public mutating func int(in range: ClosedRange<Int>) -> Int { Int.random(in: range, using: &self) }

    /// Uniform integer in `0..<upperBound`.
    public mutating func int(below upperBound: Int) -> Int { Int.random(in: 0..<upperBound, using: &self) }

    /// A die roll from 1 to `sides`.
    public mutating func roll(_ sides: Int = 6) -> Int { int(in: 1...sides) }

    public mutating func chance(_ probability: Double) -> Bool { Double.random(in: 0..<1, using: &self) < probability }

    public mutating func pick<T>(_ items: [T]) -> T? { items.isEmpty ? nil : items[int(below: items.count)] }

    public mutating func shuffled<T>(_ items: [T]) -> [T] { items.shuffled(using: &self) }

    /// A seed derived from a string, stable across launches and devices (unlike `hashValue`).
    public static func seed(from text: String) -> UInt64 {
        var hash: UInt64 = 0xCBF2_9CE4_8422_2325 // FNV-1a
        for byte in text.utf8 {
            hash ^= UInt64(byte)
            hash &*= 0x100_0000_01B3
        }
        return mix(hash)
    }
}
