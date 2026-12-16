import Foundation
import TravelCore

/// Maps stored models to TravelCore inputs. Views never re-implement the maths.
extension Trip {
    func ledgerInput(excluding excludedExpenseID: UUID? = nil) -> TripInput {
        let ordered = sortedParticipants
        return TripInput(
            homeCurrency: homeCurrency,
            meID: me?.id ?? UUID(),
            participantIDs: ordered.map(\.id),
            expenses: expenses.filter { $0.id != excludedExpenseID }.map(\.ledgerInput),
            topUps: topUps.map(\.ledgerInput),
            settlements: settlements.map { LedgerSettlement(fromID: $0.fromID, toID: $0.toID, amount: $0.amount) }
        )
    }

    func report() -> TripReport {
        TripCalculator.report(ledgerInput())
    }
}

extension Expense {
    var ledgerInput: ExpenseInput {
        ExpenseInput(
            id: id,
            date: date,
            createdAt: createdAt,
            method: method,
            amount: amount,
            currency: currency,
            payerID: payerID,
            splitMethod: splitMethod,
            splitEntries: splitEntries,
            manualRate: manualRate
        )
    }
}

extension CashTopUpRecord {
    var ledgerInput: CashTopUp {
        CashTopUp(id: id, date: date, createdAt: createdAt, currency: currency, foreignAmount: foreignAmount, homeAmount: homeAmount)
    }
}
