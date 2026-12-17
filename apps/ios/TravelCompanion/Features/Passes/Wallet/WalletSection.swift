import PassKit
import SwiftUI
import TravelCore

/// The Wallet controls under the barcode on a pass: add, open, update, and their error states.
struct WalletSection: View {
    let record: BoardingPassRecord
    let legIndex: Int
    let legCount: Int

    @State private var wallet = WalletService()
    @State private var isConfirmingPastFlight = false
    @Environment(\.scenePhase) private var scenePhase

    var body: some View {
        VStack(spacing: 8) {
            switch wallet.status {
            case .unavailable:
                EmptyView()
            case .ready:
                AddPassButton { requestAdd() }
                    .frame(height: 48)
                    .accessibilityHint(legCount > 1 ? "Adds the \(legLabel) flight" : "")
                if legCount > 1 {
                    Text("Adds \(legLabel)").font(.caption).foregroundStyle(.secondary)
                }
            case .working:
                HStack(spacing: 10) {
                    ProgressView()
                    Text("Preparing your Wallet pass…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    Spacer()
                    Button("Cancel") { wallet.cancel() }
                        .font(.subheadline)
                }
                .frame(height: 48)
            case .inWallet(let needsUpdate):
                Button {
                    if !wallet.open(record: record, legIndex: legIndex) {
                        wallet.error = .walletUnavailable
                    }
                } label: {
                    Label("Open in Wallet", systemImage: "wallet.pass")
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.bordered)
                .controlSize(.large)

                if needsUpdate {
                    Button {
                        wallet.add(record: record, legIndex: legIndex, forceSigning: true)
                    } label: {
                        Label("Update in Wallet", systemImage: "arrow.triangle.2.circlepath")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    Text("Gate, times or seat changed since you added this pass.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .onAppear { wallet.refresh(record: record, legIndex: legIndex) }
        .onChange(of: legIndex) { _, newValue in
            wallet.cancel()
            wallet.refresh(record: record, legIndex: newValue)
        }
        .onChange(of: record.gate) { wallet.refresh(record: record, legIndex: legIndex) }
        .onChange(of: record.departureTime) { wallet.refresh(record: record, legIndex: legIndex) }
        .onChange(of: record.boardingTime) { wallet.refresh(record: record, legIndex: legIndex) }
        .onChange(of: record.terminal) { wallet.refresh(record: record, legIndex: legIndex) }
        .onChange(of: record.boardingGroup) { wallet.refresh(record: record, legIndex: legIndex) }
        // The user may have removed the pass in Wallet while away.
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { wallet.refresh(record: record, legIndex: legIndex) }
        }
        .onDisappear { wallet.cancel() }
        .sheet(item: $wallet.pending, onDismiss: { wallet.finish(record: record) }) { pending in
            AddPassesSheet(pass: pending.pass)
                .ignoresSafeArea()
        }
        .confirmationDialog("This flight has already departed", isPresented: $isConfirmingPastFlight, titleVisibility: .visible) {
            Button("Add to Wallet anyway") { wallet.add(record: record, legIndex: legIndex) }
        } message: {
            Text("Wallet will show it as expired.")
        }
        .alert(
            wallet.error?.errorDescription ?? "",
            isPresented: Binding(get: { wallet.error != nil }, set: { if !$0 { wallet.error = nil } }),
            presenting: wallet.error
        ) { error in
            if error.isRetryable {
                Button("Try again") { wallet.add(record: record, legIndex: legIndex) }
            }
            Button("OK", role: .cancel) {}
        } message: { error in
            Text(error.failureReason ?? "")
        }
    }

    private var legLabel: String {
        guard let leg = record.decoded?.legs[safe: legIndex] else { return "this flight" }
        return "\(leg.fromAirport)–\(leg.toAirport)"
    }

    private func requestAdd() {
        if record.isUpcoming() {
            wallet.add(record: record, legIndex: legIndex)
        } else {
            isConfirmingPastFlight = true
        }
    }
}

/// Apple's official "Add to Apple Wallet" button, as the Wallet guidelines require.
private struct AddPassButton: UIViewRepresentable {
    let action: () -> Void

    func makeUIView(context: Context) -> PKAddPassButton {
        let button = PKAddPassButton(addPassButtonStyle: .black)
        button.addTarget(context.coordinator, action: #selector(Coordinator.tapped), for: .touchUpInside)
        return button
    }

    func updateUIView(_ button: PKAddPassButton, context: Context) {
        context.coordinator.action = action
    }

    func makeCoordinator() -> Coordinator { Coordinator(action: action) }

    final class Coordinator: NSObject {
        var action: () -> Void
        init(action: @escaping () -> Void) { self.action = action }
        @objc func tapped() { action() }
    }
}

/// Apple's add-pass sheet. It shows Add, or Update when the same pass is already in Wallet.
private struct AddPassesSheet: UIViewControllerRepresentable {
    let pass: PKPass
    @Environment(\.dismiss) private var dismiss

    func makeUIViewController(context: Context) -> UIViewController {
        guard let controller = PKAddPassesViewController(pass: pass) else {
            // Can't happen after canAddPasses(), but never show a blank sheet.
            DispatchQueue.main.async { dismiss() }
            return UIViewController()
        }
        controller.delegate = context.coordinator
        return controller
    }

    func updateUIViewController(_ controller: UIViewController, context: Context) {}

    func makeCoordinator() -> Coordinator { Coordinator(dismiss: dismiss) }

    /// PassKit calls the delegate on the main thread.
    @MainActor
    final class Coordinator: NSObject, @preconcurrency PKAddPassesViewControllerDelegate {
        let dismiss: DismissAction
        init(dismiss: DismissAction) { self.dismiss = dismiss }

        func addPassesViewControllerDidFinish(_ controller: PKAddPassesViewController) {
            dismiss()
        }
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
