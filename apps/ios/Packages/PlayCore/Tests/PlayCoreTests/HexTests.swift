import Testing
@testable import PlayCore

@Suite("Hex")
struct HexTests {
    @Test(arguments: [("small", 7), ("classic", 11), ("large", 13)])
    func variantsStartEmptyWithPublicState(_ variant: String, size: Int) {
        let setup = testSetup(.hex, variant: variant, starting: 1)
        let state = Hex.start(setup)
        #expect(state == Hex.start(setup))
        #expect(state.size == size)
        #expect(state.cells == Array(repeating: nil, count: size * size))
        #expect(!state.canSwap)
        #expect(Hex.status(of: state) == .turn(1))
        for viewer: Seat? in [nil, 0, 1] {
            #expect(Hex.redacted(state, for: viewer) == state)
        }
    }

    @Test func rejectsIllegalMovesWithoutMutation() throws {
        var state = Hex.start(testSetup(.hex, variant: "small"))
        let opening = state
        #expect(throws: RuleError.notYourTurn) { try Hex.play(.place(cell: 0), by: 1, on: &state) }
        #expect(throws: RuleError.illegal("No such cell")) { try Hex.apply(.place(cell: -1), by: 0, to: &state) }
        #expect(throws: RuleError.illegal("You can only swap on the second move")) {
            try Hex.apply(.swap, by: 0, to: &state)
        }
        #expect(state == opening)
        try Hex.play(.place(cell: 0), by: 0, on: &state)
        let afterMove = state
        #expect(throws: RuleError.illegal("That cell is taken")) { try Hex.apply(.place(cell: 0), by: 1, to: &state) }
        #expect(state == afterMove)
        try Hex.play(.place(cell: 1), by: 1, on: &state)
        #expect(!state.canSwap)
        #expect(throws: RuleError.illegal("You can only swap on the second move")) {
            try Hex.play(.swap, by: 0, on: &state)
        }
    }

    @Test(arguments: [0, 1], [2, 16])
    func swapReflectsAndRecolours(_ starting: Int, cell: Int) throws {
        var state = Hex.start(testSetup(.hex, variant: "small", starting: starting))
        let first = Seat(starting), second = Seat(1 - starting)
        try Hex.play(.place(cell: cell), by: first, on: &state)
        #expect(state.canSwap)
        try Hex.play(.swap, by: second, on: &state)
        let reflected = (cell % 7) * 7 + cell / 7
        #expect(state.lastCell == reflected)
        #expect(state.cells[reflected] == second.index)
        #expect(state.cells.compactMap { $0 } == [second.index])
        #expect(state.moves == 2)
        #expect(!state.canSwap)
        #expect(state.toMove == first)
    }

    @Test(arguments: [0, 1])
    func connectsBothDirectionsUsingDiagonalNeighbours(_ starting: Int) throws {
        var state = Hex.start(testSetup(.hex, variant: "small", starting: starting))
        let winner = Seat(starting)
        let chain = Array(stride(from: 6, through: 42, by: 6))
        let distractions = [0, 1, 2, 3, 4, 5]
        for (index, cell) in chain.enumerated() {
            try Hex.play(.place(cell: cell), by: winner, on: &state)
            if index < distractions.count {
                #expect(state.outcome == nil)
                try Hex.play(.place(cell: distractions[index]), by: winner.next(of: 2), on: &state)
            }
        }
        #expect(state.winningPath == (starting == 0 ? chain : Array(chain.reversed())))
        #expect(state.outcome?.winners == [winner])
        #expect(state.outcome?.detail == "Connected")
        #expect(Hex.redacted(state, for: nil) == state)
        #expect(throws: RuleError.finished) { try Hex.play(.place(cell: 48), by: winner, on: &state) }
    }

    @Test(arguments: AILevel.allCases)
    func computerOnlySwapsNearCentreAndReturnsLegalMoves(_ level: AILevel) throws {
        var state = Hex.start(testSetup(.hex, variant: "large"))
        var random = SeededRandom(seed: 7)
        #expect(Hex.aiIntent(for: 1, in: state, level: level, random: &random) == nil)
        try Hex.play(.place(cell: 84), by: 0, on: &state)
        #expect(Hex.aiIntent(for: 1, in: state, level: level, random: &random) == .swap)
        state = Hex.start(testSetup(.hex, variant: "large"))
        try Hex.play(.place(cell: 0), by: 0, on: &state)
        let move = try #require(Hex.aiIntent(for: 1, in: state, level: level, random: &random))
        #expect(move != .swap)
        try Hex.play(move, by: 1, on: &state)
    }

    @Test func computerTakesImmediateWin() {
        var state = Hex.start(testSetup(.hex, variant: "small"))
        for row in 0..<6 {
            state.cells[row * 7] = 0
        }
        var random = SeededRandom(seed: 1)
        #expect(Hex.aiIntent(for: 0, in: state, level: .medium, random: &random) == .place(cell: 42))
        #expect(Hex.aiIntent(for: 0, in: state, level: .hard, random: &random) == .place(cell: 42))
    }

    @Test(arguments: ["small", "classic", "large"])
    func randomGameFinishesWithoutADraw(_ variant: String) throws {
        var state = Hex.start(testSetup(.hex, variant: variant))
        var random = SeededRandom(seed: 42)
        for _ in 0...state.cells.count where state.outcome == nil {
            let seat = state.toMove
            let move = try #require(Hex.aiIntent(for: seat, in: state, level: .easy, random: &random))
            try Hex.play(move, by: seat, on: &state)
        }
        #expect(state.outcome?.isDraw == false)
        #expect(!state.winningPath.isEmpty)
    }
}
