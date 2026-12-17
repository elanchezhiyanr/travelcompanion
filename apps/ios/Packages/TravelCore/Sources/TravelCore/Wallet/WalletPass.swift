import Foundation

/// Wallet-supported barcode formats. Wallet has no Data Matrix; those passes use PDF417.
public enum WalletBarcodeFormat: String, Codable, Hashable, Sendable {
    case pdf417 = "PKBarcodeFormatPDF417"
    case aztec = "PKBarcodeFormatAztec"
    case qr = "PKBarcodeFormatQR"
    case code128 = "PKBarcodeFormatCode128"

    public init(_ format: BarcodeFormat) {
        switch format {
        case .pdf417, .dataMatrix: self = .pdf417
        case .aztec: self = .aztec
        case .qr: self = .qr
        case .code128: self = .code128
        }
    }
}

/// Details the user added that aren't in the barcode.
public struct WalletPassDetails: Hashable, Sendable {
    public var departureTime: Date?
    public var boardingTime: Date?
    public var gate: String
    public var terminal: String
    public var boardingGroup: String

    public init(departureTime: Date? = nil, boardingTime: Date? = nil, gate: String = "", terminal: String = "", boardingGroup: String = "") {
        self.departureTime = departureTime
        self.boardingTime = boardingTime
        self.gate = gate
        self.terminal = terminal
        self.boardingGroup = boardingGroup
    }
}

/// Body of POST /v1/wallet/boarding-pass. Keep in sync with apps/api/src/request.ts.
public struct WalletPassRequest: Codable, Hashable, Sendable {
    public struct Barcode: Codable, Hashable, Sendable {
        public let message: String
        public let format: WalletBarcodeFormat
        public let altText: String?
    }

    public struct Place: Codable, Hashable, Sendable {
        public let code: String
        public let city: String
    }

    public struct Carrier: Codable, Hashable, Sendable {
        public let code: String
        public let name: String
    }

    public var version = 1
    public let serialNumber: String
    public let barcode: Barcode
    public let passengerName: String
    public let airline: Carrier
    public let flightNumber: String
    public let origin: Place
    public let destination: Place
    public let flightDate: String
    public let departureTime: String?
    public let boardingTime: String?
    public let seat: String?
    public let cabin: String?
    public let sequence: String?
    public let bookingReference: String?
    public let ticketNumber: String?
    public let frequentFlyer: String?
    public let gate: String?
    public let terminal: String?
    public let boardingGroup: String?
    public let selectee: Bool

    /// Builds the request for one leg of a pass.
    public static func make(
        pass: BoardingPassData,
        legIndex: Int,
        recordID: UUID,
        format: BarcodeFormat,
        flightDate: Date?,
        details: WalletPassDetails
    ) throws(WalletPassError) -> WalletPassRequest {
        guard pass.legs.indices.contains(legIndex) else { throw .legOutOfRange }
        guard isPrintableASCII(pass.raw), pass.raw.count <= 512 else { throw .unsupportedBarcode }
        guard let flightDate else { throw .missingFlightDate }

        let leg = pass.legs[legIndex]
        let airline = ReferenceData.airline(leg.operatingCarrier)
        let from = ReferenceData.airport(leg.fromAirport)
        let to = ReferenceData.airport(leg.toAirport)
        let frequentFlyer = leg.frequentFlyerNumber.map { number in
            [leg.frequentFlyerAirline, number].compactMap { $0 }.joined(separator: " ")
        }

        return WalletPassRequest(
            // Stable per pass and leg, so a re-signed pass replaces the one already in Wallet.
            serialNumber: "\(recordID.uuidString)-\(legIndex)",
            barcode: Barcode(message: pass.raw, format: WalletBarcodeFormat(format), altText: leg.pnr.nilIfBlank),
            passengerName: pass.name.displayName.nilIfBlank ?? pass.passengerName,
            airline: Carrier(code: leg.operatingCarrier, name: airline?.name ?? leg.operatingCarrier),
            flightNumber: leg.flightDesignator,
            origin: Place(code: leg.fromAirport, city: from?.city ?? leg.fromAirport),
            destination: Place(code: leg.toAirport, city: to?.city ?? leg.toAirport),
            flightDate: dayString(flightDate),
            departureTime: details.departureTime.map(timestamp),
            boardingTime: details.boardingTime.map(timestamp),
            seat: leg.seat.nilIfBlank,
            cabin: ReferenceData.cabin(for: leg.compartmentCode),
            sequence: leg.checkInSequence.nilIfBlank,
            bookingReference: leg.pnr.nilIfBlank,
            ticketNumber: leg.ticketNumber,
            frequentFlyer: frequentFlyer,
            gate: details.gate.nilIfBlank,
            terminal: details.terminal.nilIfBlank,
            boardingGroup: details.boardingGroup.nilIfBlank,
            selectee: leg.isSelectee
        )
    }

    public func encoded() throws -> Data {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        return try encoder.encode(self)
    }

    /// Identifies the pass content. When it differs from the key saved at the last add, Wallet has stale details.
    public var contentKey: String {
        (try? encoded()).map { String(decoding: $0, as: UTF8.self) } ?? serialNumber
    }

    static func isPrintableASCII(_ text: String) -> Bool {
        !text.isEmpty && text.unicodeScalars.allSatisfy { (0x20...0x7E).contains($0.value) }
    }

    static func dayString(_ date: Date) -> String {
        let parts = Calendar.bcbp.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    static func timestamp(_ date: Date) -> String {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter.string(from: date)
    }
}

/// Everything that can stop a pass reaching Wallet.
public enum WalletPassError: Error, Hashable, Sendable {
    // Device
    case walletUnavailable
    case cannotAddPasses
    // Pass content
    case legOutOfRange
    case unsupportedBarcode
    case missingFlightDate
    // Build configuration
    case notConfigured
    // Network
    case offline
    case timedOut
    case unreachable
    // Service
    case unauthorized
    case rateLimited(retryAfter: Int?)
    case invalidRequest(field: String?)
    case serviceUnavailable
    case serverError(status: Int)
    // Response
    case invalidResponse
    case invalidPass

    /// Whether trying again unchanged can succeed.
    public var isRetryable: Bool {
        switch self {
        case .offline, .timedOut, .unreachable, .rateLimited, .serviceUnavailable, .serverError, .invalidResponse: true
        default: false
        }
    }
}

/// Interprets the signing service's HTTP response.
public enum WalletSigningResponse {
    static let maxPassBytes = 5 * 1024 * 1024

    public static func interpret(status: Int, contentType: String?, retryAfterHeader: String?, body: Data) -> Result<Data, WalletPassError> {
        switch status {
        case 200:
            guard contentType?.lowercased().hasPrefix("application/vnd.apple.pkpass") == true,
                  !body.isEmpty, body.count <= maxPassBytes,
                  body.starts(with: [0x50, 0x4B]) // ZIP
            else { return .failure(.invalidResponse) }
            return .success(body)
        case 401, 403:
            return .failure(.unauthorized)
        case 400, 413, 415, 422:
            return .failure(.invalidRequest(field: errorBody(body)?.field))
        case 429:
            let retry = retryAfterHeader.flatMap { Int($0.trimmingCharacters(in: .whitespaces)) } ?? errorBody(body)?.retryAfter
            return .failure(.rateLimited(retryAfter: retry))
        case 503:
            return .failure(.serviceUnavailable)
        default:
            return .failure(.serverError(status: status))
        }
    }

    public static func error(for urlError: URLError) -> WalletPassError {
        switch urlError.code {
        case .notConnectedToInternet, .networkConnectionLost, .dataNotAllowed, .internationalRoamingOff:
            return .offline
        case .timedOut:
            return .timedOut
        default:
            return .unreachable
        }
    }

    private struct ErrorBody: Decodable {
        let error: String?
        let field: String?
        let retryAfter: Int?
    }

    private static func errorBody(_ data: Data) -> ErrorBody? {
        try? JSONDecoder().decode(ErrorBody.self, from: data)
    }
}

private extension String {
    var nilIfBlank: String? {
        let trimmed = trimmingCharacters(in: .whitespaces)
        return trimmed.isEmpty ? nil : trimmed
    }
}
