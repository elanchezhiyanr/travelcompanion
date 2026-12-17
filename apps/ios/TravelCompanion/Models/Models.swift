import Foundation
import SwiftData
import TravelCore

@Model
final class Trip {
    @Attribute(.unique) var id: UUID
    var name: String
    var homeCurrency: String
    var localCurrencies: [String]
    var startDate: Date
    var endDate: Date?
    var createdAt: Date
    /// Remembered defaults for the add-expense form.
    var lastMethodRaw: String?
    var lastCurrency: String?

    @Relationship(deleteRule: .cascade, inverse: \Participant.trip) var participants: [Participant] = []
    @Relationship(deleteRule: .cascade, inverse: \Expense.trip) var expenses: [Expense] = []
    @Relationship(deleteRule: .cascade, inverse: \CashTopUpRecord.trip) var topUps: [CashTopUpRecord] = []
    @Relationship(deleteRule: .cascade, inverse: \Settlement.trip) var settlements: [Settlement] = []
    /// Passes stay saved when a trip is deleted; they are only unlinked.
    @Relationship(deleteRule: .nullify, inverse: \BoardingPassRecord.trip) var boardingPasses: [BoardingPassRecord] = []

    init(name: String, homeCurrency: String, localCurrencies: [String], startDate: Date, endDate: Date? = nil) {
        self.id = UUID()
        self.name = name
        self.homeCurrency = homeCurrency
        self.localCurrencies = localCurrencies
        self.startDate = startDate
        self.endDate = endDate
        self.createdAt = .now
    }

    var me: Participant? { participants.first(where: \.isMe) }

    var sortedParticipants: [Participant] {
        participants.sorted { lhs, rhs in
            if lhs.isMe != rhs.isMe { return lhs.isMe }
            return lhs.createdAt < rhs.createdAt
        }
    }

    func participant(_ id: UUID) -> Participant? {
        participants.first { $0.id == id }
    }

    /// True when the participant is referenced by any expense, split or settlement.
    func isReferenced(_ participant: Participant) -> Bool {
        let id = participant.id
        return expenses.contains { $0.payerID == id || $0.splitEntries.contains { $0.participantID == id } }
            || settlements.contains { $0.fromID == id || $0.toID == id }
    }
}

@Model
final class Participant {
    @Attribute(.unique) var id: UUID
    var name: String
    var isMe: Bool
    var createdAt: Date
    var trip: Trip?

    init(name: String, isMe: Bool = false) {
        self.id = UUID()
        self.name = name
        self.isMe = isMe
        self.createdAt = .now
    }
}

enum ExpenseCategory: String, CaseIterable, Codable, Identifiable {
    case food, transport, stay, activities, shopping, other

    var id: String { rawValue }

    var title: String {
        switch self {
        case .food: "Food & drink"
        case .transport: "Transport"
        case .stay: "Stay"
        case .activities: "Activities"
        case .shopping: "Shopping"
        case .other: "Other"
        }
    }

    var symbol: String {
        switch self {
        case .food: "fork.knife"
        case .transport: "tram.fill"
        case .stay: "bed.double.fill"
        case .activities: "ticket.fill"
        case .shopping: "bag.fill"
        case .other: "square.grid.2x2.fill"
        }
    }
}

@Model
final class Expense {
    @Attribute(.unique) var id: UUID
    var title: String
    var categoryRaw: String
    var date: Date
    var createdAt: Date
    var methodRaw: String
    /// Card: the home amount. Cash: the foreign amount in `currency`.
    var amount: Decimal
    var currency: String
    /// Card only: the amount on the bill in local currency, for reference.
    var billAmount: Decimal?
    var billCurrency: String?
    /// Cash only: a rate entered by the user when no top-up rate applies.
    var manualRate: Decimal?
    var payerID: UUID
    var splitMethodRaw: String
    var splitEntries: [SplitEntry]
    var note: String
    var trip: Trip?

    init(
        title: String,
        category: ExpenseCategory,
        date: Date,
        method: PaymentMethod,
        amount: Decimal,
        currency: String,
        payerID: UUID,
        splitMethod: SplitMethod,
        splitEntries: [SplitEntry]
    ) {
        self.id = UUID()
        self.title = title
        self.categoryRaw = category.rawValue
        self.date = date
        self.createdAt = .now
        self.methodRaw = method.rawValue
        self.amount = amount
        self.currency = currency
        self.payerID = payerID
        self.splitMethodRaw = splitMethod.rawValue
        self.splitEntries = splitEntries
        self.note = ""
    }

    var category: ExpenseCategory {
        get { ExpenseCategory(rawValue: categoryRaw) ?? .other }
        set { categoryRaw = newValue.rawValue }
    }

    var method: PaymentMethod {
        get { PaymentMethod(rawValue: methodRaw) ?? .card }
        set { methodRaw = newValue.rawValue }
    }

    var splitMethod: SplitMethod {
        get { SplitMethod(rawValue: splitMethodRaw) ?? .equal }
        set { splitMethodRaw = newValue.rawValue }
    }
}

enum TopUpKind: String, CaseIterable, Codable, Identifiable {
    case atm, exchange

    var id: String { rawValue }
    var title: String { self == .atm ? "ATM withdrawal" : "Currency exchange" }
    var symbol: String { self == .atm ? "banknote.fill" : "arrow.left.arrow.right" }
}

@Model
final class CashTopUpRecord {
    @Attribute(.unique) var id: UUID
    var kindRaw: String
    var date: Date
    var createdAt: Date
    var currency: String
    /// Foreign cash received.
    var foreignAmount: Decimal
    /// Total debited from the home account, fees included.
    var homeAmount: Decimal
    var note: String
    var trip: Trip?

    init(kind: TopUpKind, date: Date, currency: String, foreignAmount: Decimal, homeAmount: Decimal) {
        self.id = UUID()
        self.kindRaw = kind.rawValue
        self.date = date
        self.createdAt = .now
        self.currency = currency
        self.foreignAmount = foreignAmount
        self.homeAmount = homeAmount
        self.note = ""
    }

    var kind: TopUpKind {
        get { TopUpKind(rawValue: kindRaw) ?? .atm }
        set { kindRaw = newValue.rawValue }
    }

    var rate: Decimal? { foreignAmount > 0 ? homeAmount / foreignAmount : nil }
}

@Model
final class Settlement {
    @Attribute(.unique) var id: UUID
    var date: Date
    var fromID: UUID
    var toID: UUID
    var amount: Decimal
    var trip: Trip?

    init(date: Date, fromID: UUID, toID: UUID, amount: Decimal) {
        self.id = UUID()
        self.date = date
        self.fromID = fromID
        self.toID = toID
        self.amount = amount
    }
}
