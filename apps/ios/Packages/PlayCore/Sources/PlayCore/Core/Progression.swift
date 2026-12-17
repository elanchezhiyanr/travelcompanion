import Foundation

/// A finished match, by player profile rather than seat, as stored in history.
public struct MatchSummary: Sendable, Equatable {
    public var game: GameID
    public var variant: String
    public var finishedAt: Date
    /// Profile per seat. Computer seats have no profile.
    public var profiles: [UUID?]
    public var outcome: GameOutcome
    /// The trip the match was played on, if any. Matches on one trip form a series.
    public var tripID: UUID?

    public init(game: GameID, variant: String, finishedAt: Date, profiles: [UUID?], outcome: GameOutcome, tripID: UUID? = nil) {
        self.game = game
        self.variant = variant
        self.finishedAt = finishedAt
        self.profiles = profiles
        self.outcome = outcome
        self.tripID = tripID
    }

    public func seat(of profile: UUID) -> Seat? {
        profiles.firstIndex(of: profile).map { Seat($0) }
    }

    /// Place (0 = best) of a profile, or nil if they didn't play.
    public func place(of profile: UUID) -> Int? {
        guard let seat = seat(of: profile) else { return nil }
        return outcome.ranking.firstIndex { $0.contains(seat) }
    }
}

/// Head-to-head record between two players, over every game.
public struct Rivalry: Sendable, Equatable {
    public struct Tally: Sendable, Equatable {
        public var wins = 0
        public var losses = 0
        public var draws = 0
        public var played: Int { wins + losses + draws }
    }

    public var player: UUID
    public var opponent: UUID
    /// From `player`'s side.
    public var overall = Tally()
    public var byGame: [GameID: Tally] = [:]
    /// Co-operative matches the two played together, and how many they won.
    public var teamPlayed = 0
    public var teamWon = 0
    /// Current run of wins: positive for `player`, negative for `opponent`, 0 when the last match was a draw.
    public var streak = 0
    public var lastPlayed: Date?

    public var leader: UUID? {
        overall.wins == overall.losses ? nil : (overall.wins > overall.losses ? player : opponent)
    }
}

public enum Progression {
    /// Head-to-head between two profiles. Matches where either is missing are ignored.
    /// Multi-player matches count by who placed higher.
    public static func rivalry(_ player: UUID, _ opponent: UUID, in matches: [MatchSummary]) -> Rivalry {
        var result = Rivalry(player: player, opponent: opponent)
        for match in matches.sorted(by: { $0.finishedAt < $1.finishedAt }) {
            guard let mine = match.place(of: player), let theirs = match.place(of: opponent) else { continue }
            result.lastPlayed = match.finishedAt
            if match.outcome.isCooperative {
                result.teamPlayed += 1
                if match.outcome.teamSucceeded == true { result.teamWon += 1 }
                continue
            }
            var tally = result.byGame[match.game] ?? Rivalry.Tally()
            if mine < theirs {
                tally.wins += 1
                result.overall.wins += 1
                result.streak = max(result.streak, 0) + 1
            } else if mine > theirs {
                tally.losses += 1
                result.overall.losses += 1
                result.streak = min(result.streak, 0) - 1
            } else {
                tally.draws += 1
                result.overall.draws += 1
                result.streak = 0
            }
            result.byGame[match.game] = tally
        }
        return result
    }

    /// Wins per profile within one trip's matches (a flight series). Co-op matches are skipped.
    public static func seriesStandings(tripID: UUID, in matches: [MatchSummary]) -> [UUID: Int] {
        var wins: [UUID: Int] = [:]
        for match in matches where match.tripID == tripID && !match.outcome.isCooperative {
            for seat in match.outcome.winners {
                if let profile = match.profiles[safe: seat.index] ?? nil { wins[profile, default: 0] += 1 }
            }
            for case let profile? in match.profiles where wins[profile] == nil { wins[profile] = 0 }
        }
        return wins
    }

    public static func playCount(of game: GameID, in matches: [MatchSummary]) -> Int {
        matches.count { $0.game == game }
    }

    public static func isUnlocked(_ variant: GameVariant, playCount: Int) -> Bool {
        playCount >= variant.unlockAfter
    }

    /// The next locked variant of a game and how many more matches open it.
    public static func nextUnlock(for game: GameID, playCount: Int) -> (variant: GameVariant, remaining: Int)? {
        game.info.variants
            .filter { $0.unlockAfter > playCount }
            .min { $0.unlockAfter < $1.unlockAfter }
            .map { ($0, $0.unlockAfter - playCount) }
    }

    /// The same seed on every phone for a given calendar day, so "today's" boards and puzzles match.
    public static func dailySeed(for date: Date, game: GameID, calendar: Calendar = .current) -> UInt64 {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return SeededRandom.seed(from: "\(game.rawValue)-\(parts.year ?? 0)-\(parts.month ?? 0)-\(parts.day ?? 0)")
    }
}

extension Array {
    subscript(safe index: Int) -> Element? {
        indices.contains(index) ? self[index] : nil
    }
}
