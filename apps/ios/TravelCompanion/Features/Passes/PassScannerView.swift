import SwiftUI
import TravelCore
import Vision
import VisionKit

/// Full-screen camera scanner. Keeps scanning so several passes (a family, or a connection) can be added in one go.
struct PassScannerView: View {
    let onFinish: ([ScannedCode]) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var found: [ScannedCode] = []
    @State private var lastMessage: String?

    private var scannerAvailable: Bool {
        DataScannerViewController.isSupported && DataScannerViewController.isAvailable
    }

    var body: some View {
        NavigationStack {
            ZStack(alignment: .bottom) {
                if scannerAvailable {
                    DataScannerRepresentable { code in add(code) }
                        .ignoresSafeArea()
                    ScanFrame()
                        .allowsHitTesting(false)
                } else {
                    ContentUnavailableView {
                        Label("Camera unavailable", systemImage: "camera.fill")
                    } description: {
                        Text("Allow camera access in Settings, or import the pass from Photos or Files instead.")
                    }
                }

                VStack(spacing: 10) {
                    if let lastMessage {
                        Text(lastMessage)
                            .font(.subheadline.weight(.medium))
                            .padding(.horizontal, 14)
                            .padding(.vertical, 8)
                            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Theme.radius))
                            .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                    Button {
                        onFinish(found)
                        dismiss()
                    } label: {
                        Text(found.isEmpty ? "Point at the barcode on your pass" : "Add \(found.count) \(found.count == 1 ? "pass" : "passes")")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(found.isEmpty)
                }
                .padding()
                .animation(.snappy, value: lastMessage)
            }
            .navigationTitle("Scan boarding pass")
            .navigationBarTitleDisplayMode(.inline)
            .toolbarBackground(.visible, for: .navigationBar)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .sensoryFeedback(.success, trigger: found.count)
        }
    }

    private func add(_ code: ScannedCode) {
        guard !found.contains(where: { $0.payload == code.payload }) else { return }
        guard let pass = try? BCBPParser.parse(code.payload) else {
            lastMessage = "That barcode isn't a boarding pass"
            return
        }
        found.append(code)
        let leg = pass.legs.first
        lastMessage = [pass.name.displayName, leg.map { "\($0.fromAirport) → \($0.toAirport)" }]
            .compactMap { $0 }
            .joined(separator: " · ")
    }
}

private struct ScanFrame: View {
    var body: some View {
        RoundedRectangle(cornerRadius: Theme.radius)
            .strokeBorder(.white.opacity(0.9), lineWidth: 2)
            .frame(width: 300, height: 200)
            .shadow(color: .black.opacity(0.3), radius: 8)
            .accessibilityHidden(true)
    }
}

private struct DataScannerRepresentable: UIViewControllerRepresentable {
    let onCode: (ScannedCode) -> Void

    func makeUIViewController(context: Context) -> DataScannerViewController {
        let symbologies = PassImporter.symbologies.map { $0.visionKitSymbology }
        let controller = DataScannerViewController(
            recognizedDataTypes: [.barcode(symbologies: symbologies)],
            qualityLevel: .accurate,
            recognizesMultipleItems: true,
            isHighFrameRateTrackingEnabled: false,
            isGuidanceEnabled: true,
            isHighlightingEnabled: true
        )
        controller.delegate = context.coordinator
        try? controller.startScanning()
        return controller
    }

    func updateUIViewController(_ controller: DataScannerViewController, context: Context) {}

    static func dismantleUIViewController(_ controller: DataScannerViewController, coordinator: Coordinator) {
        controller.stopScanning()
    }

    func makeCoordinator() -> Coordinator { Coordinator(onCode: onCode) }

    final class Coordinator: NSObject, DataScannerViewControllerDelegate {
        let onCode: (ScannedCode) -> Void

        init(onCode: @escaping (ScannedCode) -> Void) { self.onCode = onCode }

        func dataScanner(_ dataScanner: DataScannerViewController, didAdd addedItems: [RecognizedItem], allItems: [RecognizedItem]) {
            for item in addedItems {
                guard case .barcode(let barcode) = item, let payload = barcode.payloadStringValue, !payload.isEmpty else { continue }
                onCode(ScannedCode(payload: payload, format: BarcodeFormat(barcode.observation.symbology)))
            }
        }
    }
}

private extension BarcodeSymbology {
    /// VisionKit takes the legacy `VNBarcodeSymbology` values.
    var visionKitSymbology: VNBarcodeSymbology {
        switch self {
        case .aztec: .aztec
        case .qr: .qr
        case .dataMatrix: .dataMatrix
        case .code128: .code128
        default: .pdf417
        }
    }
}

extension BarcodeFormat {
    init(_ symbology: VNBarcodeSymbology) {
        switch symbology {
        case .aztec: self = .aztec
        case .qr, .microQR: self = .qr
        case .dataMatrix: self = .dataMatrix
        case .code128: self = .code128
        default: self = .pdf417
        }
    }
}
