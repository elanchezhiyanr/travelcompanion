import Foundation
import PDFKit
import SwiftData
import TravelCore
import UIKit
import UniformTypeIdentifiers
import Vision

/// A barcode found in any source, before it is decoded.
struct ScannedCode: Hashable, Sendable {
    let payload: String
    let format: BarcodeFormat
    /// Extra details from a Wallet pass, keyed by the pass's field labels.
    var walletFields: [String: String] = [:]
    var walletRelevantDate: Date?
}

enum PassImportError: LocalizedError {
    case noBarcode
    case notABoardingPass
    case unreadableFile

    var errorDescription: String? {
        switch self {
        case .noBarcode: "No barcode was found. Try a sharper image, or crop to the boarding pass."
        case .notABoardingPass: "That barcode isn't an airline boarding pass."
        case .unreadableFile: "That file couldn't be opened."
        }
    }
}

struct PassImportResult {
    var added: [BoardingPassRecord] = []
    var duplicates = 0
    var rejected = 0

    var summary: String {
        var parts: [String] = []
        if !added.isEmpty { parts.append(added.count == 1 ? "1 pass added" : "\(added.count) passes added") }
        if duplicates > 0 { parts.append(duplicates == 1 ? "1 already saved" : "\(duplicates) already saved") }
        if rejected > 0 { parts.append(rejected == 1 ? "1 code wasn't a boarding pass" : "\(rejected) codes weren't boarding passes") }
        return parts.isEmpty ? "Nothing to add." : parts.joined(separator: " · ")
    }
}

enum PassImporter {
    static let symbologies: [BarcodeSymbology] = [.pdf417, .aztec, .qr, .dataMatrix, .code128]
    static let fileTypes: [UTType] = [.pdf, .image, UTType(filenameExtension: "pkpass") ?? .data]

    // MARK: Detection

    static func codes(in image: UIImage) async throws -> [ScannedCode] {
        guard let cgImage = image.cgImage ?? CIContext().createCGImage(CIImage(image: image) ?? CIImage(), from: CIImage(image: image)?.extent ?? .zero) else {
            throw PassImportError.noBarcode
        }
        var request = DetectBarcodesRequest()
        request.symbologies = symbologies
        let observations = try await request.perform(on: cgImage, orientation: image.cgOrientation)
        return observations.compactMap { observation in
            guard let payload = observation.payloadString, !payload.isEmpty else { return nil }
            return ScannedCode(payload: payload, format: BarcodeFormat(observation.symbology))
        }
    }

    static func codes(inPDF data: Data) async throws -> [ScannedCode] {
        guard let document = PDFDocument(data: data) else { throw PassImportError.unreadableFile }
        var found: [ScannedCode] = []
        for index in 0..<min(document.pageCount, 10) {
            guard let page = document.page(at: index) else { continue }
            let bounds = page.bounds(for: .mediaBox)
            let scale = 2_400 / max(bounds.width, 1)
            let image = page.thumbnail(of: CGSize(width: bounds.width * scale, height: bounds.height * scale), for: .mediaBox)
            found += (try? await codes(in: image)) ?? []
        }
        return found
    }

    static func codes(inFile url: URL) async throws -> [ScannedCode] {
        let accessing = url.startAccessingSecurityScopedResource()
        defer { if accessing { url.stopAccessingSecurityScopedResource() } }
        guard let data = try? Data(contentsOf: url) else { throw PassImportError.unreadableFile }

        let type = UTType(filenameExtension: url.pathExtension)
        if url.pathExtension.lowercased() == "pkpass" {
            let pass = try PKPassReader.read(data)
            return [ScannedCode(payload: pass.message, format: pass.format, walletFields: pass.fields, walletRelevantDate: pass.relevantDate)]
        }
        if type?.conforms(to: .pdf) == true {
            return try await codes(inPDF: data)
        }
        guard let image = UIImage(data: data) else { throw PassImportError.unreadableFile }
        return try await codes(in: image)
    }

    @MainActor
    static func codesFromClipboard() async throws -> [ScannedCode] {
        let pasteboard = UIPasteboard.general
        if let text = pasteboard.string?.trimmingCharacters(in: .newlines), !text.isEmpty {
            return [ScannedCode(payload: text, format: .pdf417)]
        }
        if let image = pasteboard.image {
            return try await codes(in: image)
        }
        throw PassImportError.noBarcode
    }

    // MARK: Saving

    /// Decodes and saves boarding passes, skipping duplicates and non-BCBP codes.
    @MainActor
    static func save(_ codes: [ScannedCode], source: PassSource, trip: Trip? = nil, in context: ModelContext) -> PassImportResult {
        var result = PassImportResult()
        let existing = Set(((try? context.fetch(FetchDescriptor<BoardingPassRecord>())) ?? []).map(\.raw))
        var seen = existing

        for code in codes {
            guard let decoded = try? BCBPParser.parse(code.payload) else {
                result.rejected += 1
                continue
            }
            guard !seen.contains(decoded.raw) else {
                result.duplicates += 1
                continue
            }
            seen.insert(decoded.raw)

            let issueDate = decoded.issueDateRaw.flatMap { BCBPDate.issueDate($0) }
            let flightDate = decoded.legs.first?.flightDate(issueDate: issueDate)
            let record = BoardingPassRecord(raw: decoded.raw, format: code.format, source: source, flightDate: flightDate)
            applyWalletFields(code, to: record)
            record.trip = trip
            context.insert(record)
            result.added.append(record)
        }
        return result
    }

    private static func applyWalletFields(_ code: ScannedCode, to record: BoardingPassRecord) {
        record.departureTime = code.walletRelevantDate
        for (label, value) in code.walletFields {
            let key = label.lowercased()
            if key.contains("gate") { record.gate = value }
            else if key.contains("terminal") { record.terminal = value }
            else if key.contains("group") || key.contains("zone") { record.boardingGroup = value }
        }
    }
}

extension BarcodeFormat {
    init(_ symbology: BarcodeSymbology) {
        switch symbology {
        case .aztec: self = .aztec
        case .qr, .microQR: self = .qr
        case .dataMatrix: self = .dataMatrix
        case .code128: self = .code128
        default: self = .pdf417
        }
    }
}

extension UIImage {
    var cgOrientation: CGImagePropertyOrientation {
        switch imageOrientation {
        case .up: .up
        case .down: .down
        case .left: .left
        case .right: .right
        case .upMirrored: .upMirrored
        case .downMirrored: .downMirrored
        case .leftMirrored: .leftMirrored
        case .rightMirrored: .rightMirrored
        @unknown default: .up
        }
    }
}
