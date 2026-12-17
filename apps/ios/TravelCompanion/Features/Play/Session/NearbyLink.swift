import Foundation
import MultipeerConnectivity
import Observation
import PlayCore

/// Links phones for a nearby game over peer-to-peer Wi-Fi and Bluetooth. Works in airplane mode as long as
/// Wi-Fi or Bluetooth is switched on; no internet or router is needed. Traffic is encrypted.
///
/// One phone hosts and shows a four-digit room code; the others find it and join with that code.
@MainActor
@Observable
final class NearbyLink {
    static let serviceType = "tc-play"
    static let maxPlayers = 8

    enum Role: Equatable { case host(code: String), guest }

    enum Phase: Equatable {
        case idle
        /// Guest: looking for hosts.
        case browsing
        /// Guest: invitation sent, waiting for the host.
        case joining(hostName: String)
        /// Host: room open. Guest: in the host's room.
        case connected
        case failed(String)
    }

    struct Member: Identifiable, Equatable {
        var id: String { deviceID }
        var deviceID: String
        var name: String
        var profileID: UUID
        var isConnected: Bool
    }

    struct FoundHost: Identifiable, Equatable {
        let id: String
        var name: String
    }

    let deviceID: String
    let name: String
    let profileID: UUID

    private(set) var role: Role?
    private(set) var phase: Phase = .idle
    /// Host: guests that joined, in join order. Guest: the host.
    private(set) var members: [Member] = []
    /// Guest: hosts nearby.
    private(set) var foundHosts: [FoundHost] = []
    /// Guest: the latest lobby the host shared.
    private(set) var lobby: WireMessage.Lobby?
    /// Guest: set when the host starts a match. The lobby screen opens the game.
    var startedSetup: GameSetup?

    /// The running game session's handler. Messages before a game starts go to the lobby state above.
    @ObservationIgnored var onMessage: (@MainActor (WireMessage, String) -> Void)?

    @ObservationIgnored private let peerID: MCPeerID
    @ObservationIgnored private var session: MCSession?
    @ObservationIgnored private var advertiser: MCNearbyServiceAdvertiser?
    @ObservationIgnored private var browser: MCNearbyServiceBrowser?
    @ObservationIgnored private var bridge: LinkBridge?
    @ObservationIgnored private var peersByDevice: [String: MCPeerID] = [:]
    @ObservationIgnored private var devicesByPeer: [MCPeerID: String] = [:]
    @ObservationIgnored private var browsedPeers: [String: MCPeerID] = [:]
    @ObservationIgnored private var hostPeer: MCPeerID?

    init(deviceID: String = DeviceIdentity.id, name: String, profileID: UUID) {
        self.deviceID = deviceID
        self.name = name
        self.profileID = profileID
        // Display names are limited to 63 bytes.
        var display = name.isEmpty ? "Player" : name
        while display.utf8.count > 60 { display.removeLast() }
        peerID = MCPeerID(displayName: display)
    }

    var roomCode: String? {
        if case .host(let code) = role { code } else { nil }
    }

    // MARK: - Host

    /// Opens a room and returns its code.
    @discardableResult
    func host() -> String {
        stop()
        let code = String(format: "%04d", Int.random(in: 0...9999))
        role = .host(code: code)
        let session = makeSession()
        let advertiser = MCNearbyServiceAdvertiser(
            peer: peerID, discoveryInfo: ["v": String(WireCodec.protocolVersion)], serviceType: Self.serviceType
        )
        advertiser.delegate = bridge
        advertiser.startAdvertisingPeer()
        self.session = session
        self.advertiser = advertiser
        phase = .connected
        return code
    }

    /// Host: share the chosen game and players with guests.
    func publish(_ lobby: WireMessage.Lobby) {
        send(.lobby(lobby))
    }

    /// Host: stop letting new phones in (called when the match starts).
    func closeRoom() {
        advertiser?.stopAdvertisingPeer()
    }

    func remove(_ member: Member) {
        guard let peer = peersByDevice[member.deviceID] else { return }
        send(.closed(reason: "The host removed you from the game."), to: [member.deviceID])
        session?.cancelConnectPeer(peer)
        members.removeAll { $0.deviceID == member.deviceID }
    }

    // MARK: - Guest

    func browse() {
        stop()
        role = .guest
        let session = makeSession()
        let browser = MCNearbyServiceBrowser(peer: peerID, serviceType: Self.serviceType)
        browser.delegate = bridge
        browser.startBrowsingForPeers()
        self.session = session
        self.browser = browser
        phase = .browsing
    }

    func join(_ host: FoundHost, code: String) {
        guard let peer = browsedPeers[host.id], let session else { return }
        let hello = WireMessage.hello(deviceID: deviceID, name: name, profileID: profileID, code: code)
        guard let context = try? WireCodec.encode(hello) else { return }
        hostPeer = peer
        phase = .joining(hostName: host.name)
        browser?.invitePeer(peer, to: session, withContext: context, timeout: 20)
    }

    // MARK: - Both

    /// Sends to the given phones, or to everyone connected when `devices` is nil.
    /// Unreliable delivery is for realtime snapshots, where a late frame is worse than a lost one.
    func send(_ message: WireMessage, to devices: [String]? = nil, reliable: Bool = true) {
        guard let session, !session.connectedPeers.isEmpty, let data = try? WireCodec.encode(message) else { return }
        let peers = devices.map { $0.compactMap { peersByDevice[$0] } } ?? session.connectedPeers
        guard !peers.isEmpty else { return }
        try? session.send(data, toPeers: peers, with: reliable ? .reliable : .unreliable)
    }

    func stop() {
        if session != nil { send(.leave) }
        advertiser?.stopAdvertisingPeer()
        browser?.stopBrowsingForPeers()
        session?.disconnect()
        advertiser = nil
        browser = nil
        session = nil
        bridge = nil
        role = nil
        phase = .idle
        members = []
        foundHosts = []
        lobby = nil
        startedSetup = nil
        peersByDevice = [:]
        devicesByPeer = [:]
        browsedPeers = [:]
        hostPeer = nil
    }

    private func makeSession() -> MCSession {
        let bridge = LinkBridge(link: self)
        self.bridge = bridge
        let session = MCSession(peer: peerID, securityIdentity: nil, encryptionPreference: .required)
        session.delegate = bridge
        return session
    }

    // MARK: - Events from the bridge

    fileprivate func invitation(from peer: MCPeerID, context: Data?, reply: (Bool) -> Void) {
        guard case .host(let code) = role, session != nil,
              let context, case .hello(let device, let name, let profile, let given)? = try? WireCodec.decode(context),
              given == code
        else {
            reply(false)
            return
        }
        let returning = members.contains { $0.deviceID == device }
        guard returning || members.count + 1 < Self.maxPlayers else {
            reply(false)
            return
        }
        peersByDevice[device] = peer
        devicesByPeer[peer] = device
        if let index = members.firstIndex(where: { $0.deviceID == device }) {
            members[index].isConnected = false
        } else {
            members.append(Member(deviceID: device, name: name, profileID: profile, isConnected: false))
        }
        reply(true)
    }

    fileprivate func peerChanged(_ peer: MCPeerID, state: MCSessionState) {
        switch role {
        case .host:
            guard let device = devicesByPeer[peer], let index = members.firstIndex(where: { $0.deviceID == device }) else { return }
            members[index].isConnected = state == .connected
            if state == .connected, let member = members[safe: index] {
                // Lets a running game bring a returning guest up to date.
                onMessage?(.hello(deviceID: member.deviceID, name: member.name, profileID: member.profileID, code: ""), member.deviceID)
            }
        case .guest:
            guard peer == hostPeer else { return }
            switch state {
            case .connected:
                phase = .connected
                browser?.stopBrowsingForPeers()
            case .notConnected:
                if case .joining = phase {
                    phase = .failed("Couldn't join. Check the room code and try again.")
                } else if phase == .connected {
                    phase = .failed("Lost the connection to \(peer.displayName).")
                    members = members.map { var member = $0; member.isConnected = false; return member }
                }
            default: break
            }
        case nil: break
        }
    }

    fileprivate func received(_ data: Data, from peer: MCPeerID) {
        let message: WireMessage
        do {
            message = try WireCodec.decode(data)
        } catch .incompatibleVersion {
            phase = .failed("Update the app on both phones to play together.")
            return
        } catch {
            return
        }
        switch (role, message) {
        case (.guest, .lobby(let lobby)):
            self.lobby = lobby
            if let host = lobby.players.first, let device = host.deviceID {
                peersByDevice[device] = peer
                devicesByPeer[peer] = device
                members = [Member(deviceID: device, name: host.name, profileID: host.profileID ?? UUID(), isConnected: true)]
            }
        case (.guest, .start(let setup)):
            peersByDevice[setup.hostDeviceID] = peer
            devicesByPeer[peer] = setup.hostDeviceID
            if onMessage == nil { startedSetup = setup }
            onMessage?(message, setup.hostDeviceID)
        case (.guest, .closed(let reason)):
            phase = .failed(reason)
        case (.guest, .leave):
            phase = .failed("\(peer.displayName) ended the game.")
        case (.host, .leave):
            if let device = devicesByPeer[peer], let index = members.firstIndex(where: { $0.deviceID == device }) {
                members[index].isConnected = false
            }
        default:
            if let device = devicesByPeer[peer] { onMessage?(message, device) }
        }
    }

    fileprivate func found(_ peer: MCPeerID, info: [String: String]?) {
        guard info?["v"] == String(WireCodec.protocolVersion) else { return }
        let key = "\(peer.displayName)#\(peer.hash)"
        browsedPeers[key] = peer
        if !foundHosts.contains(where: { $0.id == key }) {
            foundHosts.append(FoundHost(id: key, name: peer.displayName))
        }
    }

    fileprivate func lost(_ peer: MCPeerID) {
        let key = "\(peer.displayName)#\(peer.hash)"
        browsedPeers[key] = nil
        foundHosts.removeAll { $0.id == key }
    }

    fileprivate func failedToStart(_ error: Error) {
        phase = .failed("Nearby play isn't available. Turn on Wi-Fi or Bluetooth and allow Local Network access in Settings.")
    }
}

/// Peer IDs are thread-safe Objective-C objects; the box lets them cross to the main actor.
private struct PeerBox: @unchecked Sendable { let peer: MCPeerID }

/// Receives MultipeerConnectivity callbacks on its own queues and forwards them to the link on the main actor.
private final class LinkBridge: NSObject, MCSessionDelegate, MCNearbyServiceAdvertiserDelegate, MCNearbyServiceBrowserDelegate, @unchecked Sendable {
    weak var link: NearbyLink?

    @MainActor init(link: NearbyLink) { self.link = link }

    func session(_ session: MCSession, peer peerID: MCPeerID, didChange state: MCSessionState) {
        let box = PeerBox(peer: peerID)
        Task { @MainActor [weak self] in self?.link?.peerChanged(box.peer, state: state) }
    }

    func session(_ session: MCSession, didReceive data: Data, fromPeer peerID: MCPeerID) {
        let box = PeerBox(peer: peerID)
        Task { @MainActor [weak self] in self?.link?.received(data, from: box.peer) }
    }

    func session(_ session: MCSession, didReceive stream: InputStream, withName streamName: String, fromPeer peerID: MCPeerID) {}
    func session(_ session: MCSession, didStartReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, with progress: Progress) {}
    func session(_ session: MCSession, didFinishReceivingResourceWithName resourceName: String, fromPeer peerID: MCPeerID, at localURL: URL?, withError error: (any Error)?) {}

    func advertiser(
        _ advertiser: MCNearbyServiceAdvertiser, didReceiveInvitationFromPeer peerID: MCPeerID, withContext context: Data?,
        invitationHandler: @escaping (Bool, MCSession?) -> Void
    ) {
        let box = PeerBox(peer: peerID)
        let handler = HandlerBox(handler: invitationHandler)
        Task { @MainActor [weak self] in
            guard let link = self?.link else { return handler.handler(false, nil) }
            link.invitation(from: box.peer, context: context) { accept in
                handler.handler(accept, accept ? link.currentSession : nil)
            }
        }
    }

    func advertiser(_ advertiser: MCNearbyServiceAdvertiser, didNotStartAdvertisingPeer error: any Error) {
        Task { @MainActor [weak self] in self?.link?.failedToStart(error) }
    }

    func browser(_ browser: MCNearbyServiceBrowser, foundPeer peerID: MCPeerID, withDiscoveryInfo info: [String: String]?) {
        let box = PeerBox(peer: peerID)
        Task { @MainActor [weak self] in self?.link?.found(box.peer, info: info) }
    }

    func browser(_ browser: MCNearbyServiceBrowser, lostPeer peerID: MCPeerID) {
        let box = PeerBox(peer: peerID)
        Task { @MainActor [weak self] in self?.link?.lost(box.peer) }
    }

    func browser(_ browser: MCNearbyServiceBrowser, didNotStartBrowsingForPeers error: any Error) {
        Task { @MainActor [weak self] in self?.link?.failedToStart(error) }
    }
}

private struct HandlerBox: @unchecked Sendable { let handler: (Bool, MCSession?) -> Void }

extension NearbyLink {
    fileprivate var currentSession: MCSession? { session }
}
