import Foundation

public enum Ludo: GameRules {
    public static let game: GameID = .ludo

    public enum Phase: String, Codable, Sendable {
        case rolling, moving
    }

    public enum Event: Codable, Sendable, Equatable {
        case moved, captured(by: Seat, victim: Seat), passed, home
    }

    public struct State: Codable, Sendable, Equatable {
        public var tokens: [[Int]]
        public var toMove: Seat
        public var phase: Phase = .rolling
        public var lastRoll: Int?
        public var sixes = 0
        public var random: SeededRandom
        public var corners: [Int]
        public var lastEvent: Event?
        public var outcome: GameOutcome?
        public var quick: Bool
        public var teams: Bool
    }

    public enum Intent: Codable, Sendable, Equatable {
        case roll
        case move(token: Int)
    }

    public static let safeSquares: Set<Int> = [0, 8, 13, 21, 26, 34, 39, 47]

    public static func start(_ setup: GameSetup) -> State {
        let quick = setup.variant == "quick"
        return State(
            tokens: Array(repeating: Array(repeating: -1, count: quick ? 2 : 4), count: setup.seatCount),
            toMove: setup.startingSeat, random: SeededRandom(seed: setup.seed),
            corners: setup.seatCount == 2 ? [0, 2] : Array(0..<setup.seatCount),
            quick: quick, teams: setup.variant == "teams" && setup.seatCount == 4
        )
    }

    public static func status(of state: State) -> GameStatus {
        state.outcome.map(GameStatus.finished) ?? .turn(state.toMove)
    }

    public static func trackSquare(position: Int, corner: Int) -> Int? {
        guard (0...50).contains(position) else { return nil }
        return (position + 13 * corner) % 52
    }

    public static func movableTokens(in state: State) -> [Int] {
        guard state.outcome == nil, state.phase == .moving else { return [] }
        return state.tokens[state.toMove.index].indices.filter { destination($0, in: state) != nil }
    }

    public static func apply(_ intent: Intent, by seat: Seat, to state: inout State) throws(RuleError) {
        switch intent {
        case .roll:
            guard state.phase == .rolling else { throw .illegal("Move a token first") }
            let roll = state.random.roll()
            state.lastRoll = roll
            state.lastEvent = nil
            state.sixes = roll == 6 ? state.sixes + 1 : 0
            state.phase = .moving
            if state.sixes == 3 || movableTokens(in: state).isEmpty {
                state.lastEvent = .passed
                pass(&state)
            }
        case .move(let token):
            guard state.phase == .moving else { throw .illegal("Roll first") }
            guard let landing = destination(token, in: state) else { throw .illegal("That token can't move") }
            let captures = victims(at: landing, in: state)
            state.tokens[seat.index][token] = landing
            for (victim, index) in captures { state.tokens[victim][index] = -1 }
            if let victim = captures.first?.0 {
                state.lastEvent = .captured(by: seat, victim: Seat(victim))
            } else {
                state.lastEvent = landing == 57 ? .home : .moved
            }
            state.phase = .rolling
            if allHome(seat, in: state) {
                if !state.teams {
                    state.outcome = .winner(seat, of: state.tokens.count, detail: "All tokens home")
                } else if allHome(Seat((seat.index + 2) % 4), in: state) {
                    let seats = state.tokens.indices.map { Seat($0) }
                    let parity = seat.index % 2
                    state.outcome = GameOutcome(
                        ranking: [seats.filter { $0.index % 2 == parity }, seats.filter { $0.index % 2 != parity }],
                        detail: "Team home"
                    )
                }
            }
            if state.outcome == nil,
               allHome(seat, in: state) || (state.lastRoll != 6 && captures.isEmpty && landing != 57) {
                pass(&state)
            }
        }
    }

    public static func aiIntent(for seat: Seat, in state: State, level: AILevel, random: inout SeededRandom) -> Intent? {
        guard canAct(seat, in: state) else { return nil }
        if state.phase == .rolling { return .roll }
        let tokens = movableTokens(in: state)
        if level == .easy { return random.pick(tokens).map { .move(token: $0) } }
        let enemies = opponents(in: state).flatMap { enemy in
            state.tokens[enemy].compactMap { trackSquare(position: $0, corner: state.corners[enemy]) }
        }
        func danger(at position: Int) -> Int {
            guard let square = trackSquare(position: position, corner: state.corners[seat.index]),
                  !safeSquares.contains(square) else { return 0 }
            return enemies.filter { (1...6).contains((square - $0 + 52) % 52) }.count
        }
        let ranked = tokens.compactMap { token -> (token: Int, score: Int)? in
            guard let landing = destination(token, in: state) else { return nil }
            let origin = state.tokens[seat.index][token]
            let safe = trackSquare(position: landing, corner: state.corners[seat.index]).map(safeSquares.contains) ?? true
            let priority = !victims(at: landing, in: state).isEmpty ? 4 :
                landing == 57 ? 3 : origin == -1 ? 2 : safe ? 1 : 0
            let risk = danger(at: origin) * 100 - (level == .hard ? 110 * danger(at: landing) : 0)
            return (token, priority * 10_000 + risk + landing)
        }
        return ranked.max { $0.score < $1.score }.map { .move(token: $0.token) }
    }

    private static func destination(_ token: Int, in state: State) -> Int? {
        let tokens = state.tokens[state.toMove.index]
        guard tokens.indices.contains(token), let roll = state.lastRoll else { return nil }
        let position = tokens[token]
        if position == -1 { return roll == 6 || (state.quick && roll == 1) ? 0 : nil }
        return position + roll <= 57 ? position + roll : nil
    }

    private static func opponents(in state: State) -> [Int] {
        let current = state.toMove.index
        return state.tokens.indices.filter { state.teams ? $0 % 2 != current % 2 : $0 != current }
    }

    private static func victims(at position: Int, in state: State) -> [(Int, Int)] {
        guard let square = trackSquare(position: position, corner: state.corners[state.toMove.index]),
              !safeSquares.contains(square) else { return [] }
        return opponents(in: state).flatMap { enemy in
            state.tokens[enemy].indices.compactMap { token in
                trackSquare(position: state.tokens[enemy][token], corner: state.corners[enemy]) == square
                    ? (enemy, token) : nil
            }
        }
    }

    private static func allHome(_ seat: Seat, in state: State) -> Bool {
        state.tokens[seat.index].allSatisfy { $0 == 57 }
    }

    private static func pass(_ state: inout State) {
        repeat {
            state.toMove = state.toMove.next(of: state.tokens.count)
        } while state.teams && allHome(state.toMove, in: state)
        state.phase = .rolling
        state.sixes = 0
    }
}
