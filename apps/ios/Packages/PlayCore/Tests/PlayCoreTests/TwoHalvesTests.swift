import Testing
@testable import PlayCore

@Suite("Two Halves")
struct TwoHalvesTests {
    @Test(arguments: ["maze", "panel", "spot"])
    func deterministicVariantsAndSeatRedaction(variant: String) {
        let setup = testSetup(.twoHalves, variant: variant, starting: 1)
        let state = TwoHalves.start(setup)
        #expect(state == TwoHalves.start(setup))
        #expect(state.doer == 1)
        let guide = TwoHalves.redacted(state, for: state.guide)
        let doer = TwoHalves.redacted(state, for: state.doer)
        #expect(guide.random == nil && doer.random == nil)
        #expect(guide.answer == nil && doer.answer == nil)
        #expect(TwoHalves.redacted(state, for: nil) == state)
        #expect(TwoHalves.status(of: guide) == TwoHalves.status(of: state))
        #expect(TwoHalves.status(of: doer) == TwoHalves.status(of: state))
        switch state.variant {
        case .maze:
            #expect(guide.walls.count == 25 && guide.exit == 24)
            #expect(doer.walls.isEmpty && doer.exit == nil)
            #expect(doer.visited == [0])
            #expect(TwoHalves.status(of: state) == .turn(1))
        case .panel:
            #expect(doer.wires.count == 3 && doer.serial?.count == 4)
            #expect(guide.wires.isEmpty && guide.serial == nil)
            #expect(guide.manual.count == 3 && doer.manual.isEmpty)
        case .spot:
            #expect(guide.grids[1].isEmpty && doer.grids[0].isEmpty)
            #expect(guide.grids[0].count == 16 && doer.grids[1].count == 16)
            #expect(TwoHalves.status(of: state) == .waiting(for: [0, 1]))
        }
    }

    @Test func mazeRevealsOnlyBumpedWallsAndSwapsRolesAtExit() throws {
        var state = TwoHalves.start(testSetup(.twoHalves))
        #expect(throws: RuleError.notYourTurn) { try TwoHalves.play(.step(.up), by: 1, on: &state) }
        try TwoHalves.play(.step(.up), by: 0, on: &state)
        #expect(state.mistakes == 1)
        #expect(state.position == 0)
        #expect(TwoHalves.redacted(state, for: 0).bumped[0] == TwoHalves.Direction.up.wall)
        var random = SeededRandom(seed: 28)
        for _ in 0..<120 where state.cleared == 0 && state.outcome == nil {
            let seat = state.doer
            let move = try #require(TwoHalves.aiIntent(for: seat, in: state, level: .hard, random: &random))
            if case .step(let direction) = move, state.walls[state.position] & direction.wall == 0 {
                try TwoHalves.play(move, by: seat, on: &state)
            }
        }
        #expect(state.cleared == 1)
        #expect(state.doer == 1)
        #expect(state.mistakes == 1)
        #expect(state.visited == [0])
    }

    @Test func generatedPanelHasOneFirstMatchAndWrongCutPersists() throws {
        for seed in 0..<30 {
            var state = TwoHalves.start(testSetup(.twoHalves, variant: "panel", seed: UInt64(seed)))
            for difficulty in 0..<8 {
                let serial = try #require(state.serial)
                let correct = try #require(state.manual.compactMap { $0.wire(in: state.wires, serial: serial) }.first)
                #expect(state.answer == correct)
                #expect(state.wires.count == min(3 + difficulty, 6))
                #expect(state.wires.indices.contains(correct))
                let seat = state.doer
                if difficulty == 0 {
                    let wrong = (correct + 1) % state.wires.count
                    try TwoHalves.play(.cut(wrong), by: seat, on: &state)
                    #expect(state.cutWires == [wrong])
                    #expect(state.mistakes == 1)
                    #expect(throws: RuleError.illegal("That wire is already cut")) {
                        try TwoHalves.play(.cut(wrong), by: seat, on: &state)
                    }
                }
                try TwoHalves.play(.cut(correct), by: seat, on: &state)
                #expect(state.cleared == difficulty + 1)
                #expect(state.doer != seat)
                #expect(state.cutWires.isEmpty)
            }
        }
    }

    @Test func spotHasOneDifferenceAndEndsAfterThreeMistakes() throws {
        var state = TwoHalves.start(testSetup(.twoHalves, variant: "spot"))
        #expect(throws: RuleError.illegal("No such tile")) { try TwoHalves.play(.pick(-1), by: 0, on: &state) }
        #expect(state.mistakes == 0)
        let differences = state.grids[0].indices.filter { state.grids[0][$0] != state.grids[1][$0] }
        #expect(differences.count == 1)
        #expect(differences.first == state.answer)
        try TwoHalves.play(.pick(try #require(state.answer)), by: 1, on: &state)
        let wrong = (try #require(state.answer) + 1) % state.grids[0].count
        for seat in [Seat(0), Seat(1), Seat(0)] {
            try TwoHalves.play(.pick(wrong), by: seat, on: &state)
        }
        #expect(TwoHalves.status(of: state).outcome == .team(succeeded: true, score: 1, of: 2, detail: "Cleared 1 puzzles"))
        #expect(throws: RuleError.finished) { try TwoHalves.play(.pick(wrong), by: 1, on: &state) }
    }

    @Test(arguments: ["maze", "panel", "spot"], AILevel.allCases)
    func seededComputersPlayToEnd(variant: String, level: AILevel) throws {
        var state = TwoHalves.start(testSetup(.twoHalves, variant: variant))
        var random = SeededRandom(seed: 43)
        for _ in 0..<1200 {
            if TwoHalves.status(of: state).isFinished { break }
            let seat = state.variant == .spot ? Seat(random.int(below: 2)) : state.doer
            let move = try #require(TwoHalves.aiIntent(for: seat, in: state, level: level, random: &random))
            try TwoHalves.play(move, by: seat, on: &state)
        }
        #expect(state.mistakes == 3)
        #expect(state.outcome?.teamScore == state.cleared)
        #expect(state.outcome?.teamSucceeded == (state.cleared > 0))
    }
}
