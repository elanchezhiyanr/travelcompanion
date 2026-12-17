import Foundation

public enum DoodleGuess: GameRules {
    public static let game = GameID.doodleGuess

    public struct Stroke: Codable, Sendable, Equatable {
        public var points: [UInt16]
        public var color: UInt8
        public var width: UInt8

        public init(points: [UInt16], color: UInt8, width: UInt8) {
            self.points = points
            self.color = color
            self.width = width
        }
    }

    public struct State: Codable, Sendable, Equatable {
        public var round: Int
        public var rounds: Int
        public var artist: Seat
        public var word: String
        public var wordLength: Int
        public var seconds: Int
        public var oneLine: Bool
        public var strokes: [Stroke]
        public var lastDrawing: [Stroke]
        public var lastWord: String
        public var correct: [Seat]
        public var recentGuesses: [String]
        public var scores: [Int]
        public var revealing: Bool
        var hasAward: Bool
        public var outcome: GameOutcome?
        var deck: [Int]
        var random: SeededRandom
    }

    public enum Intent: Codable, Sendable, Equatable {
        case stroke(Stroke)
        case undo
        case clear
        case guess(String, secondsLeft: Int)
        case award(Seat)
        case timeUp
        case next
    }

    public static func start(_ setup: GameSetup) -> State {
        var random = SeededRandom(seed: setup.seed)
        let deck = random.shuffled(Array(DoodleWords.prompts.indices))
        let word = DoodleWords.prompts[deck[0]]
        return State(
            round: 1, rounds: setup.seatCount * 2, artist: setup.startingSeat, word: word, wordLength: word.count,
            seconds: setup.variant == "quick" ? 30 : 60, oneLine: setup.variant == "oneLine",
            strokes: [], lastDrawing: [], lastWord: "", correct: [], recentGuesses: [],
            scores: Array(repeating: 0, count: setup.seatCount), revealing: false, hasAward: false, deck: deck, random: random
        )
    }

    public static func status(of state: State) -> GameStatus {
        if let outcome = state.outcome { return .finished(outcome) }
        return .turn(state.artist)
    }

    public static func canAct(_ seat: Seat, in state: State) -> Bool {
        guard state.outcome == nil, state.scores.indices.contains(seat.index) else { return false }
        return seat == state.artist || (!state.revealing && !state.correct.contains(seat))
    }

    public static func apply(_ intent: Intent, by seat: Seat, to state: inout State) throws(RuleError) {
        guard canAct(seat, in: state) else { throw .notYourTurn }
        if case .guess(let guess, let secondsLeft) = intent {
            guard seat != state.artist else { throw .illegal("The artist already knows the word") }
            let trimmed = guess.trimmingCharacters(in: .whitespacesAndNewlines)
            guard (1...100).contains(trimmed.count) else { throw .illegal("Enter a short guess") }
            if normalized(trimmed) == normalized(state.word) {
                score(seat, points: 1 + min(max(secondsLeft, 0), state.seconds) / 10, in: &state)
            } else {
                state.recentGuesses = Array((state.recentGuesses + [trimmed]).suffix(8))
            }
            return
        }

        guard seat == state.artist else { throw .illegal("Only the artist can do that") }
        if case .next = intent {
            guard state.revealing || state.hasAward else { throw .illegal("Finish this drawing first") }
            if !state.revealing {
                reveal(&state)
            } else {
                advanceRound(&state)
            }
            return
        }
        guard !state.revealing else { throw .illegal("This drawing is finished") }

        switch intent {
        case .stroke(let stroke):
            guard (2...800).contains(stroke.points.count), stroke.points.count.isMultiple(of: 2),
                  stroke.points.allSatisfy({ $0 <= 1000 }), stroke.color < 6, (1...3).contains(stroke.width) else {
                throw .illegal("That stroke is invalid")
            }
            guard state.oneLine || state.strokes.count < 300 else { throw .illegal("Undo a stroke to keep drawing") }
            if state.oneLine { state.strokes = [stroke] } else { state.strokes.append(stroke) }
        case .undo:
            _ = state.strokes.popLast()
        case .clear:
            state.strokes.removeAll()
        case .award(let winner):
            guard winner != seat, canAct(winner, in: state) else { throw .illegal("Choose a player who hasn't guessed it") }
            state.hasAward = true
            score(winner, points: 1, in: &state)
        case .timeUp:
            reveal(&state)
        case .guess, .next:
            break
        }
    }

    private static func normalized(_ word: String) -> String {
        let cleaned = word.lowercased().split(whereSeparator: \.isWhitespace).joined(separator: " ")
        return cleaned.hasSuffix("s") ? String(cleaned.dropLast()) : cleaned
    }

    private static func score(_ seat: Seat, points: Int, in state: inout State) {
        state.correct.append(seat)
        state.scores[seat.index] += points
        state.scores[state.artist.index] += 1
        if state.correct.count == state.scores.count - 1 { reveal(&state) }
    }

    private static func reveal(_ state: inout State) {
        state.revealing = true
        state.lastDrawing = state.strokes
        state.lastWord = state.word
    }

    private static func advanceRound(_ state: inout State) {
        if state.round == state.rounds {
            state.outcome = .ranked(byScores: state.scores, detail: "Best artist and guesser")
            return
        }
        state.artist = state.artist.next(of: state.scores.count)
        state.word = DoodleWords.prompts[state.deck[state.round]]
        state.wordLength = state.word.count
        state.round += 1
        state.strokes = []
        state.correct = []
        state.recentGuesses = []
        state.revealing = false
        state.hasAward = false
    }

    public static func redacted(_ state: State, for viewer: Seat?) -> State {
        var visible = state
        visible.deck = []
        visible.random = SeededRandom(seed: 0)
        if !state.revealing, viewer != state.artist {
            visible.word = String(state.word.map { $0 == " " ? " " : "_" })
        }
        return visible
    }

    public static func aiIntent(for seat: Seat, in state: State, level: AILevel, random: inout SeededRandom) -> Intent? {
        guard canAct(seat, in: state) else { return nil }
        if seat == state.artist { return state.revealing ? .next : .timeUp }
        let chance = switch level {
        case .easy: 0.15
        case .medium: 0.35
        case .hard: 0.65
        }
        let correct = random.chance(chance)
        return .guess(correct ? state.word : (random.pick(DoodleWords.prompts) ?? "kite"),
                      secondsLeft: random.int(in: 0...state.seconds))
    }
}
