import Testing
@testable import PlayCore

@Suite("Doodle Guess")
struct DoodleGuessTests {
    private let line = DoodleGuess.Stroke(points: [0, 0, 1000, 1000], color: 0, width: 1)

    @Test func variantsAndPromptDeck() {
        #expect(DoodleWords.prompts.count >= 400)
        #expect(Set(DoodleWords.prompts).count == DoodleWords.prompts.count)
        #expect(DoodleWords.prompts.allSatisfy { $0 == $0.lowercased() && (1...2).contains($0.split(separator: " ").count) })
        for (variant, time) in [("classic", 60), ("quick", 30), ("oneLine", 60)] {
            let setup = testSetup(.doodleGuess, variant: variant, players: 3, starting: 2)
            let state = DoodleGuess.start(setup)
            #expect(state == DoodleGuess.start(setup))
            #expect(state.artist == 2 && state.rounds == 6 && state.seconds == time)
            #expect(state.oneLine == (variant == "oneLine"))
        }
    }

    @Test func rejectsInvalidStrokesAndSupportsEditing() throws {
        var state = DoodleGuess.start(testSetup(.doodleGuess, variant: "oneLine"))
        #expect(throws: RuleError.illegal("Only the artist can do that")) { try DoodleGuess.play(.stroke(line), by: 1, on: &state) }
        let old = state
        let invalid = DoodleGuess.Stroke(points: [1001, 0], color: 0, width: 1)
        #expect(throws: RuleError.illegal("That stroke is invalid")) { try DoodleGuess.play(.stroke(invalid), by: 0, on: &state) }
        #expect(state == old)
        try DoodleGuess.play(.stroke(line), by: 0, on: &state)
        let second = DoodleGuess.Stroke(points: [500, 500], color: 5, width: 3)
        try DoodleGuess.play(.stroke(second), by: 0, on: &state)
        #expect(state.strokes == [second])
        try DoodleGuess.play(.undo, by: 0, on: &state)
        #expect(state.strokes.isEmpty)
        try DoodleGuess.play(.stroke(line), by: 0, on: &state)
        try DoodleGuess.play(.clear, by: 0, on: &state)
        #expect(state.strokes.isEmpty)
    }

    @Test func maskingAndScoring() throws {
        var state = DoodleGuess.start(testSetup(.doodleGuess, variant: "quick", players: 3))
        state.word = "paper boat"
        state.wordLength = state.word.count
        for viewer: Seat? in [nil, 1, 2] {
            let visible = DoodleGuess.redacted(state, for: viewer)
            #expect(visible.word == "_____ ____" && visible.wordLength == 10)
            #expect(visible.deck.isEmpty)
            #expect(DoodleGuess.status(of: visible) == .turn(0))
        }
        #expect(DoodleGuess.redacted(state, for: 0).word == "paper boat")
        try DoodleGuess.play(.stroke(line), by: 0, on: &state)
        for guess in 1...9 { try DoodleGuess.play(.guess("Wrong \(guess)", secondsLeft: 5), by: 1, on: &state) }
        #expect(state.recentGuesses.count == 8 && state.recentGuesses.first == "Wrong 2")
        try DoodleGuess.play(.guess(" PAPER   BOATS ", secondsLeft: 90), by: 1, on: &state)
        #expect(throws: RuleError.notYourTurn) { try DoodleGuess.play(.guess("paper boat", secondsLeft: 9), by: 1, on: &state) }
        #expect(state.scores == [1, 4, 0] && !state.revealing)
        try DoodleGuess.play(.guess("paper boat", secondsLeft: -1), by: 2, on: &state)
        #expect(state.scores == [2, 4, 1])
        #expect(state.revealing && state.lastDrawing == [line] && state.lastWord == "paper boat")
        #expect(DoodleGuess.redacted(state, for: nil).word == "paper boat")
        try DoodleGuess.play(.next, by: 0, on: &state)
        #expect(state.round == 2 && state.artist == 1 && state.strokes.isEmpty && state.lastDrawing == [line])
    }

    @Test func awardsTimeUpAndRanking() throws {
        var state = DoodleGuess.start(testSetup(.doodleGuess, players: 3))
        #expect(throws: RuleError.illegal("Finish this drawing first")) { try DoodleGuess.play(.next, by: 0, on: &state) }
        try DoodleGuess.play(.award(1), by: 0, on: &state)
        #expect(state.scores == [1, 1, 0])
        try DoodleGuess.play(.next, by: 0, on: &state)
        #expect(state.revealing && state.round == 1)
        try DoodleGuess.play(.next, by: 0, on: &state)
        for _ in 2...state.rounds {
            let artist = state.artist
            try DoodleGuess.play(.timeUp, by: artist, on: &state)
            try DoodleGuess.play(.next, by: artist, on: &state)
        }
        #expect(state.outcome?.winners == [0, 1])
        #expect(state.outcome?.ranking == [[0, 1], [2]])
        #expect(throws: RuleError.finished) { try DoodleGuess.play(.next, by: state.artist, on: &state) }
    }

    @Test func scorelessRoundsDraw() throws {
        var state = DoodleGuess.start(testSetup(.doodleGuess))
        for _ in 1...state.rounds {
            let artist = state.artist
            try DoodleGuess.play(.timeUp, by: artist, on: &state)
            try DoodleGuess.play(.next, by: artist, on: &state)
        }
        #expect(state.outcome?.isDraw == true)
    }

    @Test(arguments: AILevel.allCases) func computersFinish(level: AILevel) throws {
        let setup = testSetup(.doodleGuess, players: 8)
        var state = DoodleGuess.start(setup)
        var random = SeededRandom(seed: 24)
        for _ in 0..<300 {
            if state.outcome != nil { return }
            let seats = setup.seats.filter { DoodleGuess.canAct($0, in: state) }
            let pick = random.pick(seats)
            let seat = try #require(pick)
            let intent = try #require(DoodleGuess.aiIntent(for: seat, in: state, level: level, random: &random))
            try DoodleGuess.play(intent, by: seat, on: &state)
        }
        Issue.record("Match did not finish")
    }
}
