import SwiftUI
import TravelCore
import UIKit

/// What airport staff see: the barcode as large as possible on white, at full brightness, with the key fields.
struct GatePresentationView: View {
    let record: BoardingPassRecord
    let legIndex: Int

    @Environment(\.dismiss) private var dismiss
    @Environment(\.scenePhase) private var scenePhase
    @State private var brightness = BrightnessBoost()

    var body: some View {
        ZStack(alignment: .topTrailing) {
            Color.white.ignoresSafeArea()

            if let pass = record.decoded {
                let leg = pass.legs[min(legIndex, pass.legs.count - 1)]
                let display = LegDisplay(leg: leg, date: record.date(of: leg))
                VStack(spacing: 24) {
                    Spacer(minLength: 0)
                    VStack(spacing: 4) {
                        Text(pass.name.displayName.uppercased())
                            .font(.title3.weight(.bold))
                        Text("\(leg.flightDesignator) · \(display.dateText)")
                            .font(.headline)
                            .foregroundStyle(.black.opacity(0.6))
                    }

                    BarcodeView(message: record.raw, format: record.format)
                        .padding(.horizontal, 8)

                    HStack(alignment: .top) {
                        PassField(label: "From", value: leg.fromAirport)
                        Spacer()
                        PassField(label: "To", value: leg.toAirport)
                        Spacer()
                        PassField(label: "Seat", value: display.seat)
                        Spacer()
                        PassField(label: "Booking", value: leg.pnr)
                    }
                    .padding(.horizontal, 8)

                    if leg.isSelectee {
                        SelecteeBadge()
                    }
                    Spacer(minLength: 0)
                }
                .padding(24)
                .foregroundStyle(.black)
                .environment(\.colorScheme, .light)
            }

            Button {
                dismiss()
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 30))
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(.black.opacity(0.6))
                    .frame(width: 44, height: 44)
            }
            .accessibilityLabel("Close")
            .padding()
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onAppear { brightness.boost() }
        .onDisappear { brightness.restore() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .active { brightness.boost() } else { brightness.restore() }
        }
    }
}

/// Raises screen brightness and keeps the screen awake, then puts both back.
@MainActor
final class BrightnessBoost {
    private var original: CGFloat?

    private var screen: UIScreen? {
        UIApplication.shared.connectedScenes
            .compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive }?
            .screen
    }

    func boost() {
        guard let screen else { return }
        if original == nil { original = screen.brightness }
        screen.brightness = 1
        UIApplication.shared.isIdleTimerDisabled = true
    }

    func restore() {
        if let original, let screen { screen.brightness = original }
        original = nil
        UIApplication.shared.isIdleTimerDisabled = false
    }
}
