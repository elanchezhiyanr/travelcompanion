import Testing
@testable import PlayCore

@Suite("Code Crack")
struct CodeCrackTests {
    @Test func makerRoundsScoreAndReveal() throws {
        var state = CodeCrack.start(testSetup(.codeCrack, players: 3, starting: 2))
        #expect(CodeCrack.status(of: state) == .turn(2))
        let code = [0, 1, 2, 3]
        #expect(throws: RuleError.notYourTurn) { try CodeCrack.play(.setCode(code), by: 0, on: &state) }
        #expect(throws: RuleError.illegal("Choose a valid code")) {
            try CodeCrack.play(.setCode([0, 0, 2, 3]), by: 2, on: &state)
        }
        try CodeCrack.play(.setCode(code), by: 2, on: &state)
        try CodeCrack.play(.guess(code), by: 0, on: &state)
        #expect(CodeCrack.redacted(state, for: 2).code == code)
        for viewer: Seat? in [nil, 1] {
            let publicState = CodeCrack.redacted(state, for: viewer)
            #expect(publicState.code == nil)
            #expect(publicState.guesses[0].first?.pegs.isEmpty == true)
            #expect(publicState.guesses[0].first?.near == nil)
            #expect(CodeCrack.status(of: publicState) == .waiting(for: [1]))
        }
        for _ in 0..<state.maxGuesses { try CodeCrack.play(.guess([1, 0, 4, 5]), by: 1, on: &state) }
        #expect(state.scores == [10, 0, 14])
        #expect(CodeCrack.status(of: state) == .turn(2))
        #expect(CodeCrack.redacted(state, for: nil).code == code)
        #expect(CodeCrack.redacted(state, for: nil).guesses[1].first?.near == 2)
        try CodeCrack.play(.nextRound, by: 2, on: &state)
        #expect(CodeCrack.status(of: state) == .turn(0))
        #expect(state.guesses.allSatisfy { $0.isEmpty })
        #expect(state.code == nil)
    }

    @Test func repeatedPegsUseMultisetAndRaceTies() throws {
        var state = CodeCrack.start(testSetup(.codeCrack, variant: "race"))
        state.code = [0, 0, 1, 1]
        for seat: Seat in [0, 1] {
            try CodeCrack.play(.guess([0, 1, 0, 0]), by: seat, on: &state)
            #expect(state.guesses[seat.index].last?.exact == 1)
            #expect(state.guesses[seat.index].last?.near == 2)
            try CodeCrack.play(.guess([0, 0, 1, 1]), by: seat, on: &state)
        }
        #expect(state.scores == [2, 2])
        #expect(state.outcome?.isDraw == true)
    }

    @Test func soloFailure() throws {
        var state = CodeCrack.start(testSetup(.codeCrack, players: 1))
        let code = try #require(state.code)
        for _ in 0..<state.maxGuesses {
            try CodeCrack.play(.guess(Array(code.reversed())), by: 0, on: &state)
        }
        #expect(state.outcome?.teamSucceeded == false)
    }

    @Test(arguments: ["classic", "race", "hard"])
    func setupAndAIMatches(_ variant: String) throws {
        let setup = testSetup(.codeCrack, variant: variant, players: 2, starting: 1)
        let start = CodeCrack.start(setup)
        #expect(start == CodeCrack.start(setup))
        #expect(start.pegCount == (variant == "hard" ? 5 : 4))
        #expect(start.colors == (variant == "hard" ? 8 : 6))
        #expect(start.maxGuesses == (variant == "hard" ? 12 : 10))
        #expect(start.allowsRepeats == (variant != "classic"))
        for level in AILevel.allCases {
            var state = start
            var random = SeededRandom(seed: 11)
            for _ in 0..<60 {
                if state.outcome != nil { break }
                let seats = setup.seats.filter { CodeCrack.status(of: state).canAct($0) }
                let nextSeat = random.pick(seats)
                let seat = try #require(nextSeat)
                let intent = try #require(CodeCrack.aiIntent(for: seat, in: state, level: level, random: &random))
                try CodeCrack.play(intent, by: seat, on: &state)
            }
            #expect(state.outcome != nil)
        }
    }
}
