import Foundation

public enum KnowMe: GameRules {
    public static let game = GameID.knowMe

    public struct State: Codable, Sendable, Equatable {
        public var round: Int
        public var rounds: Int
        public var spotlight: Seat
        public var question: KnowMeQuestion?
        public var choices: [Int?]
        public var answered: [Bool]
        public var scores: [Int]
        public var revealing: Bool
        public var outcome: GameOutcome?
        var matches: Int
        var variant: String
        var deck: [Int]
        var random: SeededRandom
    }

    public enum Intent: Codable, Sendable, Equatable {
        case ask(String, [String])
        case answer(Int)
        case guess(Int)
        case next
    }

    public static func start(_ setup: GameSetup) -> State {
        var random = SeededRandom(seed: setup.seed)
        let questions = KnowMeQuestion.deck(for: setup.variant)
        let deck = random.shuffled(Array(questions.indices))
        return State(
            round: 1, rounds: setup.seatCount == 2 ? 8 : setup.seatCount * 3,
            spotlight: setup.startingSeat, question: deck.first.map { questions[$0] },
            choices: Array(repeating: nil, count: setup.seatCount),
            answered: Array(repeating: false, count: setup.seatCount),
            scores: Array(repeating: 0, count: setup.seatCount),
            revealing: false, matches: 0, variant: setup.variant, deck: deck, random: random
        )
    }

    public static func status(of state: State) -> GameStatus {
        if let outcome = state.outcome { return .finished(outcome) }
        if state.question == nil || state.revealing { return .turn(state.spotlight) }
        return .waiting(for: Set(state.answered.indices.filter { !state.answered[$0] }.map { Seat($0) }))
    }

    public static func apply(_ intent: Intent, by seat: Seat, to state: inout State) throws(RuleError) {
        guard status(of: state).canAct(seat) else { throw .notYourTurn }
        switch intent {
        case .ask(let text, let options):
            guard state.question == nil, seat == state.spotlight else { throw .illegal("A question is already set") }
            let question = text.trimmingCharacters(in: .whitespacesAndNewlines)
            let choices = options.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            guard (2...4).contains(choices.count), ([question] + choices).allSatisfy({ (1...120).contains($0.count) }) else {
                throw .illegal("Enter a question and 2 to 4 short options")
            }
            state.question = KnowMeQuestion(text: question, options: choices)
        case .answer(let option):
            guard seat == state.spotlight else { throw .illegal("Only the spotlight player answers") }
            try record(option, by: seat, in: &state)
        case .guess(let option):
            guard seat != state.spotlight else { throw .illegal("Answer for yourself") }
            try record(option, by: seat, in: &state)
        case .next:
            guard state.revealing else { throw .illegal("Finish the current question") }
            if state.round == state.rounds {
                state.outcome = state.scores.count == 2
                    ? .team(succeeded: state.matches >= state.rounds / 2, score: state.matches, of: 2,
                            detail: "\(state.matches) of \(state.rounds) matched")
                    : .ranked(byScores: state.scores, detail: "Knows you best")
                return
            }
            state.spotlight = state.spotlight.next(of: state.scores.count)
            state.round += 1
            state.question = state.variant == "ours" ? nil : KnowMeQuestion.deck(for: state.variant)[state.deck[state.round - 1]]
            state.choices = Array(repeating: nil, count: state.scores.count)
            state.answered = Array(repeating: false, count: state.scores.count)
            state.revealing = false
        }
    }

    private static func record(_ option: Int, by seat: Seat, in state: inout State) throws(RuleError) {
        guard !state.revealing, let question = state.question, question.options.indices.contains(option) else {
            throw .illegal("Choose an available option")
        }
        state.choices[seat.index] = option
        state.answered[seat.index] = true
        guard state.answered.allSatisfy({ $0 }) else { return }
        let answer = state.choices[state.spotlight.index]
        for index in state.choices.indices where index != state.spotlight.index && state.choices[index] == answer {
            state.scores[index] += 1
            state.scores[state.spotlight.index] += 1
            state.matches += 1
        }
        state.revealing = true
    }

    public static func redacted(_ state: State, for viewer: Seat?) -> State {
        var visible = state
        visible.deck = []
        visible.random = SeededRandom(seed: 0)
        if !state.revealing {
            for index in state.choices.indices where index != viewer?.index { visible.choices[index] = nil }
        }
        return visible
    }

    public static func aiIntent(for seat: Seat, in state: State, level: AILevel, random: inout SeededRandom) -> Intent? {
        guard canAct(seat, in: state) else { return nil }
        if state.revealing { return .next }
        guard let question = state.question else {
            let pick = KnowMeQuestion.deck(for: "thisOrThat")[random.int(below: 120)]
            return .ask(pick.text, pick.options)
        }
        let option = random.int(below: question.options.count)
        return seat == state.spotlight ? .answer(option) : .guess(option)
    }
}
