import SwiftData
import SwiftUI
import TravelCore

struct SettlementEditorView: View {
    let trip: Trip
    let suggestion: Transfer?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss

    @State private var fromID = UUID()
    @State private var toID = UUID()
    @State private var amountText = ""
    @State private var date = Date.now
    @State private var didLoad = false

    private var amount: Decimal? { DecimalInput.parse(amountText) }
    private var canSave: Bool { (amount ?? 0) > 0 && fromID != toID }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("From", selection: $fromID) { participantOptions }
                    Picker("To", selection: $toID) { participantOptions }
                    HStack {
                        TextField("Amount", text: $amountText).keyboardType(.decimalPad)
                        Text(trip.homeCurrency).foregroundStyle(.secondary)
                    }
                    DatePicker("Date", selection: $date, displayedComponents: .date)
                } footer: {
                    if fromID == toID {
                        Text("Choose two different people.").foregroundStyle(.red)
                    } else {
                        Text("Record money paid back between people on this trip.")
                    }
                }
            }
            .navigationTitle("Record payment")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!canSave)
                }
            }
            .onAppear(perform: load)
        }
    }

    private var participantOptions: some View {
        ForEach(trip.sortedParticipants) { participant in
            Text(participant.isMe ? "\(participant.name) (you)" : participant.name).tag(participant.id)
        }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        let people = trip.sortedParticipants
        if let suggestion {
            fromID = suggestion.fromID
            toID = suggestion.toID
            amountText = DecimalInput.string(suggestion.amount)
        } else {
            fromID = people.first?.id ?? UUID()
            toID = people.dropFirst().first?.id ?? fromID
        }
    }

    private func save() {
        guard let amount, canSave else { return }
        let settlement = Settlement(date: date, fromID: fromID, toID: toID, amount: amount)
        settlement.trip = trip
        context.insert(settlement)
        dismiss()
    }
}
