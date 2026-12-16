import Foundation

public enum PaymentMethod: String, CaseIterable, Codable, Hashable, Sendable {
    /// Charged to a home account; the amount is already in the home currency.
    case card
    /// Paid with foreign cash from a top-up.
    case cash
}

public struct ExpenseInput: Identifiable, Hashable, Sendable {
    public let id: UUID
    public let date: Date
    public let createdAt: Date
    public let method: PaymentMethod
    /// For `.card` this is the home amount. For `.cash` it is the foreign amount in `currency`.
    public let amount: Decimal
    public let currency: String
    public let payerID: UUID
    public let splitMethod: SplitMethod
    public let splitEntries: [SplitEntry]
    public let manualRate: Decimal?

    public init(
        id: UUID = UUID(),
        date: Date,
        createdAt: Date? = nil,
        method: PaymentMethod,
        amount: Decimal,
        currency: String,
        payerID: UUID,
        splitMethod: SplitMethod = .equal,
        splitEntries: [SplitEntry],
        manualRate: Decimal? = nil
    ) {
        self.id = id
        self.date = date
        self.createdAt = createdAt ?? date
        self.method = method
        self.amount = amount
        self.currency = currency
        self.payerID = payerID
        self.splitMethod = splitMethod
        self.splitEntries = splitEntries
        self.manualRate = manualRate
    }
}

public struct TripInput: Sendable {
    public let homeCurrency: String
    public let meID: UUID
    public let participantIDs: [UUID]
    public let expenses: [ExpenseInput]
    public let topUps: [CashTopUp]
    public let settlements: [LedgerSettlement]

    public init(
        homeCurrency: String,
        meID: UUID,
        participantIDs: [UUID],
        expenses: [ExpenseInput],
        topUps: [CashTopUp],
        settlements: [LedgerSettlement]
    ) {
        self.homeCurrency = homeCurrency
        self.meID = meID
        self.participantIDs = participantIDs
        self.expenses = expenses
        self.topUps = topUps
        self.settlements = settlements
    }
}

public struct PricedExpense: Hashable, Sendable {
    public let id: UUID
    public let homeAmount: Decimal?
    public let quality: ConversionQuality
    public let shares: [UUID: Decimal]
}

public struct TripReport: Sendable {
    public let expenses: [UUID: PricedExpense]
    public let pools: [String: CashPoolStatus]
    public let balances: [UUID: ParticipantBalance]
    public let transfers: [Transfer]
    /// Sum of every priced expense.
    public let totalSpend: Decimal
    /// The device owner's share of all priced expenses.
    public let myShare: Decimal
    public let needsRateCount: Int

    public static let empty = TripReport(
        expenses: [:], pools: [:], balances: [:], transfers: [], totalSpend: .zero, myShare: .zero, needsRateCount: 0
    )
}

public enum TripCalculator {
    public static func report(_ input: TripInput) -> TripReport {
        let cashSpends = input.expenses
            .filter { $0.method == .cash }
            .map(cashSpend(meID: input.meID))
        let cash = CashLedger.compute(topUps: input.topUps, spends: cashSpends)

        var priced: [UUID: PricedExpense] = [:]
        var ledger: [LedgerExpense] = []
        var total = Decimal.zero
        var needsRate = 0

        for expense in input.expenses {
            let homeAmount: Decimal?
            let quality: ConversionQuality
            switch expense.method {
            case .card:
                homeAmount = Money.round(expense.amount)
                quality = .exact
            case .cash:
                let conversion = cash.conversions[expense.id]
                homeAmount = conversion?.homeAmount
                quality = conversion?.quality ?? .needsRate
            }

            var shares: [UUID: Decimal] = [:]
            if let homeAmount {
                let entries = expense.splitEntries.isEmpty ? [SplitEntry(participantID: expense.payerID)] : expense.splitEntries
                let method = expense.splitEntries.isEmpty ? SplitMethod.equal : expense.splitMethod
                shares = Splitter.allocate(homeAmount: homeAmount, method: method, entries: entries)
                ledger.append(LedgerExpense(payerID: expense.payerID, homeAmount: homeAmount, shares: shares))
                total += homeAmount
            } else {
                needsRate += 1
            }
            priced[expense.id] = PricedExpense(id: expense.id, homeAmount: homeAmount, quality: quality, shares: shares)
        }

        let balances = Balances.compute(participantIDs: input.participantIDs, expenses: ledger, settlements: input.settlements)
        let transfers = Balances.suggestTransfers(balances, order: input.participantIDs)
        let myShare = balances[input.meID]?.share ?? .zero

        return TripReport(
            expenses: priced,
            pools: cash.pools,
            balances: balances,
            transfers: transfers,
            totalSpend: total,
            myShare: myShare,
            needsRateCount: needsRate
        )
    }

    /// Previews the home cost of a cash expense draft against the trip's saved data.
    public static func previewCash(_ draft: ExpenseInput, in input: TripInput) -> CashConversion? {
        guard draft.method == .cash else { return nil }
        let spends = input.expenses.filter { $0.method == .cash }.map(cashSpend(meID: input.meID))
        return CashLedger.preview(cashSpend(meID: input.meID)(draft), topUps: input.topUps, spends: spends, replacing: draft.id)
    }

    private static func cashSpend(meID: UUID) -> (ExpenseInput) -> CashSpend {
        { expense in
            CashSpend(
                id: expense.id,
                date: expense.date,
                createdAt: expense.createdAt,
                currency: expense.currency,
                foreignAmount: expense.amount,
                consumesOwnCash: expense.payerID == meID,
                manualRate: expense.manualRate
            )
        }
    }
}
