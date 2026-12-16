import SwiftData
import SwiftUI

/// Creates a trip, or edits an existing one including its participants.
struct TripEditorView: View {
    let trip: Trip?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @AppStorage(AppSettings.defaultHomeCurrencyKey) private var defaultHomeCurrency = AppSettings.fallbackHomeCurrency
    @AppStorage(AppSettings.myNameKey) private var myName = "Me"

    @State private var name = ""
    @State private var startDate = Date.now
    @State private var hasEndDate = false
    @State private var endDate = Date.now.addingTimeInterval(7 * 86_400)
    @State private var homeCurrency = AppSettings.fallbackHomeCurrency
    @State private var localCurrencies: [String] = []
    @State private var people: [PersonDraft] = []
    @State private var newPersonName = ""
    @State private var blockedRemovalName: String?
    @State private var didLoad = false

    private struct PersonDraft: Identifiable {
        let id: UUID
        var name: String
        let isMe: Bool
        /// The stored participant, if any.
        let existing: Participant?
    }

    private var isValid: Bool {
        !name.trimmingCharacters(in: .whitespaces).isEmpty
            && people.allSatisfy { !$0.name.trimmingCharacters(in: .whitespaces).isEmpty }
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Trip name", text: $name)
                    DatePicker("Starts", selection: $startDate, displayedComponents: .date)
                    Toggle("Has end date", isOn: $hasEndDate)
                    if hasEndDate {
                        DatePicker("Ends", selection: $endDate, in: startDate..., displayedComponents: .date)
                    }
                }

                Section {
                    NavigationLink {
                        CurrencyPickerView(title: "Home currency", selection: $homeCurrency)
                    } label: {
                        LabeledContent("Home currency", value: homeCurrency)
                    }
                    .disabled(trip.map { !$0.expenses.isEmpty || !$0.topUps.isEmpty } ?? false)

                    NavigationLink {
                        CurrencyMultiPickerView(title: "Local currencies", selection: $localCurrencies, excluded: homeCurrency)
                    } label: {
                        LabeledContent("Local currencies", value: localCurrencies.isEmpty ? "None" : localCurrencies.joined(separator: ", "))
                    }
                } header: {
                    Text("Currencies")
                } footer: {
                    Text("Card expenses are recorded in the home currency. Cash is spent in a local currency and converted at your withdrawal rate.")
                }

                Section {
                    ForEach($people) { $person in
                        HStack {
                            TextField("Name", text: $person.name)
                            if person.isMe {
                                Text("You").font(.footnote).foregroundStyle(.secondary)
                            }
                        }
                        .deleteDisabled(person.isMe)
                    }
                    .onDelete(perform: removePeople)

                    HStack {
                        TextField("Add a person", text: $newPersonName)
                            .onSubmit(addPerson)
                        Button(action: addPerson) {
                            Image(systemName: "plus.circle.fill")
                        }
                        .accessibilityLabel("Add person")
                        .disabled(newPersonName.trimmingCharacters(in: .whitespaces).isEmpty)
                    }
                } header: {
                    Text("People")
                } footer: {
                    Text("Add anyone you might split costs with. They don't need the app.")
                }
            }
            .navigationTitle(trip == nil ? "New trip" : "Edit trip")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!isValid)
                }
            }
            .alert(
                "Can't remove \(blockedRemovalName ?? "this person")",
                isPresented: Binding(get: { blockedRemovalName != nil }, set: { if !$0 { blockedRemovalName = nil } })
            ) {
                Button("OK", role: .cancel) {}
            } message: {
                Text("They paid for or share in an expense, or appear in a settlement. Change those first.")
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        if let trip {
            name = trip.name
            startDate = trip.startDate
            hasEndDate = trip.endDate != nil
            endDate = trip.endDate ?? trip.startDate
            homeCurrency = trip.homeCurrency
            localCurrencies = trip.localCurrencies
            people = trip.sortedParticipants.map { PersonDraft(id: $0.id, name: $0.name, isMe: $0.isMe, existing: $0) }
        } else {
            homeCurrency = defaultHomeCurrency
            people = [PersonDraft(id: UUID(), name: myName.isEmpty ? "Me" : myName, isMe: true, existing: nil)]
        }
    }

    private func addPerson() {
        let trimmed = newPersonName.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return }
        people.append(PersonDraft(id: UUID(), name: trimmed, isMe: false, existing: nil))
        newPersonName = ""
    }

    private func removePeople(at offsets: IndexSet) {
        for index in offsets.sorted(by: >) {
            let person = people[index]
            if person.isMe { continue }
            if let existing = person.existing, let trip, trip.isReferenced(existing) {
                blockedRemovalName = person.name
                continue
            }
            people.remove(at: index)
        }
    }

    private func save() {
        let trimmedName = name.trimmingCharacters(in: .whitespaces)
        let currencies = localCurrencies.filter { $0 != homeCurrency }
        let target: Trip
        if let trip {
            target = trip
            target.name = trimmedName
            target.homeCurrency = homeCurrency
            target.localCurrencies = currencies
            target.startDate = startDate
            target.endDate = hasEndDate ? endDate : nil
        } else {
            target = Trip(
                name: trimmedName,
                homeCurrency: homeCurrency,
                localCurrencies: currencies,
                startDate: startDate,
                endDate: hasEndDate ? endDate : nil
            )
            context.insert(target)
        }

        let keptIDs = Set(people.compactMap { $0.existing?.id })
        for participant in target.participants where !keptIDs.contains(participant.id) {
            context.delete(participant)
        }
        for person in people {
            let trimmed = person.name.trimmingCharacters(in: .whitespaces)
            if let existing = person.existing {
                existing.name = trimmed
            } else {
                let participant = Participant(name: trimmed, isMe: person.isMe)
                participant.trip = target
                context.insert(participant)
            }
        }
        dismiss()
    }
}
