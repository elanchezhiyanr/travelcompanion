import Foundation

public enum SplitMethod: String, CaseIterable, Codable, Hashable, Sendable {
    case equal
    case exact
    case shares
    case percent
}

public struct SplitEntry: Codable, Hashable, Sendable {
    public var participantID: UUID
    /// Ignored for `.equal`. Amount in the expense currency for `.exact`, weight for `.shares`, percentage for `.percent`.
    public var value: Decimal

    public init(participantID: UUID, value: Decimal = .zero) {
        self.participantID = participantID
        self.value = value
    }
}

public enum SplitValidationError: Error, Equatable, Sendable {
    case noParticipants
    case nonPositiveTotal
    case negativeValue
    case exactSumMismatch(expected: Decimal, actual: Decimal)
    case percentSumMismatch(actual: Decimal)
    case zeroWeights
}

public enum Splitter {
    /// Checks a split before saving. `total` is in the expense's own currency.
    public static func validate(method: SplitMethod, total: Decimal, entries: [SplitEntry]) -> SplitValidationError? {
        guard !entries.isEmpty else { return .noParticipants }
        guard total.isPositive else { return .nonPositiveTotal }
        if method != .equal, entries.contains(where: { $0.value < .zero }) { return .negativeValue }

        switch method {
        case .equal:
            return nil
        case .exact:
            let sum = Money.sum(entries.map(\.value))
            return sum == total ? nil : .exactSumMismatch(expected: total, actual: sum)
        case .percent:
            let sum = Money.sum(entries.map(\.value))
            return sum == 100 ? nil : .percentSumMismatch(actual: sum)
        case .shares:
            return Money.sum(entries.map(\.value)).isPositive ? nil : .zeroWeights
        }
    }

    /// Splits a home-currency amount according to the split. The result always sums to `homeAmount` exactly.
    public static func allocate(homeAmount: Decimal, method: SplitMethod, entries: [SplitEntry]) -> [UUID: Decimal] {
        let weights: [(UUID, Decimal)] = entries.map { entry in
            (entry.participantID, method == .equal ? 1 : max(entry.value, .zero))
        }
        return allocate(Money.round(homeAmount), weights: weights)
    }

    /// Largest-remainder allocation to the home minor unit.
    static func allocate(_ total: Decimal, weights: [(UUID, Decimal)]) -> [UUID: Decimal] {
        let weightSum = Money.sum(weights.map(\.1))
        guard weightSum.isPositive, !weights.isEmpty else { return [:] }

        let unit = Money.minorUnit
        var floors: [Decimal] = []
        var remainders: [(index: Int, remainder: Decimal)] = []
        for (index, (_, weight)) in weights.enumerated() {
            let exact = total * weight / weightSum
            let floored = Money.floor(exact)
            floors.append(floored)
            remainders.append((index, exact - floored))
        }

        var leftover = total - Money.sum(floors)
        // Stable order: larger remainder first, then original order.
        let order = remainders.sorted { lhs, rhs in
            lhs.remainder != rhs.remainder ? lhs.remainder > rhs.remainder : lhs.index < rhs.index
        }
        var cursor = 0
        while leftover >= unit, !order.isEmpty {
            floors[order[cursor % order.count].index] += unit
            leftover -= unit
            cursor += 1
        }

        var result: [UUID: Decimal] = [:]
        for (index, (id, _)) in weights.enumerated() {
            result[id, default: .zero] += floors[index]
        }
        return result
    }
}
