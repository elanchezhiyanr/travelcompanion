import Testing
@testable import PlayCore

@Suite("Tray Hockey")
struct TrayHockeyTests {
    @Test(arguments: ["classic", "twoPucks", "narrow"])
    func startsDeterministically(variant: String) {
        let setup = testSetup(.trayHockey, variant: variant, starting: 1)
        let state = TrayHockey.start(setup)
        #expect(state == TrayHockey.start(setup))
        #expect(state.pucks.count == (variant == "twoPucks" ? 2 : 1))
        #expect(state.goalWidth == (variant == "narrow" ? 0.26 : 0.36))
        #expect(state.pucks.allSatisfy { $0.position.y < TrayHockey.height / 2 })
        #expect(state.scores == [0, 0])
        #expect(state.serveTimer == 1.2)
        #expect(TrayHockey.status(of: state) == .live)
        for viewer: Seat? in [nil, 0, 1] {
            #expect(TrayHockey.redacted(state, for: viewer) == state)
        }
    }

    @Test func clampsTargetsAndRejectsInvalidMoves() throws {
        var state = TrayHockey.start(testSetup(.trayHockey))
        try TrayHockey.play(.move(x: 1.5, y: 0), by: 0, on: &state)
        try TrayHockey.play(.move(x: -1, y: 2), by: 1, on: &state)
        #expect(abs(state.targets[0].x - 0.94) < 1e-9)
        #expect(abs(state.targets[0].y - 0.86) < 1e-9)
        #expect(state.targets[1] == .init(x: 0.06, y: 0.74))
        let before = state
        #expect(throws: RuleError.notYourTurn) { try TrayHockey.play(.move(x: 0, y: 0), by: 2, on: &state) }
        #expect(throws: RuleError.illegal("Invalid mallet position")) {
            try TrayHockey.play(.move(x: .nan, y: 0), by: 0, on: &state)
        }
        #expect(state == before)
        TrayHockey.advance(&state, by: 0.05)
        #expect(state.mallets[0].position.x > before.mallets[0].position.x)
        #expect(state.mallets[0].position.x <= before.mallets[0].position.x + 0.201)
    }

    @Test func goalPauseAndFirstToSeven() throws {
        var state = TrayHockey.start(testSetup(.trayHockey, variant: "twoPucks"))
        for goal in 1...7 {
            state.serveTimer = 0
            state.pucks[1] = .init(position: .init(x: 0.5, y: 0.01), velocity: .init(x: 0, y: -2))
            TrayHockey.advance(&state, by: 0.02)
            #expect(state.scores == [goal, 0])
            #expect(state.lastGoalBy == 0)
            if goal < 7 {
                #expect(state.serveTimer == 1.2)
                #expect(state.pucks.allSatisfy { $0.position.y < TrayHockey.height / 2 })
                #expect(TrayHockey.status(of: state) == .live)
            }
        }
        #expect(TrayHockey.status(of: state).outcome?.winners == [0])
        #expect(TrayHockey.status(of: state).outcome?.scores == [7, 0])
        #expect(throws: RuleError.finished) { try TrayHockey.play(.move(x: 0.5, y: 1), by: 0, on: &state) }
    }

    @Test func bouncesOutsideNarrowGoalAndReservesStuckPuck() {
        var state = TrayHockey.start(testSetup(.trayHockey, variant: "narrow"))
        state.serveTimer = 0
        state.pucks[0] = .init(position: .init(x: 0.65, y: 0.04), velocity: .init(x: 0, y: -3.2))
        TrayHockey.advance(&state, by: 0.02)
        #expect(state.pucks[0].velocity.y > 0)
        #expect(state.scores == [0, 0])
        state.pucks[0] = .init(position: .init(x: 0.04, y: 0.04))
        for _ in 0..<90 { TrayHockey.advance(&state, by: 0.05) }
        #expect(state.pucks[0].position.x == 0.5)
        #expect(TrayHockey.status(of: state) == .live)
    }

    @Test func malletTransfersMomentum() {
        var state = TrayHockey.start(testSetup(.trayHockey))
        state.serveTimer = 0
        state.pucks[0] = .init(position: .init(x: 0.5, y: 1.27))
        state.targets[0] = .init(x: 0.5, y: 1)
        TrayHockey.advance(&state, by: 0.05)
        #expect(state.hits > 0)
        #expect(state.pucks[0].velocity.y < 0)
        #expect(abs(state.pucks[0].velocity.y) <= 3.2)
    }

    @Test(arguments: AILevel.allCases)
    func computersSendLegalMoves(level: AILevel) throws {
        var state = TrayHockey.start(testSetup(.trayHockey))
        var random = SeededRandom(seed: 11)
        for seat in [Seat(0), Seat(1)] {
            let intent = try #require(TrayHockey.aiIntent(for: seat, in: state, level: level, random: &random))
            try TrayHockey.play(intent, by: seat, on: &state)
        }
    }

    @Test(arguments: ["classic", "narrow", "twoPucks"])
    func seededComputerMatchFinishes(variant: String) throws {
        var state = TrayHockey.start(testSetup(.trayHockey, variant: variant, starting: 1))
        var random = SeededRandom(seed: 17)
        for _ in 0..<36_000 {
            if TrayHockey.status(of: state).isFinished { break }
            for seat in [Seat(0), Seat(1)] {
                let level: AILevel = seat == 0 ? .hard : .easy
                let intent = try #require(TrayHockey.aiIntent(for: seat, in: state, level: level, random: &random))
                try TrayHockey.play(intent, by: seat, on: &state)
            }
            TrayHockey.advance(&state, by: 1.0 / 60)
        }
        #expect(TrayHockey.status(of: state).isFinished, "Final score: \(state.scores)")
    }
}
