import SwiftData
import SwiftUI

/// Edits the details a barcode doesn't carry: times, gate, terminal, group, trip and a note.
struct PassEditorView: View {
    @Bindable var record: BoardingPassRecord

    @Environment(\.dismiss) private var dismiss
    @Query(sort: \Trip.startDate, order: .reverse) private var trips: [Trip]

    @State private var hasDeparture = false
    @State private var departure = Date.now
    @State private var hasBoarding = false
    @State private var boarding = Date.now
    @State private var gate = ""
    @State private var terminal = ""
    @State private var group = ""
    @State private var tripID: UUID?
    @State private var note = ""
    @State private var didLoad = false

    var body: some View {
        NavigationStack {
            Form {
                Section("Times") {
                    Toggle("Departure time", isOn: $hasDeparture)
                    if hasDeparture {
                        DatePicker("Departs", selection: $departure)
                    }
                    Toggle("Boarding time", isOn: $hasBoarding)
                    if hasBoarding {
                        DatePicker("Boards", selection: $boarding)
                    }
                }

                Section("At the airport") {
                    TextField("Terminal", text: $terminal)
                    TextField("Gate", text: $gate)
                        .textInputAutocapitalization(.characters)
                    TextField("Boarding group or zone", text: $group)
                        .textInputAutocapitalization(.characters)
                }

                Section {
                    Picker("Trip", selection: $tripID) {
                        Text("None").tag(UUID?.none)
                        ForEach(trips) { trip in
                            Text(trip.name).tag(UUID?.some(trip.id))
                        }
                    }
                } footer: {
                    Text("Linked passes appear under the trip's Flights tab.")
                }

                Section("Note") {
                    TextField("Note", text: $note, axis: .vertical)
                }
            }
            .navigationTitle("Pass details")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save)
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        hasDeparture = record.departureTime != nil
        departure = record.departureTime ?? defaultTime(hour: 9)
        hasBoarding = record.boardingTime != nil
        boarding = record.boardingTime ?? departure.addingTimeInterval(-40 * 60)
        gate = record.gate
        terminal = record.terminal
        group = record.boardingGroup
        tripID = record.trip?.id
        note = record.note
    }

    /// The flight's calendar day at a local hour, so picking a time starts on the right date.
    private func defaultTime(hour: Int) -> Date {
        guard let flightDate = record.flightDate else { return .now }
        let utc = Calendar.bcbp.dateComponents([.year, .month, .day], from: flightDate)
        var components = DateComponents(year: utc.year, month: utc.month, day: utc.day, hour: hour)
        components.calendar = .current
        return Calendar.current.date(from: components) ?? .now
    }

    private func save() {
        record.departureTime = hasDeparture ? departure : nil
        record.boardingTime = hasBoarding ? boarding : nil
        record.gate = gate.trimmingCharacters(in: .whitespaces)
        record.terminal = terminal.trimmingCharacters(in: .whitespaces)
        record.boardingGroup = group.trimmingCharacters(in: .whitespaces)
        record.trip = trips.first { $0.id == tripID }
        record.note = note
        dismiss()
    }
}
