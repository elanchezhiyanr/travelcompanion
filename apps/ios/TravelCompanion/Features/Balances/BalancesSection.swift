import SwiftData
import SwiftUI
import TravelCore

struct BalancesSection: View {
    let trip: Trip
    let report: TripReport
    let onSettle: (Transfer?) -> Void

    @Environment(\.modelContext) private var context

    var body: some View {
        Section("People") {
            ForEach(trip.sortedParticipants) { participant in
                BalanceRow(
                    participant: participant,
                    balance: report.balances[participant.id] ?? ParticipantBalance(participantID: participant.id),
                    currency: trip.homeCurrency
                )
            }
        }

        Section {
            if report.transfers.isEmpty {
                Label("Everyone is settled up", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(.secondary)
            } else {
                ForEach(report.transfers, id: \.self) { transfer in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(name(transfer.fromID)) pays \(name(transfer.toID))")
                            Text(Format.money(transfer.amount, trip.homeCurrency))
                                .font(.headline)
                                .monospacedDigit()
                        }
                        Spacer()
                        Button("Record") { onSettle(transfer) }
                            .buttonStyle(.bordered)
                            .accessibilityLabel("Record payment from \(name(transfer.fromID)) to \(name(transfer.toID))")
                    }
                }
            }
        } header: {
            Text("Settle up")
        }

        if !trip.settlements.isEmpty {
            Section("Payments recorded") {
                ForEach(trip.settlements.sorted { $0.date > $1.date }) { settlement in
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("\(name(settlement.fromID)) paid \(name(settlement.toID))")
                            Text(settlement.date, format: .dateTime.day().month())
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Text(Format.money(settlement.amount, trip.homeCurrency)).monospacedDigit()
                    }
                    .accessibilityElement(children: .combine)
                    .swipeActions {
                        Button("Delete", role: .destructive) { context.delete(settlement) }
                    }
                }
            }
        }
    }

    private func name(_ id: UUID) -> String {
        guard let participant = trip.participant(id) else { return "Someone" }
        return participant.isMe ? "You" : participant.name
    }
}

private struct BalanceRow: View {
    let participant: Participant
    let balance: ParticipantBalance
    let currency: String

    var body: some View {
        let net = Money.round(balance.net)
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Text(participant.isMe ? "\(participant.name) (you)" : participant.name).font(.body.weight(.medium))
                Text("Paid \(Format.money(balance.paid, currency)) · Share \(Format.money(balance.share, currency))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }
            Spacer()
            VStack(alignment: .trailing, spacing: 2) {
                Text(Format.money(abs(net), currency))
                    .font(.body.weight(.semibold))
                    .monospacedDigit()
                    .foregroundStyle(net > 0 ? .green : net < 0 ? .red : .secondary)
                Text(net > 0 ? "gets back" : net < 0 ? "owes" : "settled")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
