import Foundation
import Testing
@testable import TravelCore

private func pad(_ value: String, _ width: Int) -> String {
    value.count >= width ? String(value.prefix(width)) : value + String(repeating: " ", count: width - value.count)
}

private func hex(_ count: Int) -> String { String(format: "%02X", count) }

private func utc(_ year: Int, _ month: Int, _ day: Int) -> Date {
    Calendar.bcbp.date(from: DateComponents(year: year, month: month, day: day))!
}

/// Builds a BCBP leg's mandatory 35 characters (before the conditional size).
private func mandatoryLeg(pnr: String, from: String, to: String, carrier: String, flight: String, julian: String, compartment: String, seat: String, sequence: String, status: String) -> String {
    pad(pnr, 7) + from + to + pad(carrier, 3) + pad(flight, 5) + julian + compartment + seat + pad(sequence, 5) + status
}

private func repeatedConditional(
    airlineNumeric: String = "098", serial: String = "2401234567", selectee: String = "0", docVerification: String = "0",
    marketing: String = "AI ", ffAirline: String = "AI ", ffNumber: String = "123456789", idAd: String = " ",
    baggage: String = "25K", fastTrack: String = "N"
) -> String {
    airlineNumeric + serial + selectee + docVerification + marketing + ffAirline + pad(ffNumber, 16) + idAd + baggage + fastTrack
}

@Suite("BCBP parser")
struct BCBPParserTests {
    @Test func parsesMinimalIATAExample() throws {
        let raw = "M1DESMARAIS/LUC       EABC123 YULFRAAC 0834 326J001A0025 100"
        let pass = try BCBPParser.parse(raw)
        #expect(pass.passengerName == "DESMARAIS/LUC")
        #expect(pass.name.displayName == "Luc Desmarais")
        #expect(pass.isElectronicTicket)
        #expect(pass.legs.count == 1)
        let leg = try #require(pass.legs.first)
        #expect(leg.pnr == "ABC123")
        #expect(leg.fromAirport == "YUL")
        #expect(leg.toAirport == "FRA")
        #expect(leg.operatingCarrier == "AC")
        #expect(leg.flightNumber == "834")
        #expect(leg.julianDate == 326)
        #expect(leg.compartmentCode == "J")
        #expect(leg.seat == "1A")
        #expect(leg.checkInSequence == "25")
        #expect(leg.passengerStatus == "1")
        #expect(pass.version == nil)
    }

    @Test func parsesFullVersion6PassWithSecurityData() throws {
        let unique = "1" + "W" + "W" + "6350" + "B" + "AI " + pad("0098123456003", 13)
        let repeated = repeatedConditional(selectee: "1")
        let conditional = ">" + "6" + hex(unique.count) + unique + hex(repeated.count) + repeated + "PRIVATE1"
        let leg = mandatoryLeg(pnr: "XYZ987", from: "BLR", to: "SIN", carrier: "AI", flight: "0302A", julian: "354",
                               compartment: "Y", seat: "032C", sequence: "0107", status: "3")
        let raw = "M1" + pad("KUMAR/ARJUN MR", 20) + "E" + leg + hex(conditional.count) + conditional + "^104" + "ABCD"
        let pass = try BCBPParser.parse(raw)

        #expect(pass.version == 6)
        #expect(pass.name.firstName == "ARJUN")
        #expect(pass.name.title == "MR")
        #expect(pass.passengerDescription == .male)
        #expect(pass.checkInSource == .web)
        #expect(pass.documentType == .boardingPass)
        #expect(pass.issuingAirline == "AI")
        #expect(pass.baggageTags == ["0098123456003"])
        #expect(pass.securityDataType == "1")
        #expect(pass.securityData == "ABCD")

        let first = try #require(pass.legs.first)
        #expect(first.flightNumber == "302A")
        #expect(first.seat == "32C")
        #expect(first.ticketNumber == "0982401234567")
        #expect(first.isSelectee)
        #expect(first.marketingCarrier == "AI")
        #expect(first.frequentFlyerNumber == "123456789")
        #expect(first.freeBaggageAllowance == "25K")
        #expect(first.hasFastTrack == false)
        #expect(first.airlinePrivateData == "PRIVATE1")
        #expect(ReferenceData.baggageAllowance(first.freeBaggageAllowance) == "25 kg")
        #expect(ReferenceData.airport(first.toAirport)?.city == "Singapore")
        #expect(ReferenceData.airline(first.operatingCarrier)?.name == "Air India")
    }

    @Test func parsesTwoLegConnection() throws {
        let repeated = repeatedConditional()
        let firstConditional = ">" + "6" + "00" + hex(repeated.count) + repeated
        let secondConditional = hex(repeated.count) + repeated
        let leg1 = mandatoryLeg(pnr: "PNR001", from: "MAA", to: "DXB", carrier: "EK", flight: "0545", julian: "010",
                                compartment: "Y", seat: "041A", sequence: "0011", status: "1")
        let leg2 = mandatoryLeg(pnr: "PNR001", from: "DXB", to: "LHR", carrier: "EK", flight: "0007", julian: "011",
                                compartment: "Y", seat: "055K", sequence: "0012", status: "1")
        let raw = "M2" + pad("RAO/ANANYA MS", 20) + "E" + leg1 + hex(firstConditional.count) + firstConditional
            + leg2 + hex(secondConditional.count) + secondConditional
        let pass = try BCBPParser.parse(raw)
        #expect(pass.legs.map(\.flightDesignator) == ["EK 545", "EK 7"])
        #expect(pass.legs[1].seat == "55K")
        #expect(pass.legs[1].ticketNumber == "0982401234567")
        #expect(pass.name.title == "MS")
        #expect(PassengerName(raw: "SMITH/JOHNMR").firstName == "JOHN")
        #expect(PassengerName(raw: "SMITH/WILLIAMS").firstName == "WILLIAMS")
    }

    @Test func toleratesTruncatedConditionalFields() throws {
        // Some airlines declare a shorter repeated section than the full 44 characters.
        let repeated = "0982401234567"
        let conditional = ">" + "5" + "00" + hex(repeated.count) + repeated
        let leg = mandatoryLeg(pnr: "ABC", from: "DEL", to: "GOI", carrier: "6E", flight: "0512", julian: "045",
                               compartment: "Y", seat: "012F", sequence: "0002", status: "0")
        let pass = try BCBPParser.parse("M1" + pad("IYER/MEERA", 20) + "E" + leg + hex(conditional.count) + conditional)
        #expect(pass.legs[0].ticketNumber == "0982401234567")
        #expect(pass.legs[0].frequentFlyerNumber == nil)
    }

    @Test func rejectsNonBCBP() {
        #expect(throws: BCBPError.unsupportedFormat("h")) { try BCBPParser.parse("https://example.com") }
        #expect(throws: BCBPError.tooShort) { try BCBPParser.parse("M1SHORT") }
        #expect(throws: BCBPError.empty) { try BCBPParser.parse("") }
        #expect(BCBPParser.looksLikeBCBP("M1DESMARAIS/LUC       EABC123 YULFRAAC 0834 326J001A0025 100"))
    }

    @Test func infersFlightYear() throws {
        let pass = try BCBPParser.parse("M1DESMARAIS/LUC       EABC123 YULFRAAC 0834 005J001A0025 100")
        let leg = pass.legs[0]
        // Day 5 seen in late December belongs to next January.
        #expect(leg.flightDate(reference: utc(2026, 12, 20)) == utc(2027, 1, 5))
        // With an issue date the year comes from the issue date.
        #expect(leg.flightDate(issueDate: utc(2026, 12, 30), reference: utc(2026, 6, 1)) == utc(2027, 1, 5))
        #expect(BCBPDate.issueDate("6350", reference: utc(2026, 12, 20)) == utc(2026, 12, 16))
        #expect(BCBPDate.issueDate("5365", reference: utc(2026, 1, 3)) == utc(2025, 12, 31))
    }
}

@Suite("Wallet pass import")
struct PKPassTests {
    static let fixture = "UEsDBBQAAAAIAFyVkV37ZPhSCwAAAAkAAAAIAAAAaWNvbi5wbmfrDPBzV0hLzE4FAFBLAwQUAAAACABclZFdxRUaEkUBAABZAgAACQAAAHBhc3MuanNvbo2Ry27CMBBF9/0Ky9s2qh0CAnYJjxK1aRGgSqhiMYAbWU1sZAdUQPx7/YhIhbroxnbuvZnjGZ/vEMKfUpVQvTOluRS4j+iDVaXKQfATVEZ8hZIZA8dcoVRsOWAXUaxgBxDVECpnhyTsBDQMQrIgvX6L9Am5J21z8PE1qI3cMm2iH+YbobNbjVMyrSF3NTI6n8SzLH6cztJljLK5j4ziZEDDFhqOXpK3LE4R6XYi1GpHS0KjASFRiCjxHFfR92QLTp8Tzx07KT5VbNPkavJImAQXuf2Baxl0u+1eQLFLXcy68g1IUDY1BW2b8NfHlQKhebU47pjnLRrBDKxm4Z3iJajjmLNi24ygGYKJfLGjrSAVz7m43tEYBaxZYS3T/iT97Ryg2LPawbV8cfuq5sL+mxf8f+TcPuRf3Kcb44qNwuQGe2dPlx9QSwECFAMUAAAACABclZFd+2T4UgsAAAAJAAAACAAAAAAAAAAAAAAAgAEAAAAAaWNvbi5wbmdQSwECFAMUAAAACABclZFdxRUaEkUBAABZAgAACQAAAAAAAAAAAAAAgAExAAAAcGFzcy5qc29uUEsFBgAAAAACAAIAbQAAAJ0BAAAAAA=="

    @Test func readsDeflatedPassJSON() throws {
        let contents = try PKPassReader.read(try #require(Data(base64Encoded: Self.fixture)))
        #expect(contents.message.hasPrefix("M1SHARMA/PRIYA"))
        #expect(contents.format == .aztec)
        #expect(contents.organizationName == "Air India")
        #expect(contents.fields["Gate"] == "42B")
        #expect(contents.relevantDate != nil)
    }

    @Test func rejectsNonZip() {
        #expect(throws: PKPassError.notAZip) { try PKPassReader.read(Data("not a zip file at all".utf8)) }
    }
}
