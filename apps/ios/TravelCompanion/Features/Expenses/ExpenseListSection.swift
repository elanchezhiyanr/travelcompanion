import SwiftData
import SwiftUI
import TravelCore

struct ExpenseListSection: View {
    let trip: Trip
    let report: TripReport
    let onSelect: (Expense) -> Void

    @Environment(\.modelContext) private var context

    private var days: [(day: Date, expenses: [Expense])] {
        let calendar = Calendar.current
        let grouped = Dictionary(grouping: trip.expenses) { calendar.startOfDay(for: $0.date) }
        return grouped
            .map { (day: $0.key, expenses: $0.value.sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }) }
            .sorted { $0.day > $1.day }
    }

    var body: some View {
        if trip.expenses.isEmpty {
            ContentUnavailableView(
                "No expenses yet",
                systemImage: "cart",
                description: Text("Tap + to add a card or cash expense.")
            )
            .listRowBackground(Color.clear)
        } else {
            ForEach(days, id: \.day) { group in
                Section {
                    ForEach(group.expenses) { expense in
                        Button { onSelect(expense) } label: {
                            ExpenseRow(expense: expense, trip: trip, priced: report.expenses[expense.id])
                        }
                        .tint(.primary)
                        .swipeActions {
                            Button("Delete", role: .destructive) { context.delete(expense) }
                        }
                    }
                } header: {
                    HStack {
                        Text(group.day, format: .dateTime.weekday(.wide).day().month())
                        Spacer()
                        let dayTotal = Money.sum(group.expenses.compactMap { report.expenses[$0.id]?.homeAmount })
                        Text(Format.money(dayTotal, trip.homeCurrency)).monospacedDigit()
                    }
                }
            }
        }
    }
}

private struct ExpenseRow: View {
    let expense: Expense
    let trip: Trip
    let priced: PricedExpense?

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: expense.category.symbol)
                .font(.body)
                .frame(width: 36, height: 36)
                .foregroundStyle(.tint)
                .background(.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: Theme.radius))
                .accessibilityLabel(expense.category.title)

            VStack(alignment: .leading, spacing: 3) {
                Text(expense.title.isEmpty ? expense.category.title : expense.title)
                    .font(.body.weight(.medium))
                    .lineLimit(1)
                HStack(spacing: 6) {
                    Label(expense.method.title, systemImage: expense.method.symbol)
                        .labelStyle(.titleAndIcon)
                    Text(subtitle).lineLimit(1)
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }

            Spacer(minLength: 8)

            VStack(alignment: .trailing, spacing: 3) {
                Text(Format.money(priced?.homeAmount, trip.homeCurrency))
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(priced?.homeAmount == nil ? .orange : .primary)
                if expense.method == .cash {
                    Text(Format.money(expense.amount, expense.currency))
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                } else if let bill = expense.billAmount, let currency = expense.billCurrency {
                    Text(Format.money(bill, currency))
                        .font(.caption)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                if let badge = priced?.quality.badge, priced?.homeAmount != nil {
                    Text(badge).font(.caption2).foregroundStyle(.orange)
                }
            }
        }
        .padding(.vertical, 2)
        .accessibilityElement(children: .combine)
    }

    private var subtitle: String {
        let payer = trip.participant(expense.payerID)
        let splitCount = expense.splitEntries.count
        let paidBy = payer.map { $0.isMe ? "You paid" : "\($0.name) paid" } ?? ""
        guard splitCount > 1 else { return paidBy }
        return "\(paidBy) · split \(splitCount) ways"
    }
}
