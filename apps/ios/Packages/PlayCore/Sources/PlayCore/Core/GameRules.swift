import Foundation

/// A player position at the table. Seat 0 is the first entry in `GameSetup.players`.
public struct Seat: Hashable, Codable, Sendable, Comparable, ExpressibleByIntegerLiteral, CustomStringConvertible {
    public var index: Int

    public init(_ index: Int) { self.index = index }
    public init(integerLiteral value: Int) { self.index = value }

    public static func < (lhs: Seat, rhs: Seat) -> Bool { lhs.index < rhs.index }
    public var description: String { "Seat \(index)" }

    /// The next seat clockwise among `count` seats.
    public func next(of count: Int) -> Seat { Seat((index + 1) % max(count, 1)) }
}

public enum AILevel: String, Codable, Sendable, CaseIterable {
    case easy, medium, hard
}

/// One entry in a match. `deviceID` names the phone that controls this seat; `nil` for computer seats.
public struct PlayerSlot: Codable, Sendable, Equatable, Hashable {
    public var name: String
    public var profileID: UUID?
    public var deviceID: String?
    public var ai: AILevel?

    public init(name: String, profileID: UUID? = nil, deviceID: String? = nil, ai: AILevel? = nil) {
        self.name = name
        self.profileID = profileID
        self.deviceID = deviceID
        self.ai = ai
    }

    public var isAI: Bool { ai != nil }
}

/// Everything needed to start the same match on every phone.
public struct GameSetup: Codable, Sendable, Equatable {
    public var game: GameID
    public var variant: String
    public var players: [PlayerSlot]
    public var seed: UInt64
    /// Who moves first. Rematches rotate it.
    public var startingSeat: Seat
    /// The phone that runs the rules. Every other phone sends intents to it.
    public var hostDeviceID: String
    /// Changes for every rematch so stale messages from the previous round are ignored.
    public var round: Int

    public init(
        game: GameID, variant: String? = nil, players: [PlayerSlot], seed: UInt64, startingSeat: Seat = 0,
        hostDeviceID: String, round: Int = 0
    ) {
        self.game = game
        self.variant = variant ?? game.info.defaultVariant
        self.players = players
        self.seed = seed
        self.startingSeat = startingSeat
        self.hostDeviceID = hostDeviceID
        self.round = round
    }

    public var seatCount: Int { players.count }
    public var seats: [Seat] { players.indices.map { Seat($0) } }

    public func slot(_ seat: Seat) -> PlayerSlot? {
        players.indices.contains(seat.index) ? players[seat.index] : nil
    }

    /// The copy sent to guest phones. The seed stays on the host, because secrets such as a race code or a
    /// drawing prompt are derived from it; guests only ever draw the host's redacted snapshots.
    public var forGuests: GameSetup {
        var copy = self
        copy.seed = 0
        return copy
    }

    /// The next round: a fresh seed and the next player starts.
    public func rematch() -> GameSetup {
        var next = self
        next.seed = SeededRandom.mix(seed &+ 0x9E37_79B9_7F4A_7C15)
        next.startingSeat = startingSeat.next(of: seatCount)
        next.round += 1
        return next
    }
}

/// Final result of a match.
public struct GameOutcome: Codable, Sendable, Equatable {
    /// Groups of seats from best to worst. A single group holding every seat is a draw.
    public var ranking: [[Seat]]
    /// Optional score per seat index.
    public var scores: [Int]?
    /// Set for co-operative games: did the team succeed.
    public var teamSucceeded: Bool?
    /// Optional team score for co-operative games.
    public var teamScore: Int?
    /// Short reason shown under the result, e.g. "Four in a row" or "Board full".
    public var detail: String

    public init(ranking: [[Seat]], scores: [Int]? = nil, teamSucceeded: Bool? = nil, teamScore: Int? = nil, detail: String) {
        self.ranking = ranking
        self.scores = scores
        self.teamSucceeded = teamSucceeded
        self.teamScore = teamScore
        self.detail = detail
    }

    public static func winner(_ seat: Seat, of count: Int, scores: [Int]? = nil, detail: String) -> GameOutcome {
        let rest = (0..<count).map { Seat($0) }.filter { $0 != seat }
        return GameOutcome(ranking: rest.isEmpty ? [[seat]] : [[seat], rest], scores: scores, detail: detail)
    }

    public static func draw(of count: Int, scores: [Int]? = nil, detail: String) -> GameOutcome {
        GameOutcome(ranking: [(0..<count).map { Seat($0) }], scores: scores, detail: detail)
    }

    /// Ranks seats by score, highest first; equal scores share a place.
    public static func ranked(byScores scores: [Int], detail: String) -> GameOutcome {
        let groups = Dictionary(grouping: scores.indices, by: { scores[$0] })
            .sorted { $0.key > $1.key }
            .map { $0.value.sorted().map { Seat($0) } }
        return GameOutcome(ranking: groups, scores: scores, detail: detail)
    }

    public static func team(succeeded: Bool, score: Int? = nil, of count: Int, detail: String) -> GameOutcome {
        GameOutcome(ranking: [(0..<count).map { Seat($0) }], teamSucceeded: succeeded, teamScore: score, detail: detail)
    }

    public var isCooperative: Bool { teamSucceeded != nil }
    public var isDraw: Bool { !isCooperative && ranking.count == 1 && ranking[0].count > 1 }
    public var winners: [Seat] { isDraw || isCooperative ? [] : ranking.first ?? [] }
}

public enum GameStatus: Equatable, Sendable {
    /// Only this seat may act.
    case turn(Seat)
    /// These seats still owe a hidden or simultaneous choice. Anyone listed may act, in any order.
    case waiting(for: Set<Seat>)
    /// Realtime play: every seat may act and `GameRules.advance` moves time forward.
    case live
    case finished(GameOutcome)

    public var outcome: GameOutcome? {
        if case .finished(let outcome) = self { outcome } else { nil }
    }

    public var isFinished: Bool { outcome != nil }

    public func canAct(_ seat: Seat) -> Bool {
        switch self {
        case .turn(let current): current == seat
        case .waiting(let seats): seats.contains(seat)
        case .live: true
        case .finished: false
        }
    }
}

public enum RuleError: Error, Equatable, Sendable {
    case notYourTurn
    case finished
    /// A move the rules don't allow. The message is shown to the player, so keep it short and plain.
    case illegal(String)

    public var message: String {
        switch self {
        case .notYourTurn: "Not your turn yet"
        case .finished: "This game is over"
        case .illegal(let reason): reason
        }
    }
}

/// The rules of one game as pure functions over value types.
///
/// The host phone owns the true `State`, applies every `Intent`, and sends each other phone
/// `redacted(_:for:)` so hidden information (ships, secret answers, codes, hands) never leaves the host.
public protocol GameRules: Sendable {
    associatedtype State: Codable & Sendable & Equatable
    associatedtype Intent: Codable & Sendable & Equatable

    static var game: GameID { get }

    /// The opening state. Must be deterministic for a given setup (use `SeededRandom(seed: setup.seed)`).
    static func start(_ setup: GameSetup) -> State

    static func status(of state: State) -> GameStatus

    /// Applies a move. Throws without changing `state` when the move is not allowed.
    static func apply(_ intent: Intent, by seat: Seat, to state: inout State) throws(RuleError)

    /// What `viewer` may see. `nil` means a shared screen everyone can see (public information only).
    static func redacted(_ state: State, for viewer: Seat?) -> State

    /// Moves realtime games forward. Only called while the status is `.live`.
    static func advance(_ state: inout State, by seconds: Double)

    /// Whether `seat` may send an intent now. Defaults to `status(of:).canAct(seat)`. Override when someone
    /// other than the player shown in `status` may act, e.g. guessers calling out during the artist's turn.
    static func canAct(_ seat: Seat, in state: State) -> Bool

    /// A computer move for `seat`, or nil when the game has no computer player.
    static func aiIntent(for seat: Seat, in state: State, level: AILevel, random: inout SeededRandom) -> Intent?
}

public extension GameRules {
    static func redacted(_ state: State, for viewer: Seat?) -> State { state }
    static func advance(_ state: inout State, by seconds: Double) {}
    static func canAct(_ seat: Seat, in state: State) -> Bool { status(of: state).canAct(seat) }
    static func aiIntent(for seat: Seat, in state: State, level: AILevel, random: inout SeededRandom) -> Intent? { nil }

    /// Applies a move after checking that the game is still running and the seat may act.
    static func play(_ intent: Intent, by seat: Seat, on state: inout State) throws(RuleError) {
        let status = status(of: state)
        if status.isFinished { throw .finished }
        guard canAct(seat, in: state) else { throw .notYourTurn }
        var next = state
        try apply(intent, by: seat, to: &next)
        state = next
    }
}
