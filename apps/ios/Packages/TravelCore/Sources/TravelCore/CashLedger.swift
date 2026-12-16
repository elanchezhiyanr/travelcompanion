import Foundation

/// A cash top-up: an ATM withdrawal or a currency exchange.
public struct CashTopUp: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let date: Date
    /// Tie-breaker for top-ups on the same date.
    public let createdAt: Date
    public let currency: String
    /// Foreign cash received.
    public let foreignAmount: Decimal
    /// Total home-currency amount debited, fees included.
    public let homeAmount: Decimal

    public init(id: UUID = UUID(), date: Date, createdAt: Date? = nil, currency: String, foreignAmount: Decimal, homeAmount: Decimal) {
        self.id = id
        self.date = date
        self.createdAt = createdAt ?? date
        self.currency = currency
        self.foreignAmount = foreignAmount
        self.homeAmount = homeAmount
    }

    /// Home currency per one unit of foreign currency.
    public var rate: Decimal? {
        foreignAmount.isPositive ? homeAmount / foreignAmount : nil
    }
}

/// A cash expense that needs converting to the home currency.
public struct CashSpend: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let date: Date
    public let createdAt: Date
    public let currency: String
    public let foreignAmount: Decimal
    /// True when the device owner paid, so the spend draws from their top-ups.
    public let consumesOwnCash: Bool
    /// Optional rate entered by the user. Used when no top-up rate exists, or always when the spend does not consume own cash.
    public let manualRate: Decimal?

    public init(
        id: UUID = UUID(),
        date: Date,
        createdAt: Date? = nil,
        currency: String,
        foreignAmount: Decimal,
        consumesOwnCash: Bool = true,
        manualRate: Decimal? = nil
    ) {
        self.id = id
        self.date = date
        self.createdAt = createdAt ?? date
        self.currency = currency
        self.foreignAmount = foreignAmount
        self.consumesOwnCash = consumesOwnCash
        self.manualRate = manualRate
    }
}

/// How a cash spend was priced.
public enum ConversionQuality: Hashable, Sendable {
    /// Fully covered by top-ups (FIFO).
    case exact
    /// Part or all of the spend used a fallback rate (latest top-up rate or weighted average).
    case estimated
    /// The user's manual rate was used.
    case manual
    /// No rate was available.
    case needsRate
}

public struct TopUpAllocation: Hashable, Sendable {
    public let topUpID: UUID
    public let foreignAmount: Decimal
    public let homeAmount: Decimal
}

public struct CashConversion: Hashable, Sendable {
    public let spendID: UUID
    /// Rounded home cost, or nil when no rate is available.
    public let homeAmount: Decimal?
    public let allocations: [TopUpAllocation]
    /// Foreign amount not covered by any top-up.
    public let uncoveredForeignAmount: Decimal
    public let quality: ConversionQuality

    /// Effective home-per-foreign rate for this spend.
    public func effectiveRate(foreignAmount: Decimal) -> Decimal? {
        guard let homeAmount, foreignAmount.isPositive else { return nil }
        return homeAmount / foreignAmount
    }
}

public struct CashPoolStatus: Hashable, Sendable {
    public let currency: String
    public let withdrawnForeign: Decimal
    public let withdrawnHome: Decimal
    /// Own cash spent (consumed by FIFO, including any overdraw).
    public let spentForeign: Decimal
    public let remainingForeign: Decimal
    /// Home value of the cash still on hand, at the rates of the remaining top-ups.
    public let remainingHome: Decimal

    public var averageRate: Decimal? {
        withdrawnForeign.isPositive ? withdrawnHome / withdrawnForeign : nil
    }
}

public struct CashLedgerResult: Sendable {
    public let conversions: [UUID: CashConversion]
    public let pools: [String: CashPoolStatus]
}

/// Converts cash spends into the home currency using the rates of the top-ups the cash came from.
public enum CashLedger {
    public static func compute(topUps: [CashTopUp], spends: [CashSpend]) -> CashLedgerResult {
        var conversions: [UUID: CashConversion] = [:]
        var pools: [String: CashPoolStatus] = [:]

        let currencies = Set(topUps.map(\.currency)).union(spends.map(\.currency))
        for currency in currencies {
            let lots = topUps
                .filter { $0.currency == currency && $0.foreignAmount.isPositive && $0.homeAmount >= .zero }
                .sorted(by: chronological)
            let currencySpends = spends
                .filter { $0.currency == currency && $0.foreignAmount.isPositive }
                .sorted(by: chronological)

            let result = computeCurrency(currency: currency, lots: lots, spends: currencySpends)
            conversions.merge(result.conversions) { _, new in new }
            pools[currency] = result.pool
        }

        return CashLedgerResult(conversions: conversions, pools: pools)
    }

    /// Previews the conversion of a spend that is not saved yet, given the saved data.
    /// Pass `replacing` to preview an edit of an existing spend.
    public static func preview(_ draft: CashSpend, topUps: [CashTopUp], spends: [CashSpend], replacing: UUID? = nil) -> CashConversion? {
        let others = spends.filter { $0.id != draft.id && $0.id != replacing }
        return compute(topUps: topUps, spends: others + [draft]).conversions[draft.id]
    }

    // MARK: - Private

    private struct Lot {
        let topUp: CashTopUp
        var remainingForeign: Decimal
        var remainingHome: Decimal
    }

    private static func computeCurrency(
        currency: String,
        lots topUps: [CashTopUp],
        spends: [CashSpend]
    ) -> (conversions: [UUID: CashConversion], pool: CashPoolStatus) {
        var lots = topUps.map { Lot(topUp: $0, remainingForeign: $0.foreignAmount, remainingHome: $0.homeAmount) }
        let withdrawnForeign = Money.sum(topUps.map(\.foreignAmount))
        let withdrawnHome = Money.sum(topUps.map(\.homeAmount))
        let averageRate: Decimal? = withdrawnForeign.isPositive ? withdrawnHome / withdrawnForeign : nil
        let latestRate = topUps.last?.rate

        var conversions: [UUID: CashConversion] = [:]
        var lotIndex = 0
        var spentForeign = Decimal.zero
        // Running unrounded home total of own cash spent. Each spend is assigned the change in the rounded
        // running total, so the rounded spends always add up to the rounded total.
        var runningHome = Decimal.zero

        for spend in spends {
            guard spend.consumesOwnCash else {
                conversions[spend.id] = priceWithoutConsuming(spend, averageRate: averageRate)
                continue
            }

            spentForeign += spend.foreignAmount
            var needed = spend.foreignAmount
            var home = Decimal.zero
            var allocations: [TopUpAllocation] = []

            while needed.isPositive, lotIndex < lots.count {
                var lot = lots[lotIndex]
                let take = min(needed, lot.remainingForeign)
                let takeHome: Decimal
                if take == lot.remainingForeign {
                    // Lot exhausted: assign its exact remaining home value so totals never drift.
                    takeHome = lot.remainingHome
                } else {
                    takeHome = min(Money.round(take * (lot.topUp.rate ?? .zero), scale: 6), lot.remainingHome)
                }
                lot.remainingForeign -= take
                lot.remainingHome -= takeHome
                lots[lotIndex] = lot
                needed -= take
                home += takeHome
                allocations.append(TopUpAllocation(topUpID: lot.topUp.id, foreignAmount: take, homeAmount: takeHome))
                if !lot.remainingForeign.isPositive { lotIndex += 1 }
            }

            var quality: ConversionQuality = .exact
            var homeAmount: Decimal? = home
            if needed.isPositive {
                if let fallback = latestRate {
                    home += needed * fallback
                    homeAmount = home
                    quality = .estimated
                } else if let manual = spend.manualRate, manual.isPositive {
                    home += needed * manual
                    homeAmount = home
                    quality = allocations.isEmpty ? .manual : .estimated
                } else {
                    homeAmount = nil
                    quality = .needsRate
                }
            }

            var roundedHome: Decimal?
            if let homeAmount {
                let before = Money.round(runningHome)
                runningHome += homeAmount
                roundedHome = Money.round(runningHome) - before
            }

            conversions[spend.id] = CashConversion(
                spendID: spend.id,
                homeAmount: roundedHome,
                allocations: allocations,
                uncoveredForeignAmount: needed,
                quality: quality
            )
        }

        let remainingHome = Money.sum(lots.map(\.remainingHome))
        let pool = CashPoolStatus(
            currency: currency,
            withdrawnForeign: withdrawnForeign,
            withdrawnHome: withdrawnHome,
            spentForeign: spentForeign,
            remainingForeign: withdrawnForeign - spentForeign,
            remainingHome: Money.round(max(remainingHome, .zero))
        )
        return (conversions, pool)
    }

    private static func priceWithoutConsuming(_ spend: CashSpend, averageRate: Decimal?) -> CashConversion {
        if let manual = spend.manualRate, manual.isPositive {
            return CashConversion(
                spendID: spend.id,
                homeAmount: Money.round(spend.foreignAmount * manual),
                allocations: [],
                uncoveredForeignAmount: spend.foreignAmount,
                quality: .manual
            )
        }
        if let averageRate {
            return CashConversion(
                spendID: spend.id,
                homeAmount: Money.round(spend.foreignAmount * averageRate),
                allocations: [],
                uncoveredForeignAmount: spend.foreignAmount,
                quality: .estimated
            )
        }
        return CashConversion(
            spendID: spend.id,
            homeAmount: nil,
            allocations: [],
            uncoveredForeignAmount: spend.foreignAmount,
            quality: .needsRate
        )
    }

    private static func chronological(_ lhs: CashTopUp, _ rhs: CashTopUp) -> Bool {
        if lhs.date != rhs.date { return lhs.date < rhs.date }
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
        return lhs.id.uuidString < rhs.id.uuidString
    }

    private static func chronological(_ lhs: CashSpend, _ rhs: CashSpend) -> Bool {
        if lhs.date != rhs.date { return lhs.date < rhs.date }
        if lhs.createdAt != rhs.createdAt { return lhs.createdAt < rhs.createdAt }
        return lhs.id.uuidString < rhs.id.uuidString
    }
}
