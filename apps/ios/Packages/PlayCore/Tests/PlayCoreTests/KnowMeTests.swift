import Testing
@testable import PlayCore

@Suite("Know Me")
struct KnowMeTests {
    @Test func decksAndStarter() {
        for (variant, count, optionCount) in [("thisOrThat", 120, 2), ("habits", 100, 3), ("deep", 80, 3)] {
            let deck = KnowMeQuestion.deck(for: variant)
            #expect(deck.count >= count)
            #expect(Set(deck.map(\.text)).count == deck.count)
            #expect(deck.allSatisfy { ($0.options.count == optionCount || ($0.options.count == 4 && optionCount == 3)) })
            let setup = testSetup(.knowMe, variant: variant, players: 3, starting: 1)
            let state = KnowMe.start(setup)
            #expect(KnowMe.start(setup) == state)
            #expect(state.question != nil && state.spotlight == 1 && state.rounds == 9)
        }
        #expect(KnowMeQuestion.deck(for: "ours").isEmpty)
    }

    @Test func customQuestionValidationAndPrivacy() throws {
        var state = KnowMe.start(testSetup(.knowMe, variant: "ours", players: 3, starting: 2))
        #expect(KnowMe.status(of: state) == .turn(2))
        #expect(throws: RuleError.notYourTurn) { try KnowMe.play(.ask("Place?", ["Beach", "Hill"]), by: 1, on: &state) }
        #expect(throws: RuleError.illegal("Enter a question and 2 to 4 short options")) {
            try KnowMe.play(.ask("Place?", ["Beach", " "]), by: 2, on: &state)
        }
        #expect(state.question == nil)
        try KnowMe.play(.ask(" Place? ", [" Beach ", "Hill"]), by: 2, on: &state)
        #expect(state.question == KnowMeQuestion(text: "Place?", options: ["Beach", "Hill"]))
        #expect(throws: RuleError.illegal("Choose an available option")) {
            try KnowMe.play(.answer(5), by: 2, on: &state)
        }
        #expect(throws: RuleError.illegal("Only the spotlight player answers")) {
            try KnowMe.play(.answer(0), by: 0, on: &state)
        }
        try KnowMe.play(.answer(0), by: 2, on: &state)
        try KnowMe.play(.guess(0), by: 0, on: &state)
        for viewer: Seat? in [nil, 1] {
            let visible = KnowMe.redacted(state, for: viewer)
            #expect(visible.choices == [nil, nil, nil])
            #expect(visible.answered == [true, false, true])
            #expect(KnowMe.status(of: visible) == KnowMe.status(of: state))
        }
        #expect(KnowMe.redacted(state, for: 0).choices == [0, nil, nil])
        try KnowMe.play(.guess(1), by: 1, on: &state)
        #expect(KnowMe.redacted(state, for: nil).choices == [0, 1, 0])
        #expect(state.scores == [1, 0, 1])
        try KnowMe.play(.next, by: 2, on: &state)
        #expect(state.round == 2 && state.spotlight == 0 && state.question == nil)
    }

    @Test(arguments: [0, 4, 8]) func couplesResults(matches: Int) throws {
        var state = KnowMe.start(testSetup(.knowMe))
        for round in 1...state.rounds {
            let seat = state.spotlight
            try KnowMe.play(.answer(0), by: seat, on: &state)
            try KnowMe.play(.guess(round <= matches ? 0 : 1), by: seat.next(of: 2), on: &state)
            try KnowMe.play(.next, by: seat, on: &state)
        }
        #expect(state.outcome?.teamSucceeded == (matches >= 4))
        #expect(state.outcome?.teamScore == matches)
        #expect(state.outcome?.detail == "\(matches) of 8 matched")
    }

    @Test func multiplayerWinnerAndDraw() throws {
        for perfect in [true, false] {
            var state = KnowMe.start(testSetup(.knowMe, players: 3))
            for _ in 1...state.rounds {
                let spotlight = state.spotlight
                try KnowMe.play(.answer(0), by: spotlight, on: &state)
                for guesser: Seat in [0, 1, 2] where guesser != spotlight {
                    try KnowMe.play(.guess(perfect && guesser == 0 ? 0 : 1), by: guesser, on: &state)
                }
                try KnowMe.play(.next, by: spotlight, on: &state)
            }
            #expect(state.outcome?.scores == (perfect ? [6, 3, 3] : [0, 0, 0]))
            #expect(state.outcome?.isDraw == !perfect)
            #expect(state.outcome?.winners == (perfect ? [0] : []))
        }
    }

    @Test(arguments: AILevel.allCases, ["thisOrThat", "habits", "deep", "ours"])
    func computersFinish(level: AILevel, variant: String) throws {
        var state = KnowMe.start(testSetup(.knowMe, variant: variant, players: 8, starting: 5))
        var random = SeededRandom(seed: 8)
        var questions: Set<String> = []
        for _ in 0..<250 {
            let candidates: [Seat]
            switch KnowMe.status(of: state) {
            case .finished:
                #expect(variant == "ours" || questions.count == state.rounds)
                return
            case .turn(let seat):
                candidates = [seat]
                if state.revealing, let question = state.question { questions.insert(question.text) }
            case .waiting(let seats): candidates = seats.sorted()
            case .live:
                Issue.record("Unexpected live state")
                return
            }
            let pick = random.pick(candidates)
            let seat = try #require(pick)
            let intent = try #require(KnowMe.aiIntent(for: seat, in: state, level: level, random: &random))
            try KnowMe.play(intent, by: seat, on: &state)
        }
        Issue.record("Match did not finish")
    }
}
