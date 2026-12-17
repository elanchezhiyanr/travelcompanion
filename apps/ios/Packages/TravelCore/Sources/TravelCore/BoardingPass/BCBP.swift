import Foundation

/// A decoded IATA Bar Coded Boarding Pass (Resolution 792, format "M").
public struct BoardingPassData: Hashable, Sendable {
    /// The exact text read from the barcode. Re-encoding this reproduces the original barcode.
    public let raw: String
    public let formatCode: Character
    public let passengerName: String
    /// "E" when the ticket is an e-ticket.
    public let electronicTicketIndicator: Character?
    public let version: Int?
    public let passengerDescription: PassengerDescription?
    public let checkInSource: CheckInSource?
    public let issuanceSource: CheckInSource?
    /// Year digit + Julian day, e.g. "6350".
    public let issueDateRaw: String?
    public let documentType: DocumentType?
    public let issuingAirline: String?
    public let baggageTags: [String]
    public let legs: [BoardingPassLeg]
    public let securityDataType: Character?
    public let securityData: String?

    /// Parsed passenger name parts ("SMITH/JOHN MR" → last "SMITH", first "JOHN", title "MR").
    public var name: PassengerName { PassengerName(raw: passengerName) }

    public var isElectronicTicket: Bool { electronicTicketIndicator == "E" }
}

public struct BoardingPassLeg: Hashable, Sendable {
    public let pnr: String
    public let fromAirport: String
    public let toAirport: String
    public let operatingCarrier: String
    /// Flight number without leading zeros, plus any operational suffix ("0123A" → "123A").
    public let flightNumber: String
    /// Day of the year, 1–366.
    public let julianDate: Int?
    public let compartmentCode: Character?
    /// Seat with leading zeros removed ("012A" → "12A"). Empty for no seat.
    public let seat: String
    public let checkInSequence: String
    public let passengerStatus: Character?

    // Conditional, repeated per leg (version 2+)
    public let airlineNumericCode: String?
    public let documentSerialNumber: String?
    public let selecteeIndicator: Character?
    public let internationalDocumentVerification: Character?
    public let marketingCarrier: String?
    public let frequentFlyerAirline: String?
    public let frequentFlyerNumber: String?
    public let idAdIndicator: Character?
    public let freeBaggageAllowance: String?
    public let fastTrack: Character?
    public let airlinePrivateData: String?

    /// "AI 302"
    public var flightDesignator: String { "\(operatingCarrier) \(flightNumber)" }

    /// The 13-digit ticket number, when both parts are present.
    public var ticketNumber: String? {
        guard let code = airlineNumericCode, let serial = documentSerialNumber, !code.isEmpty, !serial.isEmpty else { return nil }
        return code + serial
    }

    /// True when the pass is marked for secondary security screening ("SSSS").
    public var isSelectee: Bool { selecteeIndicator == "1" }

    public var selecteeDescription: String? {
        switch selecteeIndicator {
        case "0": "Not selected for additional screening"
        case "1": "Selected for additional screening (SSSS)"
        case "3": "Known traveller"
        default: nil
        }
    }

    public var hasFastTrack: Bool { fastTrack == "Y" }

    /// Resolves the flight date. BCBP stores only the day of the year, so the year is inferred:
    /// from the issue date when present, otherwise the year that puts the flight closest to `reference`.
    public func flightDate(issueDate: Date? = nil, reference: Date = .now, calendar: Calendar = .bcbp) -> Date? {
        guard let julianDate else { return nil }
        if let issueDate {
            let issueYear = calendar.component(.year, from: issueDate)
            for year in [issueYear, issueYear + 1] {
                if let date = BCBPDate.date(year: year, dayOfYear: julianDate, calendar: calendar),
                   date >= calendar.startOfDay(for: issueDate) {
                    return date
                }
            }
        }
        let year = calendar.component(.year, from: reference)
        let candidates = [year - 1, year, year + 1].compactMap { BCBPDate.date(year: $0, dayOfYear: julianDate, calendar: calendar) }
        return candidates.min { abs($0.timeIntervalSince(reference)) < abs($1.timeIntervalSince(reference)) }
    }
}

public struct PassengerName: Hashable, Sendable {
    public let lastName: String
    public let firstName: String
    public let title: String?

    static let titles: Set<String> = ["MR", "MRS", "MS", "MISS", "MSTR", "DR", "PROF", "CHD", "INF", "REV", "SIR"]
    /// Titles that airlines also append without a space ("JOHNMR"). Others are only stripped after a space,
    /// so names like "WILLIAMS" or "ALEXANDR" are left alone.
    static let unspacedTitles: Set<String> = ["MRS", "MR", "MSTR", "MISS"]

    public init(raw: String) {
        let trimmed = raw.trimmingCharacters(in: .whitespaces)
        let parts = trimmed.split(separator: "/", maxSplits: 1).map(String.init)
        lastName = parts.first?.trimmingCharacters(in: .whitespaces) ?? trimmed
        var first = parts.count > 1 ? parts[1].trimmingCharacters(in: .whitespaces) : ""
        var detectedTitle: String?
        // Titles are appended to the first name, with or without a space ("JOHNMR", "JOHN MR").
        for candidate in Self.titles.sorted(by: { $0.count > $1.count }) {
            if first.hasSuffix(" " + candidate) {
                detectedTitle = candidate
                first = String(first.dropLast(candidate.count + 1))
                break
            }
            if Self.unspacedTitles.contains(candidate), first.count > candidate.count + 1, first.hasSuffix(candidate) {
                detectedTitle = candidate
                first = String(first.dropLast(candidate.count))
                break
            }
        }
        firstName = first.trimmingCharacters(in: .whitespaces)
        title = detectedTitle
    }

    /// "John Smith"
    public var displayName: String {
        [firstName, lastName].filter { !$0.isEmpty }.map { $0.capitalized }.joined(separator: " ")
    }
}

public enum PassengerDescription: Character, Sendable {
    case adult = "0", male = "1", female = "2", child = "3", infant = "4", noPassenger = "5", adultWithInfant = "6", unaccompaniedMinor = "7"

    public var title: String {
        switch self {
        case .adult: "Adult"
        case .male: "Male"
        case .female: "Female"
        case .child: "Child"
        case .infant: "Infant"
        case .noPassenger: "No passenger (cabin baggage)"
        case .adultWithInfant: "Adult travelling with infant"
        case .unaccompaniedMinor: "Unaccompanied minor"
        }
    }
}

public enum CheckInSource: Character, Sendable {
    case web = "W", airportKiosk = "K", remoteKiosk = "R", mobile = "M", airportAgent = "O", townAgent = "T", thirdPartyVendor = "V"

    public var title: String {
        switch self {
        case .web: "Web"
        case .airportKiosk: "Airport kiosk"
        case .remoteKiosk: "Remote kiosk"
        case .mobile: "Mobile"
        case .airportAgent: "Airport agent"
        case .townAgent: "Town agent"
        case .thirdPartyVendor: "Third-party vendor"
        }
    }
}

public enum DocumentType: Character, Sendable {
    case boardingPass = "B", itineraryReceipt = "I"

    public var title: String { self == .boardingPass ? "Boarding pass" : "Itinerary receipt" }
}

public enum BCBPError: Error, Equatable, Sendable {
    case empty
    case unsupportedFormat(Character)
    case tooShort
    case invalidLegCount
    case invalidFieldSize
}

public enum BCBPDate {
    public static func date(year: Int, dayOfYear: Int, calendar: Calendar = .bcbp) -> Date? {
        guard (1...366).contains(dayOfYear),
              let start = calendar.date(from: DateComponents(year: year, month: 1, day: 1)),
              let date = calendar.date(byAdding: .day, value: dayOfYear - 1, to: start),
              calendar.component(.year, from: date) == year
        else { return nil }
        return date
    }

    /// Decodes "YDDD" issue dates: the last digit of the year plus the day of the year.
    /// The year is the latest year ending in that digit that is not after `reference`'s year.
    public static func issueDate(_ raw: String, reference: Date = .now, calendar: Calendar = .bcbp) -> Date? {
        guard raw.count == 4, let digit = Int(raw.prefix(1)), let day = Int(raw.suffix(3)) else { return nil }
        let referenceYear = calendar.component(.year, from: reference)
        var year = referenceYear - ((referenceYear % 10 - digit + 10) % 10)
        if year > referenceYear { year -= 10 }
        return date(year: year, dayOfYear: day, calendar: calendar)
    }
}

extension Calendar {
    /// Gregorian calendar in UTC: BCBP dates are local calendar days without a time zone.
    public static var bcbp: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        return calendar
    }
}

/// Parses IATA BCBP strings.
public enum BCBPParser {
    public static func parse(_ input: String) throws -> BoardingPassData {
        // Scanners may append a trailing newline; never trim internal spaces, they are field padding.
        let raw = input.trimmingCharacters(in: .newlines)
        guard let format = raw.first else { throw BCBPError.empty }
        guard format == "M" else { throw BCBPError.unsupportedFormat(format) }

        var reader = FieldReader(Array(raw))
        _ = reader.read(1)
        guard let legCount = Int(reader.read(1)), (1...4).contains(legCount) else { throw BCBPError.invalidLegCount }
        let name = reader.read(20)
        let eTicket = reader.read(1).first
        guard reader.consumed == 23 else { throw BCBPError.tooShort }

        var legs: [BoardingPassLeg] = []
        var version: Int?
        var passengerDescription: PassengerDescription?
        var checkInSource: CheckInSource?
        var issuanceSource: CheckInSource?
        var issueDateRaw: String?
        var documentType: DocumentType?
        var issuingAirline: String?
        var baggageTags: [String] = []

        for index in 0..<legCount {
            guard reader.remaining >= 35 else { throw BCBPError.tooShort }
            let pnr = reader.read(7).trimmed
            let from = reader.read(3).trimmed
            let to = reader.read(3).trimmed
            let carrier = reader.read(3).trimmed
            let flight = reader.read(5).trimmed
            let julian = Int(reader.read(3).trimmed)
            let compartment = reader.read(1).first
            let seat = reader.read(4).trimmed
            let sequence = reader.read(5).trimmed
            let status = reader.read(1).first
            let conditionalSizeText = reader.read(2)
            guard let conditionalSize = Int(conditionalSizeText, radix: 16) else { throw BCBPError.invalidFieldSize }

            var section = FieldReader(Array(reader.read(conditionalSize)))

            if index == 0, section.peek == ">" {
                _ = section.read(1)
                version = Int(section.read(1))
                if let uniqueSize = Int(section.read(2), radix: 16) {
                    var unique = FieldReader(Array(section.read(uniqueSize)))
                    passengerDescription = unique.read(1).first.flatMap(PassengerDescription.init(rawValue:))
                    checkInSource = unique.read(1).first.flatMap(CheckInSource.init(rawValue:))
                    issuanceSource = unique.read(1).first.flatMap(CheckInSource.init(rawValue:))
                    issueDateRaw = unique.read(4).trimmed.nilIfEmpty
                    documentType = unique.read(1).first.flatMap(DocumentType.init(rawValue:))
                    issuingAirline = unique.read(3).trimmed.nilIfEmpty
                    for _ in 0..<3 {
                        if let tag = unique.read(13).trimmed.nilIfEmpty { baggageTags.append(tag) }
                    }
                }
            }

            var repeated = FieldReader([])
            if section.remaining >= 2, let repeatedSize = Int(section.read(2), radix: 16) {
                repeated = FieldReader(Array(section.read(repeatedSize)))
            }
            let airlineNumeric = repeated.read(3).trimmed.nilIfEmpty
            let serial = repeated.read(10).trimmed.nilIfEmpty
            let selectee = repeated.read(1).first.flatMap { $0 == " " ? nil : $0 }
            let docVerification = repeated.read(1).first.flatMap { $0 == " " ? nil : $0 }
            let marketing = repeated.read(3).trimmed.nilIfEmpty
            let ffAirline = repeated.read(3).trimmed.nilIfEmpty
            let ffNumber = repeated.read(16).trimmed.nilIfEmpty
            let idAd = repeated.read(1).first.flatMap { $0 == " " ? nil : $0 }
            let baggage = repeated.read(3).trimmed.nilIfEmpty
            let fastTrack = repeated.read(1).first.flatMap { $0 == " " ? nil : $0 }
            let privateData = section.readRest().trimmed.nilIfEmpty

            legs.append(BoardingPassLeg(
                pnr: pnr,
                fromAirport: from,
                toAirport: to,
                operatingCarrier: carrier,
                flightNumber: stripLeadingZeros(flight),
                julianDate: julian,
                compartmentCode: compartment == " " ? nil : compartment,
                seat: stripLeadingZeros(seat),
                checkInSequence: stripLeadingZeros(sequence),
                passengerStatus: status == " " ? nil : status,
                airlineNumericCode: airlineNumeric,
                documentSerialNumber: serial,
                selecteeIndicator: selectee,
                internationalDocumentVerification: docVerification,
                marketingCarrier: marketing,
                frequentFlyerAirline: ffAirline,
                frequentFlyerNumber: ffNumber,
                idAdIndicator: idAd,
                freeBaggageAllowance: baggage,
                fastTrack: fastTrack,
                airlinePrivateData: privateData
            ))
        }

        var securityType: Character?
        var securityData: String?
        if reader.peek == "^" {
            _ = reader.read(1)
            securityType = reader.read(1).first
            if let size = Int(reader.read(2), radix: 16) {
                securityData = reader.read(size).nilIfEmpty
            }
        }

        return BoardingPassData(
            raw: raw,
            formatCode: format,
            passengerName: name.trimmed,
            electronicTicketIndicator: eTicket == " " ? nil : eTicket,
            version: version,
            passengerDescription: passengerDescription,
            checkInSource: checkInSource,
            issuanceSource: issuanceSource,
            issueDateRaw: issueDateRaw,
            documentType: documentType,
            issuingAirline: issuingAirline,
            baggageTags: baggageTags,
            legs: legs,
            securityDataType: securityType,
            securityData: securityData
        )
    }

    /// True when the text looks like a BCBP string, without fully parsing it.
    public static func looksLikeBCBP(_ text: String) -> Bool {
        (try? parse(text)) != nil
    }

    static func stripLeadingZeros(_ value: String) -> String {
        let stripped = value.drop { $0 == "0" }
        return stripped.isEmpty ? (value.isEmpty ? "" : "0") : String(stripped)
    }
}

/// Reads fixed-width fields, returning shorter strings (never crashing) when the input runs out.
struct FieldReader {
    private let characters: [Character]
    private(set) var consumed = 0

    init(_ characters: [Character]) { self.characters = characters }

    var remaining: Int { characters.count - consumed }
    var peek: Character? { consumed < characters.count ? characters[consumed] : nil }

    mutating func read(_ count: Int) -> String {
        let end = min(consumed + max(count, 0), characters.count)
        let value = String(characters[consumed..<end])
        consumed = end
        return value
    }

    mutating func readRest() -> String { read(remaining) }
}

private extension String {
    var trimmed: String { trimmingCharacters(in: .whitespaces) }
    var nilIfEmpty: String? { isEmpty ? nil : self }
}
