import SwiftData
import SwiftUI
import TravelCore

struct TripDetailView: View {
    @Bindable var trip: Trip

    enum Section: String, CaseIterable, Identifiable {
        case expenses = "Expenses"
        case cash = "Cash"
        case balances = "Balances"
        case flights = "Flights"
        var id: String { rawValue }
    }

    enum ActiveSheet: Identifiable {
        case newExpense
        case editExpense(Expense)
        case newTopUp
        case editTopUp(CashTopUpRecord)
        case newSettlement(Transfer?)
        case editTrip

        var id: String {
            switch self {
            case .newExpense: "newExpense"
            case .editExpense(let expense): "expense-\(expense.id)"
            case .newTopUp: "newTopUp"
            case .editTopUp(let topUp): "topUp-\(topUp.id)"
            case .newSettlement: "settlement"
            case .editTrip: "trip"
            }
        }
    }

    @State private var section: Section = .expenses
    @State private var sheet: ActiveSheet?
    @State private var passImport: PassImportMethod?

    var body: some View {
        let report = trip.report()
        List {
            SummaryCard(trip: trip, report: report)
                .listRowInsets(EdgeInsets())
                .listRowBackground(Color.clear)

            Picker("Section", selection: $section) {
                ForEach(Section.allCases) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .listRowInsets(EdgeInsets())
            .listRowBackground(Color.clear)

            switch section {
            case .expenses:
                ExpenseListSection(trip: trip, report: report) { sheet = .editExpense($0) }
            case .cash:
                CashSection(trip: trip, report: report) { sheet = .editTopUp($0) }
            case .balances:
                BalancesSection(trip: trip, report: report) { sheet = .newSettlement($0) }
            case .flights:
                TripFlightsSection(trip: trip) { passImport = $0 }
            }
        }
        .listSectionSpacing(.compact)
        .navigationTitle(trip.name)
        .navigationBarTitleDisplayMode(.large)
        .toolbar {
            ToolbarItem(placement: .secondaryAction) {
                Button("Edit trip", systemImage: "pencil") { sheet = .editTrip }
            }
            ToolbarItem(placement: .primaryAction) {
                Menu {
                    Button("Expense", systemImage: "cart.badge.plus") { sheet = .newExpense }
                    Button("Cash top-up", systemImage: "banknote") { sheet = .newTopUp }
                    Button("Settlement", systemImage: "arrow.left.arrow.right") { sheet = .newSettlement(nil) }
                    Menu("Boarding pass", systemImage: "ticket") {
                        PassImportMenuItems { passImport = $0 }
                    }
                } label: {
                    Label("Add", systemImage: "plus")
                } primaryAction: {
                    sheet = .newExpense
                }
            }
        }
        .passImporter(method: $passImport, trip: trip) { added in
            if !added.isEmpty { section = .flights }
        }
        .sheet(item: $sheet) { sheet in
            switch sheet {
            case .newExpense: ExpenseEditorView(trip: trip, expense: nil)
            case .editExpense(let expense): ExpenseEditorView(trip: trip, expense: expense)
            case .newTopUp: TopUpEditorView(trip: trip, topUp: nil)
            case .editTopUp(let topUp): TopUpEditorView(trip: trip, topUp: topUp)
            case .newSettlement(let transfer): SettlementEditorView(trip: trip, suggestion: transfer)
            case .editTrip: TripEditorView(trip: trip)
            }
        }
    }
}

private struct SummaryCard: View {
    let trip: Trip
    let report: TripReport

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Trip total").font(.footnote).foregroundStyle(.secondary)
                    Text(Format.money(report.totalSpend, trip.homeCurrency))
                        .font(.system(.largeTitle, design: .rounded, weight: .bold))
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("My share").font(.footnote).foregroundStyle(.secondary)
                    Text(Format.money(report.myShare, trip.homeCurrency))
                        .font(.title3.weight(.semibold))
                        .monospacedDigit()
                }
            }

            let pools = report.pools.values.sorted { $0.currency < $1.currency }.filter { $0.withdrawnForeign > 0 }
            if !pools.isEmpty {
                Divider()
                HStack(spacing: 16) {
                    Image(systemName: "banknote")
                        .foregroundStyle(.secondary)
                        .accessibilityHidden(true)
                    ForEach(pools, id: \.currency) { pool in
                        Text(Format.money(pool.remainingForeign, pool.currency))
                            .monospacedDigit()
                            .foregroundStyle(pool.remainingForeign < 0 ? .red : .primary)
                    }
                    Spacer()
                    Text("cash on hand").font(.footnote).foregroundStyle(.secondary)
                }
                .font(.subheadline)
                .accessibilityElement(children: .combine)
            }

            if report.needsRateCount > 0 {
                Label(
                    "\(report.needsRateCount) cash \(report.needsRateCount == 1 ? "expense needs" : "expenses need") a rate",
                    systemImage: "exclamationmark.triangle.fill"
                )
                .font(.footnote.weight(.medium))
                .foregroundStyle(.orange)
            }
        }
        .padding(16)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: Theme.radius))
        .padding(.vertical, 4)
    }
}
