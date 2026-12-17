import Foundation
import SwiftData
import TravelCore

/// A saved boarding pass. The barcode text is the source of truth; everything else on the pass is decoded from it.
@Model
final class BoardingPassRecord {
    @Attribute(.unique) var id: UUID
    /// Exact barcode text. Re-encoding it reproduces a barcode the airport can scan.
    var raw: String
    var formatRaw: String
    var createdAt: Date
    /// Flight date of the first leg, resolved once at import for sorting.
    var flightDate: Date?
    /// Where the pass came from: camera, photo, file, wallet or clipboard.
    var sourceRaw: String

    // Details that are not in the barcode, entered by the user or read from a Wallet pass.
    var departureTime: Date?
    var boardingTime: Date?
    var gate: String
    var terminal: String
    var boardingGroup: String
    var note: String

    var trip: Trip?

    // Apple Wallet
    /// The signed `.pkpass` this pass was imported from, kept unchanged so it can go straight into Wallet.
    @Attribute(.externalStorage) var originalWalletPass: Data?
    /// The last pass signed by the Wallet service, used to find it in Wallet and offer updates.
    @Attribute(.externalStorage) var signedWalletPass: Data?
    /// Which leg `signedWalletPass` shows, and the content it was signed with.
    var signedWalletLeg: Int?
    var signedWalletContentKey: String?

    init(raw: String, format: BarcodeFormat, source: PassSource, flightDate: Date?) {
        self.id = UUID()
        self.raw = raw
        self.formatRaw = format.rawValue
        self.createdAt = .now
        self.flightDate = flightDate
        self.sourceRaw = source.rawValue
        self.gate = ""
        self.terminal = ""
        self.boardingGroup = ""
        self.note = ""
    }

    var format: BarcodeFormat {
        get { BarcodeFormat(rawValue: formatRaw) ?? .pdf417 }
        set { formatRaw = newValue.rawValue }
    }

    var source: PassSource { PassSource(rawValue: sourceRaw) ?? .camera }

    /// Decoded pass. Saved records were validated at import, so this only fails for corrupted data.
    var decoded: BoardingPassData? { try? BCBPParser.parse(raw) }

    /// The best known departure moment: the entered time, else the flight date.
    var sortDate: Date { departureTime ?? flightDate ?? createdAt }

    /// Upcoming until the end of the flight day (or 6 hours after an entered departure time).
    func isUpcoming(now: Date = .now) -> Bool {
        if let departureTime { return departureTime.addingTimeInterval(6 * 3_600) >= now }
        guard let flightDate else { return true }
        return flightDate.addingTimeInterval(36 * 3_600) >= now
    }

    var issueDate: Date? { decoded?.issueDateRaw.flatMap { BCBPDate.issueDate($0) } }

    func date(of leg: BoardingPassLeg) -> Date? {
        leg.flightDate(issueDate: issueDate, reference: createdAt)
    }
}

enum PassSource: String, Codable {
    case camera, photo, file, wallet, clipboard

    var title: String {
        switch self {
        case .camera: "Camera"
        case .photo: "Photo"
        case .file: "File"
        case .wallet: "Wallet pass"
        case .clipboard: "Clipboard"
        }
    }
}
