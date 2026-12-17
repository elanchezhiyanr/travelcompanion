import Testing
@testable import PlayCore

@Suite("Sea Hunt")
struct SeaHuntTests {
    private func placed(_ variant: String) throws -> SeaHunt.State {
        var state = SeaHunt.start(testSetup(.seaHunt, variant: variant, starting: 1))
        for seat: Seat in [0, 1] {
            let fleet = state.lengths.enumerated().map {
                SeaHunt.Ship(origin: $0.offset * state.size, length: $0.element, horizontal: true)
            }
            try SeaHunt.play(.placeFleet(fleet), by: seat, on: &state)
        }
        return state
    }

    @Test func validationRedactionAndWin() throws {
        var empty = SeaHunt.start(testSetup(.seaHunt))
        let overlap = empty.lengths.map { SeaHunt.Ship(origin: 0, length: $0, horizontal: true) }
        #expect(throws: RuleError.illegal("Place every ship without overlaps")) {
            try SeaHunt.play(.placeFleet(overlap), by: 0, on: &empty)
        }
        #expect(empty.placed == [false, false])
        var state = try placed("classic")
        #expect(SeaHunt.status(of: state) == .turn(1))
        #expect(throws: RuleError.notYourTurn) { try SeaHunt.play(.fire(0), by: 0, on: &state) }
        #expect(throws: RuleError.illegal("Choose a cell on the board")) {
            try SeaHunt.play(.fire(-1), by: 1, on: &state)
        }
        let targets = state.fleets[0].flatMap { $0.cells(size: state.size) }
        let misses = state.shots[1].indices.filter { !targets.contains($0) }
        for (index, cell) in targets.enumerated() {
            try SeaHunt.play(.fire(cell), by: 1, on: &state)
            if state.outcome == nil { try SeaHunt.play(.fire(misses[index]), by: 0, on: &state) }
            if index == 0 {
                #expect(throws: RuleError.illegal("Already fired there")) {
                    try SeaHunt.play(.fire(cell), by: 1, on: &state)
                }
            }
            if index == 4 {
                let publicState = SeaHunt.redacted(state, for: nil)
                #expect(publicState.fleets[0] == [state.fleets[0][0]])
                #expect(publicState.fleets[1].isEmpty)
                #expect(publicState.shots[0][4] == .sunk(5))
                #expect(SeaHunt.redacted(state, for: 0).fleets[0] == state.fleets[0])
                #expect(SeaHunt.redacted(state, for: 1).fleets[0] == publicState.fleets[0])
                #expect(SeaHunt.status(of: publicState) == SeaHunt.status(of: state))
            }
        }
        #expect(state.outcome?.winners == [1])
    }

    @Test func sonarUsesTurnAndStaysPrivate() throws {
        var state = try placed("sonar")
        try SeaHunt.play(.sonar(0), by: 1, on: &state)
        #expect(state.pings[1]?.count == 4)
        #expect(SeaHunt.status(of: state) == .turn(0))
        #expect(SeaHunt.redacted(state, for: 0).pings[1] == nil)
        #expect(SeaHunt.redacted(state, for: nil).pings[1] == nil)
        #expect(SeaHunt.redacted(state, for: 1).pings[1]?.count == 4)
        try SeaHunt.play(.fire(99), by: 0, on: &state)
        #expect(throws: RuleError.illegal("Sonar is unavailable")) {
            try SeaHunt.play(.sonar(0), by: 1, on: &state)
        }
    }

    @Test func salvoCountDropsAfterSinking() throws {
        var state = try placed("salvo")
        #expect(throws: RuleError.illegal("Choose one shot per ship afloat")) {
            try SeaHunt.play(.salvo([0]), by: 1, on: &state)
        }
        #expect(throws: RuleError.illegal("Already fired there")) {
            try SeaHunt.play(.salvo([0, 0, 1, 2, 3]), by: 1, on: &state)
        }
        try SeaHunt.play(.salvo([0, 1, 2, 3, 4]), by: 1, on: &state)
        #expect(state.lastShot == .sunk(5))
        #expect(state.shotCount(for: 0) == 4)
        try SeaHunt.play(.salvo([0, 1, 2, 3]), by: 0, on: &state)
    }

    @Test(arguments: ["classic", "quick", "salvo", "sonar"])
    func setupAndAIMatches(_ variant: String) throws {
        let setup = testSetup(.seaHunt, variant: variant, starting: 1)
        let start = SeaHunt.start(setup)
        #expect(start == SeaHunt.start(setup))
        #expect(start.size == (variant == "quick" ? 8 : 10))
        #expect(start.lengths == (variant == "quick" ? [4, 3, 3, 2] : [5, 4, 3, 3, 2]))
        for level in AILevel.allCases {
            var state = start
            var random = SeededRandom(seed: 11)
            for _ in 0..<205 {
                if state.outcome != nil { break }
                let nextSeat = random.pick(setup.seats.filter { SeaHunt.status(of: state).canAct($0) })
                let seat = try #require(nextSeat)
                let intent = try #require(SeaHunt.aiIntent(for: seat, in: state, level: level, random: &random))
                try SeaHunt.play(intent, by: seat, on: &state)
            }
            #expect(state.outcome?.winners.count == 1)
            #expect(state.outcome?.isDraw == false)
        }
    }
}
