import Foundation

public enum CodeCrack: GameRules {
    public static let game = GameID.codeCrack

    public enum Phase: String, Codable, Sendable {
        case setting, guessing, reveal
    }

    public struct Guess: Codable, Sendable, Equatable {
        public var pegs: [Int]
        public let exact: Int
        public var near: Int?
    }

    public struct State: Codable, Sendable, Equatable {
        public let pegCount: Int
        public let colors: Int
        public let allowsRepeats: Bool
        public let maxGuesses: Int
        public var maker: Seat?
        public var round = 0
        public var phase: Phase
        public var code: [Int]?
        public var guesses: [[Guess]]
        public var scores: [Int]
        public var outcome: GameOutcome?
        var random: SeededRandom

        public func isValid(_ pegs: [Int]) -> Bool {
            pegs.count == pegCount && pegs.allSatisfy { (0..<colors).contains($0) }
                && (allowsRepeats || Set(pegs).count == pegs.count)
        }

        func cracked(_ index: Int) -> Bool { guesses[index].last?.exact == pegCount }
    }

    public enum Intent: Codable, Sendable, Equatable {
        case setCode([Int])
        case guess([Int])
        case nextRound
    }

    public static func start(_ setup: GameSetup) -> State {
        let hard = setup.variant == "hard"
        let automatic = setup.variant == "race" || setup.seatCount == 1
        var state = State(pegCount: hard ? 5 : 4, colors: hard ? 8 : 6,
                          allowsRepeats: hard || setup.variant == "race", maxGuesses: hard ? 12 : 10,
                          maker: automatic ? nil : setup.startingSeat, phase: automatic ? .guessing : .setting,
                          guesses: Array(repeating: [], count: setup.seatCount),
                          scores: Array(repeating: 0, count: setup.seatCount), random: SeededRandom(seed: setup.seed))
        if automatic {
            var random = state.random
            state.code = randomCode(in: state, random: &random)
            state.random = random
        }
        return state
    }

    public static func status(of state: State) -> GameStatus {
        if let outcome = state.outcome { return .finished(outcome) }
        if state.phase != .guessing, let maker = state.maker { return .turn(maker) }
        return .waiting(for: Set(state.guesses.indices.compactMap { index in
            let seat = Seat(index)
            return seat != state.maker && !state.cracked(index) && state.guesses[index].count < state.maxGuesses
                ? seat : nil
        }))
    }

    public static func apply(_ intent: Intent, by seat: Seat, to state: inout State) throws(RuleError) {
        guard status(of: state).canAct(seat) else { throw .notYourTurn }
        switch (state.phase, intent) {
        case (.setting, .setCode(let pegs)):
            guard state.isValid(pegs) else { throw .illegal("Choose a valid code") }
            state.code = pegs
            state.phase = .guessing
        case (.guessing, .guess(let pegs)):
            guard state.isValid(pegs), let code = state.code else { throw .illegal("Choose a valid guess") }
            let result = feedback(pegs, counts(pegs), code, counts(code))
            state.guesses[seat.index].append(Guess(pegs: pegs, exact: result.exact, near: result.near))
            if status(of: state) == .waiting(for: []) { finishRound(&state) }
        case (.reveal, .nextRound):
            state.maker = seat.next(of: state.scores.count)
            state.round += 1
            state.code = nil
            state.guesses = Array(repeating: [], count: state.scores.count)
            state.phase = .setting
        default:
            throw .illegal("Choose a move for this round")
        }
    }

    private static func finishRound(_ state: inout State) {
        state.phase = .reveal
        if let maker = state.maker {
            for index in state.guesses.indices where index != maker.index {
                let used = state.guesses[index].count
                if state.cracked(index) {
                    state.scores[index] += state.maxGuesses - used + 1
                    state.scores[maker.index] += used
                } else {
                    state.scores[maker.index] += used + 3
                }
            }
            if state.round + 1 == state.scores.count {
                state.outcome = .ranked(byScores: state.scores, detail: "Most points")
            }
        } else {
            let used = state.guesses.indices.map { state.cracked($0) ? state.guesses[$0].count : state.maxGuesses + 1 }
            state.scores = used
            if used.count == 1 {
                let cracked = state.cracked(0)
                state.outcome = GameOutcome(ranking: [[0]], teamSucceeded: cracked,
                                            detail: cracked ? "Cracked in \(used[0])" : "Out of guesses")
            } else {
                let ranking = GameOutcome.ranked(byScores: used.map { -$0 }, detail: "").ranking
                state.outcome = GameOutcome(ranking: ranking, scores: used, detail: "Fewest guesses")
            }
        }
    }

    public static func redacted(_ state: State, for viewer: Seat?) -> State {
        var copy = state
        copy.random = SeededRandom(seed: 0)
        guard state.phase != .reveal else { return copy }
        if viewer == nil || viewer != state.maker { copy.code = nil }
        for index in copy.guesses.indices where viewer?.index != index {
            copy.guesses[index] = copy.guesses[index].map { Guess(pegs: [], exact: $0.exact, near: nil) }
        }
        return copy
    }

    // Each color occupies one byte, with one low bit set for every peg of that color.
    // Intersecting two tallies leaves one bit for each shared peg.
    private static func adding(_ color: Int, to tally: UInt64) -> UInt64 {
        let shift = color * 8
        let bits = tally & (UInt64(255) << shift)
        return tally | (bits << 1) | (UInt64(1) << shift)
    }

    private static func counts(_ pegs: [Int]) -> UInt64 {
        pegs.reduce(0) { adding($1, to: $0) }
    }

    private static func feedback(_ a: [Int], _ aCounts: UInt64, _ b: [Int], _ bCounts: UInt64) -> (exact: Int, near: Int) {
        var exact = 0
        for index in a.indices where a[index] == b[index] { exact += 1 }
        return (exact, (aCounts & bCounts).nonzeroBitCount - exact)
    }

    private static func randomCode(in state: State, random: inout SeededRandom) -> [Int] {
        if state.allowsRepeats { return (0..<state.pegCount).map { _ in random.int(below: state.colors) } }
        return Array(random.shuffled(Array(0..<state.colors)).prefix(state.pegCount))
    }

    public static func aiIntent(for seat: Seat, in state: State, level: AILevel, random: inout SeededRandom) -> Intent? {
        guard status(of: state).canAct(seat) else { return nil }
        switch state.phase {
        case .setting: return .setCode(randomCode(in: state, random: &random))
        case .reveal: return .nextRound
        case .guessing: break
        }

        let history = state.guesses[seat.index]
        guard !history.isEmpty else { return .guess(randomCode(in: state, random: &random)) }
        let evidence = (level == .easy ? Array(history.suffix(1)) : history).map { ($0, counts($0.pegs)) }
        var candidates: [([Int], UInt64)] = []
        var pegs = Array(repeating: 0, count: state.pegCount)
        func enumerate(_ position: Int, _ tally: UInt64) {
            if position == pegs.count {
                for (guess, guessTally) in evidence {
                    let result = feedback(pegs, tally, guess.pegs, guessTally)
                    if result.exact != guess.exact || result.near != guess.near { return }
                }
                candidates.append((pegs, tally))
                return
            }
            for color in 0..<state.colors {
                let count = UInt64(1) << (color * 8)
                if !state.allowsRepeats && tally & count != 0 { continue }
                pegs[position] = color
                enumerate(position + 1, adding(color, to: tally))
            }
        }

        enumerate(0, 0)
        if level == .easy {
            let untried = candidates.filter { candidate in !history.contains { $0.pegs == candidate.0 } }
            if let candidate = random.pick(untried) { return .guess(candidate.0) }
        }
        guard level == .hard, candidates.count <= 300 else {
            return .guess(random.pick(candidates)?.0 ?? randomCode(in: state, random: &random))
        }
        var best = Int.max
        var choices: [[Int]] = []
        for (candidate, tally) in candidates {
            var groups = Array(repeating: 0, count: (state.pegCount + 1) * (state.pegCount + 1))
            var worst = 0
            for (other, otherTally) in candidates {
                let result = feedback(candidate, tally, other, otherTally)
                let index = result.exact * (state.pegCount + 1) + result.near
                groups[index] += 1
                worst = max(worst, groups[index])
                if worst > best { break }
            }
            if worst < best {
                best = worst
                choices.removeAll(keepingCapacity: true)
            }
            if worst == best { choices.append(candidate) }
        }
        return .guess(random.pick(choices) ?? randomCode(in: state, random: &random))
    }
}
