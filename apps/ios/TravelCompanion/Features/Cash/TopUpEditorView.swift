import SwiftData
import SwiftUI

struct TopUpEditorView: View {
    let trip: Trip
    let topUp: CashTopUpRecord?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FocusState private var focused: Field?

    enum Field { case foreign, home }

    @State private var kind: TopUpKind = .atm
    @State private var date = Date.now
    @State private var currency = ""
    @State private var foreignText = ""
    @State private var homeText = ""
    @State private var note = ""
    @State private var isConfirmingDelete = false
    @State private var didLoad = false

    private var foreign: Decimal? { DecimalInput.parse(foreignText) }
    private var home: Decimal? { DecimalInput.parse(homeText) }
    private var rate: Decimal? {
        guard let foreign, let home, foreign > 0, home >= 0 else { return nil }
        return home / foreign
    }
    private var canSave: Bool { rate != nil && !currency.isEmpty }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Type", selection: $kind) {
                        ForEach(TopUpKind.allCases) { Label($0.title, systemImage: $0.symbol).tag($0) }
                    }
                    DatePicker("Date", selection: $date)
                    NavigationLink {
                        CurrencyPickerView(title: "Cash currency", selection: $currency)
                    } label: {
                        LabeledContent("Currency", value: currency.isEmpty ? "Choose" : currency)
                    }
                }

                Section {
                    LabeledContent("Cash received") {
                        HStack {
                            TextField("0", text: $foreignText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .focused($focused, equals: .foreign)
                            Text(currency).foregroundStyle(.secondary)
                        }
                    }
                    LabeledContent("Debited from account") {
                        HStack {
                            TextField("0", text: $homeText)
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .focused($focused, equals: .home)
                            Text(trip.homeCurrency).foregroundStyle(.secondary)
                        }
                    }
                    if let rate {
                        LabeledContent("Effective rate", value: Format.rate(rate, foreign: currency, home: trip.homeCurrency))
                            .monospacedDigit()
                    }
                } footer: {
                    Text("Use the total your bank debited, including ATM fees and markup, so every cash expense reflects what it really cost.")
                }

                Section {
                    TextField("Note", text: $note, axis: .vertical)
                }

                if topUp != nil {
                    Section {
                        Button("Delete top-up", role: .destructive) { isConfirmingDelete = true }
                    } footer: {
                        Text("Cash expenses will be re-priced using your remaining withdrawals.")
                    }
                }
            }
            .navigationTitle(topUp == nil ? "Cash top-up" : "Edit top-up")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!canSave)
                }
            }
            .confirmationDialog("Delete this top-up?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let topUp { context.delete(topUp) }
                    dismiss()
                }
            }
            .onAppear(perform: load)
        }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        if let topUp {
            kind = topUp.kind
            date = topUp.date
            currency = topUp.currency
            foreignText = DecimalInput.string(topUp.foreignAmount)
            homeText = DecimalInput.string(topUp.homeAmount)
            note = topUp.note
        } else {
            currency = trip.lastCurrency ?? trip.localCurrencies.first ?? ""
            focused = .foreign
        }
    }

    private func save() {
        guard let foreign, let home, canSave else { return }
        let target: CashTopUpRecord
        if let topUp {
            target = topUp
        } else {
            target = CashTopUpRecord(kind: kind, date: date, currency: currency, foreignAmount: foreign, homeAmount: home)
            target.trip = trip
            context.insert(target)
        }
        target.kind = kind
        target.date = date
        target.currency = currency
        target.foreignAmount = foreign
        target.homeAmount = home
        target.note = note
        if !trip.localCurrencies.contains(currency), currency != trip.homeCurrency {
            trip.localCurrencies.append(currency)
        }
        dismiss()
    }
}
