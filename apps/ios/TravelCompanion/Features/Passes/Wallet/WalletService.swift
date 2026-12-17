import Foundation
import Observation
import PassKit
import TravelCore
import UIKit

/// Adds boarding passes to Apple Wallet.
///
/// A pass imported from a `.pkpass` file is added as-is. Any other pass is signed by the Wallet service
/// (`apps/api`), because the signing key can't live in the app. Every failure ends in a `WalletPassError`.
@MainActor
@Observable
final class WalletService {
    enum Status: Equatable {
        /// Wallet can't be used on this device; the button is hidden.
        case unavailable(WalletPassError)
        case ready
        /// Building or signing the pass.
        case working
        /// The pass for this leg is in Wallet. `needsUpdate` when details changed since it was added.
        case inWallet(needsUpdate: Bool)
    }

    /// A pass waiting for the user to confirm in Apple's add sheet.
    struct PendingPass: Identifiable {
        let id = UUID()
        let pass: PKPass
        let data: Data
        let isSigned: Bool
        let legIndex: Int
        let contentKey: String?
    }

    private(set) var status: Status = .ready
    var pending: PendingPass?
    var error: WalletPassError?

    private let library = PKPassLibrary()
    private var task: Task<Void, Never>?

    // MARK: Status

    func refresh(record: BoardingPassRecord, legIndex: Int) {
        guard status != .working else { return }
        if let unavailable = deviceProblem() {
            status = .unavailable(unavailable)
            return
        }
        if let original = record.originalWalletPass, let pass = try? PKPass(data: original), library.containsPass(pass) {
            status = .inWallet(needsUpdate: false)
            return
        }
        if record.signedWalletLeg == legIndex, let signed = record.signedWalletPass,
           let pass = try? PKPass(data: signed), library.containsPass(pass) {
            let current = try? request(for: record, legIndex: legIndex).contentKey
            status = .inWallet(needsUpdate: current != nil && current != record.signedWalletContentKey)
            return
        }
        status = .ready
    }

    private func deviceProblem() -> WalletPassError? {
        guard PKPassLibrary.isPassLibraryAvailable() else { return .walletUnavailable }
        guard PKAddPassesViewController.canAddPasses() else { return .cannotAddPasses }
        return nil
    }

    // MARK: Adding

    /// Prepares the pass and shows Apple's add sheet. Safe to call repeatedly: a running request is reused.
    func add(record: BoardingPassRecord, legIndex: Int, forceSigning: Bool = false) {
        guard status != .working else { return }
        if let problem = deviceProblem() {
            status = .unavailable(problem)
            error = problem
            return
        }

        // 1. A signed original from the airline needs no server.
        if !forceSigning, let original = record.originalWalletPass, let pass = try? PKPass(data: original) {
            present(PendingPass(pass: pass, data: original, isSigned: false, legIndex: legIndex, contentKey: nil), record: record)
            return
        }

        // 2. Otherwise sign one. A corrupt original falls through to here.
        let body: WalletPassRequest
        do {
            body = try request(for: record, legIndex: legIndex)
        } catch {
            self.error = error
            return
        }

        status = .working
        task = Task { [weak self] in
            guard let self else { return }
            let result = await WalletSigningClient.sign(body)
            guard !Task.isCancelled else { return }
            switch result {
            case .success(let data):
                guard let pass = try? PKPass(data: data) else {
                    self.fail(.invalidPass, record: record, legIndex: legIndex)
                    return
                }
                self.status = .ready
                self.present(
                    PendingPass(pass: pass, data: data, isSigned: true, legIndex: legIndex, contentKey: body.contentKey),
                    record: record
                )
            case .failure(let error):
                self.fail(error, record: record, legIndex: legIndex)
            }
        }
    }

    private func present(_ pending: PendingPass, record: BoardingPassRecord) {
        // Already there and unchanged: nothing to add.
        if library.containsPass(pending.pass), !isUpdate(pending, record: record) {
            remember(pending, in: record)
            status = .inWallet(needsUpdate: false)
            return
        }
        self.pending = pending
    }

    private func isUpdate(_ pending: PendingPass, record: BoardingPassRecord) -> Bool {
        pending.isSigned && record.signedWalletContentKey != nil && pending.contentKey != record.signedWalletContentKey
    }

    /// Called when Apple's add sheet closes, whether the user added the pass or cancelled.
    func finish(record: BoardingPassRecord) {
        guard let pending else { return }
        self.pending = nil
        if library.containsPass(pending.pass) {
            remember(pending, in: record)
        }
        refresh(record: record, legIndex: pending.legIndex)
    }

    private func remember(_ pending: PendingPass, in record: BoardingPassRecord) {
        guard pending.isSigned else { return }
        record.signedWalletPass = pending.data
        record.signedWalletLeg = pending.legIndex
        record.signedWalletContentKey = pending.contentKey
    }

    private func fail(_ error: WalletPassError, record: BoardingPassRecord, legIndex: Int) {
        status = .ready
        refresh(record: record, legIndex: legIndex)
        self.error = error
    }

    func cancel() {
        task?.cancel()
        task = nil
        if status == .working { status = .ready }
    }

    // MARK: Opening

    /// Opens the pass in Wallet. Returns false when Wallet can't be opened directly.
    @discardableResult
    func open(record: BoardingPassRecord, legIndex: Int) -> Bool {
        let candidates = [record.originalWalletPass, record.signedWalletLeg == legIndex ? record.signedWalletPass : nil]
        for data in candidates.compactMap({ $0 }) {
            if let pass = try? PKPass(data: data), library.containsPass(pass), let url = pass.passURL {
                UIApplication.shared.open(url)
                return true
            }
        }
        return false
    }

    // MARK: Request

    private func request(for record: BoardingPassRecord, legIndex: Int) throws(WalletPassError) -> WalletPassRequest {
        guard let decoded = record.decoded else { throw .invalidPass }
        guard decoded.legs.indices.contains(legIndex) else { throw .legOutOfRange }
        return try WalletPassRequest.make(
            pass: decoded,
            legIndex: legIndex,
            recordID: record.id,
            format: record.format,
            flightDate: record.date(of: decoded.legs[legIndex]),
            details: WalletPassDetails(
                departureTime: record.departureTime,
                boardingTime: record.boardingTime,
                gate: record.gate,
                terminal: record.terminal,
                boardingGroup: record.boardingGroup
            )
        )
    }
}

/// Talks to the Wallet signing service. Uses an ephemeral session: no cache, cookies or stored credentials.
enum WalletSigningClient {
    static let timeout: TimeInterval = 20

    /// The service URL from Info.plist (`WALLET_SIGNING_URL` build setting). HTTPS only, except local development.
    static var endpoint: URL? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "WalletSigningURL") as? String,
              !value.trimmingCharacters(in: .whitespaces).isEmpty,
              let base = URL(string: value.trimmingCharacters(in: .whitespaces)),
              let host = base.host()
        else { return nil }
        let isLocal = host == "localhost" || host == "127.0.0.1" || host.hasSuffix(".local")
        guard base.scheme == "https" || (base.scheme == "http" && isLocal) else { return nil }
        return base.appending(path: "v1/wallet/boarding-pass")
    }

    static var clientKey: String? {
        (Bundle.main.object(forInfoDictionaryKey: "WalletClientKey") as? String).flatMap { $0.isEmpty ? nil : $0 }
    }

    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = timeout
        configuration.timeoutIntervalForResource = timeout * 2
        configuration.waitsForConnectivity = false
        configuration.requestCachePolicy = .reloadIgnoringLocalAndRemoteCacheData
        return URLSession(configuration: configuration)
    }()

    static func sign(_ body: WalletPassRequest) async -> Result<Data, WalletPassError> {
        guard let endpoint else { return .failure(.notConfigured) }

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/vnd.apple.pkpass, application/json", forHTTPHeaderField: "Accept")
        if let clientKey { request.setValue(clientKey, forHTTPHeaderField: "X-Client-Key") }
        do {
            request.httpBody = try body.encoded()
        } catch {
            return .failure(.invalidRequest(field: nil))
        }

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else { return .failure(.invalidResponse) }
            return WalletSigningResponse.interpret(
                status: http.statusCode,
                contentType: http.value(forHTTPHeaderField: "Content-Type"),
                retryAfterHeader: http.value(forHTTPHeaderField: "Retry-After"),
                body: data
            )
        } catch let error as URLError {
            return .failure(WalletSigningResponse.error(for: error))
        } catch {
            return .failure(.unreachable)
        }
    }
}

extension WalletPassError: @retroactive LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .walletUnavailable, .cannotAddPasses, .notConfigured, .unsupportedBarcode, .missingFlightDate, .legOutOfRange, .invalidPass:
            "Can't add to Wallet"
        case .offline:
            "You're offline"
        case .rateLimited:
            "Too many requests"
        default:
            "Couldn't create the Wallet pass"
        }
    }

    public var failureReason: String? {
        switch self {
        case .walletUnavailable:
            "Apple Wallet isn't available on this device."
        case .cannotAddPasses:
            "This iPhone isn't allowed to add passes to Wallet. Screen Time or a device management profile may be blocking it."
        case .legOutOfRange:
            "Choose a flight on this pass and try again."
        case .unsupportedBarcode:
            "This pass's barcode has characters Wallet can't show. Use Show at gate instead."
        case .missingFlightDate:
            "The barcode has no flight date, so Wallet wouldn't know when to show it. Use Show at gate instead."
        case .notConfigured:
            "This version of the app can only add passes imported from a Wallet file. Use Show at gate for this pass."
        case .offline:
            "Creating a Wallet pass needs a connection the first time. Show at gate works offline."
        case .timedOut:
            "The Wallet pass service took too long to answer. Try again."
        case .unreachable:
            "Couldn't reach the Wallet pass service. Check your connection and try again."
        case .unauthorized:
            "This version of the app can't create Wallet passes any more. Update the app to continue."
        case .rateLimited(let seconds):
            seconds.map { "Try again in \($0 < 90 ? "\($0) seconds" : "\(Int(($0 + 59) / 60)) minutes")." } ?? "Try again in a few minutes."
        case .invalidRequest(let field):
            field.map { "Wallet couldn't use one of this pass's details (\($0)). Check Edit details and try again." }
                ?? "Wallet couldn't use some of this pass's details. Check Edit details and try again."
        case .serviceUnavailable:
            "Wallet passes aren't available right now. Try again later, or use Show at gate."
        case .serverError(let status):
            "Something went wrong on our side (error \(status)). Try again."
        case .invalidResponse:
            "The Wallet pass service sent something unexpected. Try again."
        case .invalidPass:
            "Wallet didn't accept the pass. Use Show at gate instead."
        }
    }
}
