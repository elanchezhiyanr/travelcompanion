import SwiftData
import SwiftUI
import TravelCore

struct PassDetailView: View {
    @Bindable var record: BoardingPassRecord

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var legIndex = 0
    @State private var isPresentingAtGate = false
    @State private var isEditing = false
    @State private var isConfirmingDelete = false
    @State private var copiedLabel: String?

    var body: some View {
        if let pass = record.decoded {
            let leg = pass.legs[min(legIndex, pass.legs.count - 1)]
            let display = LegDisplay(leg: leg, date: record.date(of: leg))
            List {
                hero(pass: pass, display: display)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)

                if pass.legs.count > 1 {
                    Picker("Flight", selection: $legIndex) {
                        ForEach(pass.legs.indices, id: \.self) { index in
                            Text("\(pass.legs[index].fromAirport)–\(pass.legs[index].toAirport)").tag(index)
                        }
                    }
                    .pickerStyle(.segmented)
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }

                securitySection(leg)
                flightSection(display)
                passengerSection(pass, leg: leg)
                bookingSection(pass, leg: leg)
                baggageSection(pass, leg: leg)
                yourDetailsSection
                barcodeDataSection(pass, leg: leg)

                Section {
                    Button("Delete boarding pass", role: .destructive) { isConfirmingDelete = true }
                }
            }
            .listSectionSpacing(.compact)
            .navigationTitle(leg.flightDesignator)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        ShareLink(item: summary(pass), subject: Text("Boarding pass \(leg.flightDesignator)")) {
                            Label("Share details", systemImage: "text.alignleft")
                        }
                        if let image = BarcodeRenderer.image(for: record.raw, format: record.format) {
                            ShareLink(
                                item: Image(uiImage: image),
                                preview: SharePreview("Boarding pass barcode", image: Image(uiImage: image))
                            ) {
                                Label("Share barcode image", systemImage: "barcode")
                            }
                        }
                    } label: {
                        Label("Share", systemImage: "square.and.arrow.up")
                    }
                }
                ToolbarItem(placement: .secondaryAction) {
                    Button("Edit details", systemImage: "pencil") { isEditing = true }
                }
            }
            .fullScreenCover(isPresented: $isPresentingAtGate) {
                GatePresentationView(record: record, legIndex: legIndex)
            }
            .sheet(isPresented: $isEditing) { PassEditorView(record: record) }
            .confirmationDialog("Delete this boarding pass?", isPresented: $isConfirmingDelete, titleVisibility: .visible) {
                Button("Delete", role: .destructive) {
                    context.delete(record)
                    dismiss()
                }
            } message: {
                Text("A copy you added to Apple Wallet stays in Wallet. Remove it there if you no longer need it.")
            }
            .sensoryFeedback(.success, trigger: copiedLabel)
        } else {
            ContentUnavailableView("This pass couldn't be read", systemImage: "exclamationmark.triangle")
        }
    }

    // MARK: Hero

    private func hero(pass: BoardingPassData, display: LegDisplay) -> some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(display.airlineName).font(.headline)
                    Text(display.dateText).font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                if display.leg.isSelectee { SelecteeBadge() }
            }

            RouteView(display: display, size: .hero)

            Grid(alignment: .leading, horizontalSpacing: 12, verticalSpacing: 12) {
                GridRow {
                    PassField(label: "Seat", value: display.seat)
                    PassField(label: "Class", value: display.cabin ?? "—")
                    PassField(label: "Seq.", value: display.leg.checkInSequence.isEmpty ? "—" : display.leg.checkInSequence)
                }
                GridRow {
                    PassField(label: "Departs", value: record.departureTime.map { $0.formatted(date: .omitted, time: .shortened) } ?? "—")
                    PassField(label: "Boards", value: record.boardingTime.map { $0.formatted(date: .omitted, time: .shortened) } ?? "—")
                    PassField(label: "Gate", value: record.gate.isEmpty ? "—" : record.gate)
                }
            }

            if let departure = record.departureTime, departure > .now {
                Label {
                    Text("Departs ") + Text(departure, style: .relative)
                } icon: {
                    Image(systemName: "clock")
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(.tint)
            }

            Divider().overlay(alignment: .center) {
                HStack {
                    Circle().fill(Color(.systemGroupedBackground)).frame(width: 18, height: 18).offset(x: -25)
                    Spacer()
                    Circle().fill(Color(.systemGroupedBackground)).frame(width: 18, height: 18).offset(x: 25)
                }
                .accessibilityHidden(true)
            }

            VStack(spacing: 12) {
                Button { isPresentingAtGate = true } label: {
                    BarcodeView(message: record.raw, format: record.format)
                        .frame(maxHeight: record.format == .pdf417 || record.format == .dataMatrix ? 120 : 200)
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the barcode full screen at maximum brightness")

                Button {
                    isPresentingAtGate = true
                } label: {
                    Label("Show at gate", systemImage: "rectangle.portrait.and.arrow.forward")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)

                WalletSection(record: record, legIndex: min(legIndex, pass.legs.count - 1), legCount: pass.legs.count)

                Text(pass.name.displayName.uppercased())
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(.secondary)
            }
        }
        .padding(18)
        .background(.background.secondary, in: RoundedRectangle(cornerRadius: Theme.radius))
        .padding(.vertical, 4)
    }

    // MARK: Sections

    @ViewBuilder
    private func securitySection(_ leg: BoardingPassLeg) -> some View {
        if leg.isSelectee {
            Section {
                Label {
                    VStack(alignment: .leading, spacing: 4) {
                        Text("Additional screening (SSSS)").font(.headline)
                        Text("This pass is marked for secondary security screening. Allow extra time at security, and bring your ID and pass to the screening area.")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: "exclamationmark.shield.fill").foregroundStyle(.orange)
                }
            }
        }
    }

    private func flightSection(_ display: LegDisplay) -> some View {
        let leg = display.leg
        return Section("Flight") {
            DetailRow("Airline", display.airlineName)
            DetailRow("Flight", leg.flightDesignator)
            if let marketing = leg.marketingCarrier, marketing != leg.operatingCarrier {
                DetailRow("Sold by", ReferenceData.airline(marketing)?.name ?? marketing)
            }
            DetailRow("From", airportText(display.from, code: leg.fromAirport))
            DetailRow("To", airportText(display.to, code: leg.toAirport))
            DetailRow("Date", display.date.map(Format.flightDayLong) ?? "—")
            DetailRow("Class", display.classText)
            DetailRow("Seat", display.seat)
            DetailRow("Check-in sequence", leg.checkInSequence)
            DetailRow("Status", ReferenceData.passengerStatus(leg.passengerStatus))
            if leg.hasFastTrack { DetailRow("Fast track", "Yes") }
        }
    }

    private func passengerSection(_ pass: BoardingPassData, leg: BoardingPassLeg) -> some View {
        Section("Passenger") {
            DetailRow("Name", pass.name.displayName)
            DetailRow("Title", pass.name.title)
            DetailRow("Passenger type", pass.passengerDescription?.title)
            if let number = leg.frequentFlyerNumber {
                let airline = leg.frequentFlyerAirline.flatMap { ReferenceData.airline($0)?.name ?? $0 }
                DetailRow("Frequent flyer", [airline, number].compactMap { $0 }.joined(separator: " · "), copy: number, onCopy: copied)
            }
            if leg.idAdIndicator != nil { DetailRow("Industry discount", String(leg.idAdIndicator!)) }
        }
    }

    private func bookingSection(_ pass: BoardingPassData, leg: BoardingPassLeg) -> some View {
        Section("Booking") {
            DetailRow("Booking reference", leg.pnr, copy: leg.pnr, onCopy: copied)
            DetailRow("Ticket number", leg.ticketNumber, copy: leg.ticketNumber, onCopy: copied)
            DetailRow("E-ticket", pass.isElectronicTicket ? "Yes" : "No")
            DetailRow("Issued", record.issueDate.map(Format.flightDayLong))
            DetailRow("Issued by", pass.issuingAirline.map { ReferenceData.airline($0)?.name ?? $0 })
            DetailRow("Checked in via", pass.checkInSource?.title)
            DetailRow("Pass issued via", pass.issuanceSource?.title)
            DetailRow("Document", pass.documentType?.title)
            DetailRow("Documents check", ReferenceData.documentVerification(leg.internationalDocumentVerification))
        }
    }

    @ViewBuilder
    private func baggageSection(_ pass: BoardingPassData, leg: BoardingPassLeg) -> some View {
        let allowance = ReferenceData.baggageAllowance(leg.freeBaggageAllowance)
        if allowance != nil || !pass.baggageTags.isEmpty {
            Section("Baggage") {
                DetailRow("Allowance", allowance)
                ForEach(pass.baggageTags, id: \.self) { tag in
                    DetailRow("Bag tag", tag, copy: tag, onCopy: copied)
                }
            }
        }
    }

    private var yourDetailsSection: some View {
        Section {
            DetailRow("Departure time", record.departureTime?.formatted(date: .abbreviated, time: .shortened))
            DetailRow("Boarding time", record.boardingTime?.formatted(date: .omitted, time: .shortened))
            DetailRow("Terminal", record.terminal.isEmpty ? nil : record.terminal)
            DetailRow("Gate", record.gate.isEmpty ? nil : record.gate)
            DetailRow("Boarding group", record.boardingGroup.isEmpty ? nil : record.boardingGroup)
            DetailRow("Trip", record.trip?.name)
            if !record.note.isEmpty { DetailRow("Note", record.note) }
            Button("Edit details") { isEditing = true }
        } header: {
            Text("Your details")
        } footer: {
            Text("Times, gate and terminal aren't stored in the barcode. Add them from the airline's app or the departure board.")
        }
    }

    private func barcodeDataSection(_ pass: BoardingPassData, leg: BoardingPassLeg) -> some View {
        Section {
            DetailRow("Format", BarcodeRenderer.displayFormat(for: record.format).title)
            DetailRow("BCBP version", pass.version.map(String.init) ?? "Not stated")
            DetailRow("Airline security signature", pass.securityData == nil ? "None" : "Present")
            DetailRow("Airline data", leg.airlinePrivateData)
            DetailRow("Added from", record.source.title)
            DetailRow("Wallet file", record.originalWalletPass == nil ? nil : "Original from airline")
            VStack(alignment: .leading, spacing: 6) {
                Text("Raw data").font(.subheadline).foregroundStyle(.secondary)
                Text(record.raw)
                    .font(.footnote.monospaced())
                    .textSelection(.enabled)
            }
            Button("Copy raw data", systemImage: "doc.on.doc") {
                UIPasteboard.general.string = record.raw
                copied("Raw data")
            }
        } header: {
            Text("Barcode data")
        }
    }

    // MARK: Helpers

    private func airportText(_ airport: Airport?, code: String) -> String {
        guard let airport else { return code }
        return "\(airport.name), \(airport.city) (\(code))"
    }

    private func copied(_ label: String) {
        copiedLabel = label + UUID().uuidString
    }

    private func summary(_ pass: BoardingPassData) -> String {
        var lines = [pass.name.displayName]
        for leg in pass.legs {
            let display = LegDisplay(leg: leg, date: record.date(of: leg))
            lines.append("\(leg.flightDesignator) · \(display.airlineName)")
            lines.append("\(display.fromCity) (\(leg.fromAirport)) → \(display.toCity) (\(leg.toAirport))")
            lines.append("\(display.dateText) · Seat \(display.seat) · \(display.cabin ?? "")")
        }
        if let pnr = pass.legs.first?.pnr { lines.append("Booking \(pnr)") }
        if !record.gate.isEmpty { lines.append("Gate \(record.gate)") }
        return lines.joined(separator: "\n")
    }
}

/// A label/value row that hides itself when there is no value.
struct DetailRow: View {
    let label: String
    let value: String?
    var copy: String?
    var onCopy: ((String) -> Void)?

    init(_ label: String, _ value: String?, copy: String? = nil, onCopy: ((String) -> Void)? = nil) {
        self.label = label
        self.value = value
        self.copy = copy
        self.onCopy = onCopy
    }

    var body: some View {
        if let value, !value.isEmpty {
            LabeledContent(label) {
                HStack(spacing: 8) {
                    Text(value)
                        .multilineTextAlignment(.trailing)
                        .textSelection(.enabled)
                    if let copy {
                        Button {
                            UIPasteboard.general.string = copy
                            onCopy?(label)
                        } label: {
                            Image(systemName: "doc.on.doc")
                        }
                        .buttonStyle(.borderless)
                        .accessibilityLabel("Copy \(label)")
                    }
                }
            }
        }
    }
}
