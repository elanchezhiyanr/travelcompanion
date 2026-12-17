import Testing
@testable import PlayCore

@Suite("Ludo")
struct LudoTests {
    @Test func startingSeatVariantsAndPublicState() {
        for variant in ["classic", "quick", "teams"] {
            let setup = testSetup(.ludo, variant: variant, players: variant == "teams" ? 4 : 2, starting: 1)
            let state = Ludo.start(setup)
            #expect(state == Ludo.start(setup))
            #expect(Ludo.status(of: state) == .turn(1))
            #expect(state.tokens.allSatisfy { $0 == Array(repeating: -1, count: variant == "quick" ? 2 : 4) })
            #expect(state.corners == (variant == "teams" ? [0, 1, 2, 3] : [0, 2]))
            #expect(state.teams == (variant == "teams"))
            #expect(Ludo.redacted(state, for: nil) == state)
            #expect(Ludo.redacted(state, for: 0) == state)
        }
        #expect(Ludo.start(testSetup(.ludo, players: 3)).corners == [0, 1, 2])
    }

    @Test func rejectsWrongTurnPhaseAndToken() throws {
        var state = Ludo.start(testSetup(.ludo, variant: "quick"))
        #expect(throws: RuleError.notYourTurn) { try Ludo.play(.roll, by: 1, on: &state) }
        #expect(throws: RuleError.illegal("Roll first")) { try Ludo.play(.move(token: 0), by: 0, on: &state) }
        state.random = randomRolling(1)
        try Ludo.play(.roll, by: 0, on: &state)
        let before = state
        #expect(throws: RuleError.illegal("That token can't move")) { try Ludo.play(.move(token: -1), by: 0, on: &state) }
        #expect(state == before)
        try Ludo.play(.move(token: 0), by: 0, on: &state)
        #expect(state.tokens[0][0] == 0 && state.toMove == 1)
    }

    @Test func thirdSixAndNoLegalMovePass() throws {
        var state = Ludo.start(testSetup(.ludo))
        state.sixes = 2
        state.random = randomRolling(6)
        try Ludo.play(.roll, by: 0, on: &state)
        #expect(state.lastRoll == 6 && state.lastEvent == .passed && state.toMove == 1)
        #expect(state.tokens[0] == [-1, -1, -1, -1])
        state.random = randomRolling(1)
        try Ludo.play(.roll, by: 1, on: &state)
        #expect(state.lastRoll == 1 && state.lastEvent == .passed && state.toMove == 0)
    }

    @Test func captureGrantsRollAndSafeSquaresProtect() throws {
        var state = Ludo.start(testSetup(.ludo))
        state.tokens[0][0] = 2
        state.tokens[1][0] = 30
        state.phase = .moving
        state.lastRoll = 2
        try Ludo.play(.move(token: 0), by: 0, on: &state)
        #expect(state.tokens[1][0] == -1)
        #expect(state.lastEvent == .captured(by: 0, victim: 1))
        #expect(state.toMove == 0 && state.phase == .rolling)

        state.tokens[0][0] = 6
        state.tokens[1][0] = 34
        state.phase = .moving
        try Ludo.play(.move(token: 0), by: 0, on: &state)
        #expect(state.tokens[1][0] == 34 && state.toMove == 1)
    }

    @Test func exactHomeAndTeamFinalRanking() throws {
        var solo = Ludo.start(testSetup(.ludo, variant: "quick"))
        solo.tokens[0] = [57, 56]
        solo.phase = .moving
        solo.lastRoll = 2
        #expect(throws: RuleError.illegal("That token can't move")) { try Ludo.play(.move(token: 1), by: 0, on: &solo) }
        solo.lastRoll = 1
        try Ludo.play(.move(token: 1), by: 0, on: &solo)
        #expect(solo.outcome == .winner(0, of: 2, detail: "All tokens home"))

        var team = Ludo.start(testSetup(.ludo, variant: "teams", players: 4))
        team.tokens[0] = [57, 57, 57, 56]
        team.phase = .moving
        team.lastRoll = 1
        try Ludo.play(.move(token: 3), by: 0, on: &team)
        #expect(team.outcome == nil && team.toMove == 1)
        team.toMove = 2
        team.tokens[2] = [57, 57, 57, 56]
        team.phase = .moving
        try Ludo.play(.move(token: 3), by: 2, on: &team)
        #expect(team.outcome?.ranking == [[0, 2], [1, 3]])
    }

    @Test(arguments: AILevel.allCases)
    func computerPlaysAFullGame(level: AILevel) throws {
        var state = Ludo.start(testSetup(.ludo, players: 4))
        var random = SeededRandom(seed: 141)
        for _ in 0..<10_000 {
            guard case .turn(let current) = Ludo.status(of: state) else { break }
            let intent = try #require(Ludo.aiIntent(for: current, in: state, level: level, random: &random))
            try Ludo.play(intent, by: current, on: &state)
        }
        #expect(state.outcome?.winners.count == 1)
        #expect(state.outcome?.isDraw == false)
    }

    private func randomRolling(_ value: Int) -> SeededRandom {
        for seed in UInt64(0)... {
            var random = SeededRandom(seed: seed)
            if random.roll() == value { return SeededRandom(seed: seed) }
        }
        preconditionFailure("No matching die roll")
    }
}
