import Foundation

/// Messages exchanged between phones in a nearby match.
///
/// The host runs the rules. Guests send `intent`s; the host replies with `snapshot`s of the state
/// redacted for each guest's seat. Game payloads are each game's own `Intent` / `State`, encoded with `WireCodec`.
public enum WireMessage: Codable, Sendable, Equatable {
    /// Guest → host on connect. `code` is the four-digit room code shown on the host.
    case hello(deviceID: String, name: String, profileID: UUID, code: String)
    /// Host → guests while choosing the game.
    case lobby(Lobby)
    /// Host → guests: the match begins. Every phone builds its session from this setup.
    case start(GameSetup)
    /// Guest → host. `round` must match the current `GameSetup.round`.
    case intent(round: Int, seat: Int, sequence: Int, payload: Data)
    /// Host → guest: the state as that guest may see it.
    case snapshot(round: Int, sequence: Int, payload: Data)
    /// Host → guest: the intent was refused.
    case rejected(round: Int, sequence: Int, reason: String)
    /// Host → guests: the room was closed, or the guest was not let in.
    case closed(reason: String)
    /// Either side, before disconnecting.
    case leave

    public struct Lobby: Codable, Sendable, Equatable {
        public var game: GameID?
        public var variant: String?
        public var players: [PlayerSlot]

        public init(game: GameID?, variant: String?, players: [PlayerSlot]) {
            self.game = game
            self.variant = variant
            self.players = players
        }
    }
}

public enum WireError: Error, Equatable, Sendable {
    /// The other phone runs a different version of the app.
    case incompatibleVersion(Int)
    case malformed
}

public enum WireCodec {
    /// Bump when `WireMessage` or any game's `State` / `Intent` changes shape.
    public static let protocolVersion = 1

    private struct Envelope: Codable {
        var version: Int
        var message: WireMessage
    }

    private struct VersionOnly: Decodable {
        var version: Int
    }

    public static func encode(_ message: WireMessage) throws -> Data {
        try encodeValue(Envelope(version: protocolVersion, message: message))
    }

    public static func decode(_ data: Data) throws(WireError) -> WireMessage {
        let decoder = PropertyListDecoder()
        guard let header = try? decoder.decode(VersionOnly.self, from: data) else { throw .malformed }
        guard header.version == protocolVersion else { throw .incompatibleVersion(header.version) }
        guard let envelope = try? decoder.decode(Envelope.self, from: data) else { throw .malformed }
        return envelope.message
    }

    /// Compact binary encoding for game states, intents and saved games.
    public static func encodeValue<T: Encodable>(_ value: T) throws -> Data {
        let encoder = PropertyListEncoder()
        encoder.outputFormat = .binary
        return try encoder.encode(value)
    }

    public static func decodeValue<T: Decodable>(_ type: T.Type, from data: Data) throws -> T {
        try PropertyListDecoder().decode(type, from: data)
    }
}
