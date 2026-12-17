import Foundation
import PlayCore
import SwiftData

/// Someone who plays: you, family on this phone, or a guest whose phone joined a nearby game.
/// Profiles persist so rivalries carry across trips.
@Model
final class PlayerProfile {
    @Attribute(.unique) var id: UUID
    var name: String
    var isMe: Bool
    var createdAt: Date
    var lastPlayedAt: Date?

    init(id: UUID = UUID(), name: String, isMe: Bool = false) {
        self.id = id
        self.name = name
        self.isMe = isMe
        self.createdAt = .now
    }
}

/// A finished match.
@Model
final class MatchRecord {
    @Attribute(.unique) var id: UUID
    var gameRaw: String
    var variant: String
    var finishedAt: Date
    /// `[PlayerSlot]`, encoded with `WireCodec`.
    var playersData: Data
    /// `GameOutcome`, encoded with `WireCodec`.
    var outcomeData: Data
    var tripID: UUID?
    /// Optional picture kept with the match, e.g. a Doodle Guess drawing.
    @Attribute(.externalStorage) var keepsake: Data?

    init(setup: GameSetup, outcome: GameOutcome, tripID: UUID?, keepsake: Data? = nil) throws {
        self.id = UUID()
        self.gameRaw = setup.game.rawValue
        self.variant = setup.variant
        self.finishedAt = .now
        self.playersData = try WireCodec.encodeValue(setup.players)
        self.outcomeData = try WireCodec.encodeValue(outcome)
        self.tripID = tripID
        self.keepsake = keepsake
    }

    var game: GameID? { GameID(rawValue: gameRaw) }
    var players: [PlayerSlot] { (try? WireCodec.decodeValue([PlayerSlot].self, from: playersData)) ?? [] }
    var outcome: GameOutcome? { try? WireCodec.decodeValue(GameOutcome.self, from: outcomeData) }

    var summary: MatchSummary? {
        guard let game, let outcome else { return nil }
        return MatchSummary(
            game: game, variant: variant, finishedAt: finishedAt, profiles: players.map(\.profileID),
            outcome: outcome, tripID: tripID
        )
    }
}

/// An unfinished match on this phone, so it can be resumed later. One per game.
@Model
final class SavedGame {
    @Attribute(.unique) var gameRaw: String
    var modeRaw: String
    var setupData: Data
    var stateData: Data
    var updatedAt: Date

    init(setup: GameSetup, mode: PlayMode, stateData: Data) throws {
        self.gameRaw = setup.game.rawValue
        self.modeRaw = mode.rawValue
        self.setupData = try WireCodec.encodeValue(setup)
        self.stateData = stateData
        self.updatedAt = .now
    }

    var game: GameID? { GameID(rawValue: gameRaw) }
    var mode: PlayMode { PlayMode(rawValue: modeRaw) ?? .passAndPlay }
    var setup: GameSetup? { try? WireCodec.decodeValue(GameSetup.self, from: setupData) }
}
