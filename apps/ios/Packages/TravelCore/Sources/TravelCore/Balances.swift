import Foundation

/// A priced expense ready for balance calculation.
public struct LedgerExpense: Hashable, Sendable {
    public let payerID: UUID
    public let homeAmount: Decimal
    public let shares: [UUID: Decimal]

    public init(payerID: UUID, homeAmount: Decimal, shares: [UUID: Decimal]) {
        self.payerID = payerID
        self.homeAmount = homeAmount
        self.shares = shares
    }
}

public struct LedgerSettlement: Hashable, Sendable {
    public let fromID: UUID
    public let toID: UUID
    public let amount: Decimal

    public init(fromID: UUID, toID: UUID, amount: Decimal) {
        self.fromID = fromID
        self.toID = toID
        self.amount = amount
    }
}

public struct ParticipantBalance: Hashable, Sendable {
    public let participantID: UUID
    public var paid: Decimal = .zero
    public var share: Decimal = .zero
    public var settledOut: Decimal = .zero
    public var settledIn: Decimal = .zero

    public init(participantID: UUID) {
        self.participantID = participantID
    }

    /// Positive: the group owes this person. Negative: this person owes the group.
    public var net: Decimal { paid - share + settledOut - settledIn }
}

public struct Transfer: Hashable, Sendable {
    public let fromID: UUID
    public let toID: UUID
    public let amount: Decimal
}

public enum Balances {
    public static func compute(
        participantIDs: [UUID],
        expenses: [LedgerExpense],
        settlements: [LedgerSettlement]
    ) -> [UUID: ParticipantBalance] {
        var balances = Dictionary(uniqueKeysWithValues: participantIDs.map { ($0, ParticipantBalance(participantID: $0)) })
        func touch(_ id: UUID) {
            if balances[id] == nil { balances[id] = ParticipantBalance(participantID: id) }
        }

        for expense in expenses {
            touch(expense.payerID)
            balances[expense.payerID]?.paid += expense.homeAmount
            for (id, amount) in expense.shares {
                touch(id)
                balances[id]?.share += amount
            }
        }
        for settlement in settlements {
            touch(settlement.fromID)
            touch(settlement.toID)
            balances[settlement.fromID]?.settledOut += settlement.amount
            balances[settlement.toID]?.settledIn += settlement.amount
        }
        return balances
    }

    /// Greedy settle-up: the largest debtor pays the largest creditor until everyone is within one minor unit.
    public static func suggestTransfers(_ balances: [UUID: ParticipantBalance], order: [UUID] = []) -> [Transfer] {
        let rank = Dictionary(uniqueKeysWithValues: order.enumerated().map { ($1, $0) })
        func tieBreak(_ lhs: UUID, _ rhs: UUID) -> Bool {
            let l = rank[lhs] ?? Int.max
            let r = rank[rhs] ?? Int.max
            return l != r ? l < r : lhs.uuidString < rhs.uuidString
        }

        let threshold = Money.minorUnit
        var creditors = balances.values.filter { Money.round($0.net) >= threshold }.map { ($0.participantID, Money.round($0.net)) }
        var debtors = balances.values.filter { Money.round($0.net) <= -threshold }.map { ($0.participantID, -Money.round($0.net)) }

        var transfers: [Transfer] = []
        while !creditors.isEmpty, !debtors.isEmpty {
            creditors.sort { $0.1 != $1.1 ? $0.1 > $1.1 : tieBreak($0.0, $1.0) }
            debtors.sort { $0.1 != $1.1 ? $0.1 > $1.1 : tieBreak($0.0, $1.0) }

            let amount = min(creditors[0].1, debtors[0].1)
            transfers.append(Transfer(fromID: debtors[0].0, toID: creditors[0].0, amount: amount))
            creditors[0].1 -= amount
            debtors[0].1 -= amount
            if creditors[0].1 < threshold { creditors.removeFirst() }
            if debtors[0].1 < threshold { debtors.removeFirst() }
        }
        return transfers
    }
}
