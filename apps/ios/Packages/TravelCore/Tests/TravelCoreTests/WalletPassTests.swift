import Foundation
import Testing
@testable import TravelCore

@Suite("Wallet pass request")
struct WalletPassTests {
    let raw = "M1DESMARAIS/LUC       EABC123 YULFRAAC 0834 326J001A0025 100"
    let id = UUID(uuidString: "7F3C2E10-6B1A-4C8E-9F00-000000000001")!
    let flightDay = Calendar.bcbp.date(from: DateComponents(year: 2026, month: 11, day: 22))!

    @Test func buildsRequestMatchingServerContract() throws {
        let pass = try BCBPParser.parse(raw)
        let request = try WalletPassRequest.make(
            pass: pass, legIndex: 0, recordID: id, format: .dataMatrix, flightDate: flightDay,
            details: WalletPassDetails(departureTime: Date(timeIntervalSince1970: 1_795_000_000), gate: " 52 ")
        )
        #expect(request.serialNumber == "7F3C2E10-6B1A-4C8E-9F00-000000000001-0")
        #expect(request.barcode.message == raw) // padding untouched
        #expect(request.barcode.format == .pdf417) // Data Matrix isn't supported by Wallet
        #expect(request.barcode.altText == "ABC123")
        #expect(request.flightDate == "2026-11-22")
        #expect(request.flightNumber == "AC 834")
        #expect(request.airline.name == "Air Canada")
        #expect(request.origin == .init(code: "YUL", city: "Montreal"))
        #expect(request.destination.city == "Frankfurt")
        #expect(request.gate == "52")
        #expect(request.terminal == nil)
        #expect(request.departureTime?.hasSuffix("Z") == true)

        let json = try JSONSerialization.jsonObject(with: request.encoded()) as? [String: Any]
        #expect(json?["version"] as? Int == 1)
        #expect((json?["barcode"] as? [String: Any])?["format"] as? String == "PKBarcodeFormatPDF417")
    }

    @Test func contentKeyChangesWithDetails() throws {
        let pass = try BCBPParser.parse(raw)
        let first = try WalletPassRequest.make(pass: pass, legIndex: 0, recordID: id, format: .pdf417, flightDate: flightDay, details: .init())
        let same = try WalletPassRequest.make(pass: pass, legIndex: 0, recordID: id, format: .pdf417, flightDate: flightDay, details: .init())
        let moved = try WalletPassRequest.make(pass: pass, legIndex: 0, recordID: id, format: .pdf417, flightDate: flightDay, details: .init(gate: "12"))
        #expect(first.contentKey == same.contentKey)
        #expect(first.contentKey != moved.contentKey)
    }

    @Test func rejectsUnusableInput() throws {
        let pass = try BCBPParser.parse(raw)
        #expect(throws: WalletPassError.legOutOfRange) {
            try WalletPassRequest.make(pass: pass, legIndex: 1, recordID: id, format: .pdf417, flightDate: flightDay, details: .init())
        }
        #expect(throws: WalletPassError.missingFlightDate) {
            try WalletPassRequest.make(pass: pass, legIndex: 0, recordID: id, format: .pdf417, flightDate: nil, details: .init())
        }
        #expect(!WalletPassRequest.isPrintableASCII("M1ÉLODIE"))
        #expect(WalletPassRequest.isPrintableASCII(raw))
    }
}

@Suite("Wallet signing response")
struct WalletSigningResponseTests {
    let zip = Data([0x50, 0x4B, 0x03, 0x04, 0x00])

    @Test func acceptsSignedPass() {
        let result = WalletSigningResponse.interpret(status: 200, contentType: "application/vnd.apple.pkpass", retryAfterHeader: nil, body: zip)
        #expect((try? result.get()) == zip)
    }

    @Test func rejectsWrongContent() {
        let html = WalletSigningResponse.interpret(status: 200, contentType: "text/html", retryAfterHeader: nil, body: zip)
        let empty = WalletSigningResponse.interpret(status: 200, contentType: "application/vnd.apple.pkpass", retryAfterHeader: nil, body: Data())
        let notZip = WalletSigningResponse.interpret(status: 200, contentType: "application/vnd.apple.pkpass", retryAfterHeader: nil, body: Data("<html>".utf8))
        for result in [html, empty, notZip] {
            #expect(result.failureValue == .invalidResponse)
        }
    }

    @Test func mapsStatuses() {
        func error(_ status: Int, header: String? = nil, body: String = "") -> WalletPassError? {
            WalletSigningResponse.interpret(status: status, contentType: "application/json", retryAfterHeader: header, body: Data(body.utf8)).failureValue
        }
        #expect(error(401) == .unauthorized)
        #expect(error(422, body: #"{"error":"invalid_request","field":"gate"}"#) == .invalidRequest(field: "gate"))
        #expect(error(429, header: "42") == .rateLimited(retryAfter: 42))
        #expect(error(429, body: #"{"retryAfter":9}"#) == .rateLimited(retryAfter: 9))
        #expect(error(503) == .serviceUnavailable)
        #expect(error(500) == .serverError(status: 500))
        #expect(WalletPassError.serverError(status: 500).isRetryable)
        #expect(!WalletPassError.unauthorized.isRetryable)
    }

    @Test func mapsNetworkErrors() {
        #expect(WalletSigningResponse.error(for: URLError(.notConnectedToInternet)) == .offline)
        #expect(WalletSigningResponse.error(for: URLError(.timedOut)) == .timedOut)
        #expect(WalletSigningResponse.error(for: URLError(.cannotFindHost)) == .unreachable)
    }
}

private extension Result {
    var failureValue: Failure? {
        if case .failure(let error) = self { return error }
        return nil
    }
}
