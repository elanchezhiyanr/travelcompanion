import Foundation
import Testing
@testable import TravelCore

private func day(_ n: Int) -> Date { Date(timeIntervalSince1970: TimeInterval(n * 86_400)) }
private func dec(_ s: String) -> Decimal { Decimal(string: s)! }

@Suite("Cash ledger")
struct CashLedgerTests {
    @Test func singleTopUpUsesItsRate() {
        let atm = CashTopUp(date: day(1), currency: "THB", foreignAmount: 10_000, homeAmount: dec("24310"))
        let spend = CashSpend(date: day(2), currency: "THB", foreignAmount: 1_000)
        let result = CashLedger.compute(topUps: [atm], spends: [spend])

        #expect(result.conversions[spend.id]?.homeAmount == dec("2431"))
        #expect(result.conversions[spend.id]?.quality == .exact)
        #expect(result.pools["THB"]?.remainingForeign == 9_000)
        #expect(result.pools["THB"]?.remainingHome == dec("21879"))
    }

    @Test func spendSpanningTwoTopUpsUsesFifo() {
        let first = CashTopUp(date: day(1), currency: "THB", foreignAmount: 1_000, homeAmount: 2_400)
        let second = CashTopUp(date: day(3), currency: "THB", foreignAmount: 1_000, homeAmount: 2_500)
        let early = CashSpend(date: day(2), currency: "THB", foreignAmount: 600)
        let spanning = CashSpend(date: day(4), currency: "THB", foreignAmount: 800)
        let result = CashLedger.compute(topUps: [second, first], spends: [spanning, early])

        #expect(result.conversions[early.id]?.homeAmount == 1_440)
        // 400 @ 2.40 + 400 @ 2.50
        #expect(result.conversions[spanning.id]?.homeAmount == 1_960)
        #expect(result.conversions[spanning.id]?.allocations.count == 2)
    }

    @Test func exhaustingATopUpNeverDrifts() {
        let atm = CashTopUp(date: day(1), currency: "JPY", foreignAmount: 3, homeAmount: 10)
        let spends = (0..<3).map { CashSpend(date: day(2 + $0), currency: "JPY", foreignAmount: 1) }
        let result = CashLedger.compute(topUps: [atm], spends: spends)
        let total = Money.sum(spends.compactMap { result.conversions[$0.id]?.homeAmount })
        #expect(total == 10)
    }

    @Test func overdrawUsesLatestRateAndIsEstimated() {
        let atm = CashTopUp(date: day(1), currency: "EUR", foreignAmount: 100, homeAmount: 9_000)
        let spend = CashSpend(date: day(2), currency: "EUR", foreignAmount: 150)
        let conversion = CashLedger.compute(topUps: [atm], spends: [spend]).conversions[spend.id]
        #expect(conversion?.homeAmount == 13_500)
        #expect(conversion?.quality == .estimated)
        #expect(conversion?.uncoveredForeignAmount == 50)
    }

    @Test func noTopUpNeedsRateUnlessManual() {
        let bare = CashSpend(date: day(1), currency: "USD", foreignAmount: 10)
        let manual = CashSpend(date: day(1), currency: "USD", foreignAmount: 10, manualRate: dec("84.5"))
        let result = CashLedger.compute(topUps: [], spends: [bare, manual])
        #expect(result.conversions[bare.id]?.homeAmount == nil)
        #expect(result.conversions[bare.id]?.quality == .needsRate)
        #expect(result.conversions[manual.id]?.homeAmount == 845)
        #expect(result.conversions[manual.id]?.quality == .manual)
    }

    @Test func cashPaidByOthersDoesNotConsumeOwnCash() {
        let atm = CashTopUp(date: day(1), currency: "THB", foreignAmount: 1_000, homeAmount: 2_500)
        let theirs = CashSpend(date: day(2), currency: "THB", foreignAmount: 400, consumesOwnCash: false)
        let result = CashLedger.compute(topUps: [atm], spends: [theirs])
        #expect(result.conversions[theirs.id]?.homeAmount == 1_000)
        #expect(result.pools["THB"]?.remainingForeign == 1_000)
    }
}

@Suite("Splitting")
struct SplitTests {
    let a = UUID(), b = UUID(), c = UUID()

    @Test func equalSplitSumsExactly() {
        let shares = Splitter.allocate(homeAmount: 100, method: .equal, entries: [a, b, c].map { SplitEntry(participantID: $0) })
        #expect(Money.sum(shares.values) == 100)
        #expect(shares[a] == dec("33.34"))
        #expect(shares[b] == dec("33.33"))
    }

    @Test func sharesAndPercent() {
        let byShares = Splitter.allocate(
            homeAmount: 400, method: .shares,
            entries: [SplitEntry(participantID: a, value: 2), SplitEntry(participantID: b, value: 1), SplitEntry(participantID: c, value: 1)]
        )
        #expect(byShares[a] == 200)
        let byPercent = Splitter.allocate(
            homeAmount: 50, method: .percent,
            entries: [SplitEntry(participantID: a, value: 70), SplitEntry(participantID: b, value: 30)]
        )
        #expect(byPercent[a] == 35)
        #expect(byPercent[b] == 15)
    }

    @Test func exactSplitScalesToHomeAmount() {
        // 300 THB split 200/100, priced at 750 INR.
        let shares = Splitter.allocate(
            homeAmount: 750, method: .exact,
            entries: [SplitEntry(participantID: a, value: 200), SplitEntry(participantID: b, value: 100)]
        )
        #expect(shares[a] == 500)
        #expect(shares[b] == 250)
    }

    @Test func validation() {
        let entries = [SplitEntry(participantID: a, value: 60), SplitEntry(participantID: b, value: 30)]
        #expect(Splitter.validate(method: .percent, total: 10, entries: entries) == .percentSumMismatch(actual: 90))
        #expect(Splitter.validate(method: .exact, total: 90, entries: entries) == nil)
        #expect(Splitter.validate(method: .equal, total: 10, entries: []) == .noParticipants)
    }
}

@Suite("Balances")
struct BalanceTests {
    @Test func tripReportSettlesUp() {
        let me = UUID(), friend = UUID(), other = UUID()
        let atm = CashTopUp(date: day(1), currency: "THB", foreignAmount: 1_000, homeAmount: 2_500)
        let everyone = [me, friend, other].map { SplitEntry(participantID: $0) }
        let dinner = ExpenseInput(date: day(2), method: .cash, amount: 600, currency: "THB", payerID: me, splitEntries: everyone)
        let hotel = ExpenseInput(date: day(2), method: .card, amount: 9_000, currency: "INR", payerID: friend, splitEntries: everyone)

        let report = TripCalculator.report(TripInput(
            homeCurrency: "INR", meID: me, participantIDs: [me, friend, other],
            expenses: [dinner, hotel], topUps: [atm], settlements: []
        ))

        #expect(report.totalSpend == 10_500)
        #expect(report.myShare == 3_500)
        #expect(report.balances[me]?.net == -2_000)
        #expect(report.balances[friend]?.net == 5_500)
        #expect(report.balances[other]?.net == -3_500)
        #expect(Money.sum(report.transfers.map(\.amount)) == 5_500)
        #expect(report.transfers.allSatisfy { $0.toID == friend })
    }

    @Test func settlementClearsBalance() {
        let me = UUID(), friend = UUID()
        let lunch = ExpenseInput(
            date: day(1), method: .card, amount: 1_000, currency: "INR", payerID: friend,
            splitEntries: [me, friend].map { SplitEntry(participantID: $0) }
        )
        let report = TripCalculator.report(TripInput(
            homeCurrency: "INR", meID: me, participantIDs: [me, friend], expenses: [lunch], topUps: [],
            settlements: [LedgerSettlement(fromID: me, toID: friend, amount: 500)]
        ))
        #expect(report.balances[me]?.net == 0)
        #expect(report.transfers.isEmpty)
    }

    @Test func previewDoesNotDoubleCountAnEditedExpense() {
        let me = UUID()
        let atm = CashTopUp(date: day(1), currency: "THB", foreignAmount: 100, homeAmount: 250)
        let saved = ExpenseInput(date: day(2), method: .cash, amount: 100, currency: "THB", payerID: me, splitEntries: [])
        let input = TripInput(homeCurrency: "INR", meID: me, participantIDs: [me], expenses: [saved], topUps: [atm], settlements: [])
        let edited = ExpenseInput(id: saved.id, date: day(2), method: .cash, amount: 40, currency: "THB", payerID: me, splitEntries: [])
        #expect(TripCalculator.previewCash(edited, in: input)?.homeAmount == 100)
        #expect(TripCalculator.previewCash(edited, in: input)?.quality == .exact)
    }
}
