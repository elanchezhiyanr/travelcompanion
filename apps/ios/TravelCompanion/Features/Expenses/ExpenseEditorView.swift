import SwiftData
import SwiftUI
import TravelCore

struct ExpenseEditorView: View {
    let trip: Trip
    let expense: Expense?

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @FocusState private var amountFocused: Bool

    @State private var draftID = UUID()
    @State private var title = ""
    @State private var category: ExpenseCategory = .food
    @State private var date = Date.now
    @State private var method: PaymentMethod = .card
    @State private var amountText = ""
    @State private var currency = ""
    @State private var billAmountText = ""
    @State private var manualRateText = ""
    @State private var note = ""
    @State private var payerID = UUID()
    @State private var splitIDs: Set<UUID> = []
    @State private var splitMethod: SplitMethod = .equal
    @State private var splitValues: [UUID: String] = [:]
    @State private var isConfirmingDelete = false
    @State private var didLoad = false

    // MARK: Derived

    private var amount: Decimal? { DecimalInput.parse(amountText) }
    private var manualRate: Decimal? { DecimalInput.parse(manualRateText) }
    private var expenseCurrency: String { method == .card ? trip.homeCurrency : currency }
    private var orderedSplitParticipants: [Participant] { trip.sortedParticipants.filter { splitIDs.contains($0.id) } }

    private var splitEntries: [SplitEntry] {
        orderedSplitParticipants.map { participant in
            SplitEntry(participantID: participant.id, value: DecimalInput.parse(splitValues[participant.id] ?? "") ?? .zero)
        }
    }

    private var effectiveSplitMethod: SplitMethod { splitIDs.count > 1 ? splitMethod : .equal }

    private var splitError: String? {
        guard let amount, amount > 0 else { return nil }
        switch Splitter.validate(method: effectiveSplitMethod, total: amount, entries: splitEntries) {
        case .none: return nil
        case .noParticipants: return "Choose at least one person to share this expense."
        case .nonPositiveTotal: return nil
        case .negativeValue: return "Amounts can't be negative."
        case .exactSumMismatch(let expected, let actual):
            let remaining = expected - actual
            return remaining > 0
                ? "\(Format.money(remaining, expenseCurrency)) left to assign."
                : "\(Format.money(-remaining, expenseCurrency)) over the total."
        case .percentSumMismatch(let actual): return "Percentages add up to \(Format.number(actual))%, not 100%."
        case .zeroWeights: return "Give at least one person a share."
        }
    }

    private var draft: ExpenseInput? {
        guard let amount, amount > 0 else { return nil }
        return ExpenseInput(
            id: expense?.id ?? draftID,
            date: date,
            createdAt: expense?.createdAt ?? .now,
            method: method,
            amount: amount,
            currency: expenseCurrency,
            payerID: payerID,
            splitMethod: effectiveSplitMethod,
            splitEntries: splitEntries,
            manualRate: manualRate
        )
    }

    private var cashPreview: CashConversion? {
        guard method == .cash, let draft else { return nil }
        return TripCalculator.previewCash(draft, in: trip.ledgerInput())
    }

    private var canSave: Bool {
        guard let amount, amount > 0, !expenseCurrency.isEmpty, splitError == nil else { return false }
        if let manualRate, manualRate <= 0 { return false }
        return true
    }

    // MARK: Body

    var body: some View {
        NavigationStack {
            Form {
                amountSection
                if method == .cash { cashConversionSection }
                detailsSection
                splitSection
                if expense != nil {
                    Section {
                        Button("Delete expense", role: .destructive) { isConfirmingDelete = true }
                    }
                }
            }
            .navigationTitle(expense == nil ? "New expense" : "Edit expense")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", action: save).disabled(!canSave)
                }
            }
            .confirmationDialog("Delete this expense?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    if let expense { context.delete(expense) }
                    dismiss()
                }
            }
            .onAppear(perform: load)
            .onChange(of: payerID) { oldValue, newValue in
                // Keep a personal expense personal when the payer changes.
                if splitIDs == [oldValue] { splitIDs = [newValue] }
            }
        }
    }

    private var amountSection: some View {
        Section {
            Picker("Paid with", selection: $method) {
                ForEach(PaymentMethod.allCases, id: \.self) { method in
                    Label(method.title, systemImage: method.symbol).tag(method)
                }
            }
            .pickerStyle(.segmented)

            HStack {
                Text(expenseCurrency.isEmpty ? "—" : expenseCurrency)
                    .font(.title3.weight(.semibold))
                    .foregroundStyle(.secondary)
                TextField("0", text: $amountText)
                    .keyboardType(.decimalPad)
                    .font(.system(.title, design: .rounded, weight: .semibold))
                    .monospacedDigit()
                    .focused($amountFocused)
                    .accessibilityLabel("Amount in \(expenseCurrency)")
            }

            if method == .cash {
                Picker("Currency", selection: $currency) {
                    ForEach(cashCurrencyOptions, id: \.self) { code in
                        Text("\(code) · \(Format.currencyName(code))").tag(code)
                    }
                }
                NavigationLink("Other currency") {
                    CurrencyPickerView(title: "Cash currency", selection: $currency)
                }
            } else {
                HStack {
                    TextField("Bill amount (optional)", text: $billAmountText)
                        .keyboardType(.decimalPad)
                    if let local = billCurrencyDefault {
                        Text(local).foregroundStyle(.secondary)
                    }
                }
            }
        } footer: {
            Text(method == .card
                ? "Enter what your card was charged in \(trip.homeCurrency). The bill amount is for reference only."
                : "Cash is converted at the rate of the withdrawal it came from.")
        }
    }

    @ViewBuilder
    private var cashConversionSection: some View {
        Section("Cost in \(trip.homeCurrency)") {
            if let preview = cashPreview {
                LabeledContent("Cost") {
                    Text(Format.money(preview.homeAmount, trip.homeCurrency))
                        .monospacedDigit()
                        .foregroundStyle(preview.homeAmount == nil ? .orange : .primary)
                }
                if let amount, let rate = preview.effectiveRate(foreignAmount: amount) {
                    LabeledContent("Rate", value: Format.rate(rate, foreign: currency, home: trip.homeCurrency))
                }
                if let message = qualityMessage(preview) {
                    Text(message).font(.footnote).foregroundStyle(.secondary)
                }
                if preview.quality == .needsRate || preview.quality == .manual || !manualRateText.isEmpty {
                    HStack {
                        Text("1 \(currency) =")
                        TextField("Rate", text: $manualRateText)
                            .keyboardType(.decimalPad)
                            .multilineTextAlignment(.trailing)
                        Text(trip.homeCurrency).foregroundStyle(.secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Manual rate, \(trip.homeCurrency) per \(currency)")
                }
            } else {
                Text("Enter an amount to see the cost.").foregroundStyle(.secondary)
            }
        }
    }

    private var detailsSection: some View {
        Section {
            TextField("What was it?", text: $title)
            Picker("Category", selection: $category) {
                ForEach(ExpenseCategory.allCases) { category in
                    Label(category.title, systemImage: category.symbol).tag(category)
                }
            }
            DatePicker("Date", selection: $date)
            Picker("Paid by", selection: $payerID) {
                ForEach(trip.sortedParticipants) { participant in
                    Text(participant.isMe ? "\(participant.name) (you)" : participant.name).tag(participant.id)
                }
            }
            TextField("Note", text: $note, axis: .vertical)
        }
    }

    @ViewBuilder
    private var splitSection: some View {
        Section {
            ForEach(trip.sortedParticipants) { participant in
                let included = splitIDs.contains(participant.id)
                Button {
                    if included { splitIDs.remove(participant.id) } else { splitIDs.insert(participant.id) }
                } label: {
                    HStack {
                        Image(systemName: included ? "checkmark.circle.fill" : "circle")
                            .foregroundStyle(included ? AnyShapeStyle(.tint) : AnyShapeStyle(.secondary))
                            .accessibilityHidden(true)
                        Text(participant.isMe ? "\(participant.name) (you)" : participant.name)
                        Spacer()
                        if included, splitIDs.count > 1, effectiveSplitMethod != .equal {
                            TextField(splitPlaceholder, text: binding(for: participant.id))
                                .keyboardType(.decimalPad)
                                .multilineTextAlignment(.trailing)
                                .frame(maxWidth: 110)
                                .accessibilityLabel("\(splitPlaceholder) for \(participant.name)")
                        } else if included, let share = previewShares[participant.id] {
                            Text(Format.money(share, trip.homeCurrency))
                                .monospacedDigit()
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .tint(.primary)
                .accessibilityAddTraits(included ? .isSelected : [])
            }

            if splitIDs.count > 1 {
                Picker("Split", selection: $splitMethod) {
                    ForEach(SplitMethod.allCases, id: \.self) { Text($0.title).tag($0) }
                }
            }
        } header: {
            Text("Shared by")
        } footer: {
            if let splitError {
                Label(splitError, systemImage: "exclamationmark.circle")
                    .foregroundStyle(.red)
            } else if splitIDs.count == 1, splitIDs.contains(payerID) {
                Text("A personal expense. Select more people to split it.")
            }
        }
    }

    // MARK: Helpers

    private var cashCurrencyOptions: [String] {
        var options = trip.localCurrencies
        if !currency.isEmpty, !options.contains(currency) { options.append(currency) }
        return options
    }

    private var billCurrencyDefault: String? {
        expense?.billCurrency ?? trip.localCurrencies.first
    }

    private var splitPlaceholder: String {
        switch splitMethod {
        case .equal: ""
        case .exact: expenseCurrency
        case .shares: "Shares"
        case .percent: "%"
        }
    }

    /// Home-currency shares for display, when the split is valid.
    private var previewShares: [UUID: Decimal] {
        guard splitError == nil, let draft else { return [:] }
        let home: Decimal? = method == .card ? draft.amount : cashPreview?.homeAmount
        guard let home else { return [:] }
        return Splitter.allocate(homeAmount: home, method: effectiveSplitMethod, entries: splitEntries)
    }

    private func binding(for id: UUID) -> Binding<String> {
        Binding(get: { splitValues[id] ?? "" }, set: { splitValues[id] = $0 })
    }

    private func qualityMessage(_ preview: CashConversion) -> String? {
        switch preview.quality {
        case .exact:
            return preview.allocations.count > 1 ? "Drawn from \(preview.allocations.count) withdrawals." : nil
        case .estimated:
            if payerID != trip.me?.id { return "Paid by someone else, so priced at your average withdrawal rate." }
            return "More cash than you've withdrawn in \(currency). The rest uses your latest rate."
        case .manual:
            return "Using your manual rate."
        case .needsRate:
            return "No \(currency) withdrawal yet. Add a cash top-up, or enter the rate."
        }
    }

    private func load() {
        guard !didLoad else { return }
        didLoad = true
        let meID = trip.me?.id ?? trip.sortedParticipants.first?.id ?? UUID()

        if let expense {
            title = expense.title
            category = expense.category
            date = expense.date
            method = expense.method
            amountText = DecimalInput.string(expense.amount)
            currency = expense.method == .cash ? expense.currency : (trip.lastCurrency ?? trip.localCurrencies.first ?? "")
            billAmountText = DecimalInput.string(expense.billAmount)
            manualRateText = DecimalInput.string(expense.manualRate)
            note = expense.note
            payerID = expense.payerID
            splitMethod = expense.splitMethod
            splitIDs = Set(expense.splitEntries.map(\.participantID))
            if splitIDs.isEmpty { splitIDs = [expense.payerID] }
            for entry in expense.splitEntries where expense.splitMethod != .equal {
                splitValues[entry.participantID] = DecimalInput.string(entry.value)
            }
        } else {
            method = trip.lastMethodRaw.flatMap(PaymentMethod.init(rawValue:)) ?? (trip.localCurrencies.isEmpty ? .card : .cash)
            currency = trip.lastCurrency ?? trip.localCurrencies.first ?? ""
            payerID = meID
            splitIDs = [meID]
            amountFocused = true
        }
    }

    private func save() {
        guard let amount, canSave else { return }
        let entries = splitEntries
        let method = self.method
        let target: Expense
        if let expense {
            target = expense
        } else {
            target = Expense(
                title: "", category: category, date: date, method: method, amount: amount,
                currency: expenseCurrency, payerID: payerID, splitMethod: effectiveSplitMethod, splitEntries: entries
            )
            target.id = draftID
            target.trip = trip
            context.insert(target)
        }

        target.title = title.trimmingCharacters(in: .whitespaces)
        target.category = category
        target.date = date
        target.method = method
        target.amount = amount
        target.currency = expenseCurrency
        target.payerID = payerID
        target.splitMethod = effectiveSplitMethod
        target.splitEntries = entries
        target.note = note
        if method == .card {
            let bill = DecimalInput.parse(billAmountText)
            target.billAmount = bill
            target.billCurrency = bill == nil ? nil : billCurrencyDefault
            target.manualRate = nil
        } else {
            target.billAmount = nil
            target.billCurrency = nil
            target.manualRate = manualRate
            trip.lastCurrency = currency
        }
        trip.lastMethodRaw = method.rawValue
        dismiss()
    }
}
