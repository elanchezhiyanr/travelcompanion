import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI
import TravelCore
import UIKit

/// Re-creates a scannable barcode from the original barcode text.
enum BarcodeRenderer {
    /// Core Image has no Data Matrix generator; those passes are shown as PDF417, which gate readers also accept.
    static func displayFormat(for format: BarcodeFormat) -> BarcodeFormat {
        format == .dataMatrix ? .pdf417 : format
    }

    static func image(for message: String, format: BarcodeFormat, scale: CGFloat = 8) -> UIImage? {
        // BCBP is ASCII; Wallet passes declare ISO-8859-1.
        guard let data = message.data(using: .isoLatin1) ?? message.data(using: .utf8) else { return nil }

        let output: CIImage?
        switch displayFormat(for: format) {
        case .pdf417, .dataMatrix:
            let filter = CIFilter.pdf417BarcodeGenerator()
            filter.message = data
            filter.compactionMode = 2
            filter.preferredAspectRatio = 3
            output = filter.outputImage
        case .aztec:
            let filter = CIFilter.aztecCodeGenerator()
            filter.message = data
            filter.correctionLevel = 33
            output = filter.outputImage
        case .qr:
            let filter = CIFilter.qrCodeGenerator()
            filter.message = data
            filter.correctionLevel = "M"
            output = filter.outputImage
        case .code128:
            let filter = CIFilter.code128BarcodeGenerator()
            filter.message = data
            output = filter.outputImage
        }

        guard let output else { return nil }
        let scaled = output.transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        guard let cgImage = CIContext().createCGImage(scaled, from: scaled.extent) else { return nil }
        return UIImage(cgImage: cgImage)
    }
}

/// A crisp barcode on a white quiet zone, sized to its container.
struct BarcodeView: View {
    let message: String
    let format: BarcodeFormat

    var body: some View {
        Group {
            if let image = BarcodeRenderer.image(for: message, format: format) {
                Image(uiImage: image)
                    .interpolation(.none)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .accessibilityLabel("\(BarcodeRenderer.displayFormat(for: format).title) boarding pass barcode")
            } else {
                Label("Barcode unavailable", systemImage: "exclamationmark.triangle")
                    .foregroundStyle(.secondary)
            }
        }
        .padding(14)
        .background(Color.white, in: RoundedRectangle(cornerRadius: Theme.radius))
    }
}
