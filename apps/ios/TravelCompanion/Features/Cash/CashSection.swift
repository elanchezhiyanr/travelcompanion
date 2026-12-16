import SwiftData
import SwiftUI
import TravelCore

struct CashSection: View {
    let trip: Trip
    let report: TripReport
    let onSelect: (CashTopUpRecord) -> Void

    @Environment(\.modelContext) private var context

    private var currencies: [String] {
        Set(trip.topUps.map(\.currency)).union(report.pools.keys).sorted()
    }

    var body: some View {
        if trip.topUps.isEmpty {
            ContentUnavailableView {
                Label("No cash yet", systemImage: "banknote")
            } description: {
                Text("Record an ATM withdrawal with the amount debited from your account, fees included. Cash expenses then use that exact rate.")
            }
            .listRowBackground(Color.clear)
        }

        ForEach(currencies, id: \.self) { code in
            Section {
                if let pool = report.pools[code] {
                    PoolSummary(pool: pool, homeCurrency: trip.homeCurrency)
                }
                ForEach(trip.topUps.filter { $0.currency == code }.sorted { ($0.date, $0.createdAt) > ($1.date, $1.createdAt) }) { topUp in
                    Button { onSelect(topUp) } label: {
                        TopUpRow(topUp: topUp, homeCurrency: trip.homeCurrency)
                    }
                    .tint(.primary)
                    .swipeActions {
                        Button("Delete", role: .destructive) { context.delete(topUp) }
                    }
                }
            } header: {
                Text("\(code) · \(Format.currencyName(code))")
            }
        }
    }
}

private struct PoolSummary: View {
    let pool: CashPoolStatus
    let homeCurrency: String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("On hand").font(.caption).foregroundStyle(.secondary)
                    Text(Format.money(pool.remainingForeign, pool.currency))
                        .font(.title2.weight(.bold))
                        .monospacedDigit()
                        .foregroundStyle(pool.remainingForeign < 0 ? .red : .primary)
                }
                Spacer()
                VStack(alignment: .trailing, spacing: 2) {
                    Text("Worth").font(.caption).foregroundStyle(.secondary)
                    Text(Format.money(pool.remainingHome, homeCurrency)).monospacedDigit()
                }
            }
            HStack {
                Text("Withdrawn \(Format.money(pool.withdrawnForeign, pool.currency))")
                Spacer()
                Text("Spent \(Format.money(pool.spentForeign, pool.currency))")
            }
            .font(.caption)
            .foregroundStyle(.secondary)
            .monospacedDigit()

            if let rate = pool.averageRate {
                Text("Average rate \(Format.rate(rate, foreign: pool.currency, home: homeCurrency))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if pool.remainingForeign < 0 {
                Label("You've spent more cash than you've recorded withdrawing.", systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}

private struct TopUpRow: View {
    let topUp: CashTopUpRecord
    let homeCurrency: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: topUp.kind.symbol)
                .frame(width: 36, height: 36)
                .foregroundStyle(.tint)
                .background(.tint.opacity(0.12), in: RoundedRectangle(cornerRadius: Theme.radius))
                .accessibilityLabel(topUp.kind.title)
            VStack(alignment: .leading, spacing: 3) {
                Text(Format.money(topUp.foreignAmount, topUp.currency))
                    .font(.body.weight(.medium))
                    .monospacedDigit()
                Text(topUp.date, format: .dateTime.day().month().hour().minute())
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 3) {
                Text(Format.money(topUp.homeAmount, homeCurrency)).monospacedDigit()
                if let rate = topUp.rate {
                    Text(Format.rate(rate, foreign: topUp.currency, home: homeCurrency))
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}
