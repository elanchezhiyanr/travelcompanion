import Testing
@testable import PlayCore

@Suite("Grid of Grids")
struct GridOfGridsTests {
    @Test(arguments: ["classic", "majority", "reverse"])
    func variantsStartEmptyWithPublicState(_ variant: String) {
        let setup = testSetup(.gridOfGrids, variant: variant, starting: 1)
        let state = GridOfGrids.start(setup)
        #expect(state == GridOfGrids.start(setup))
        #expect(state.variant == variant)
        #expect(state.cells == Array(repeating: nil, count: 81))
        #expect(state.boardWinner == Array(repeating: nil, count: 9))
        #expect(state.forcedBoard == nil)
        #expect(GridOfGrids.status(of: state) == .turn(1))
        for viewer: Seat? in [nil, 0, 1] {
            #expect(GridOfGrids.redacted(state, for: viewer) == state)
        }
    }

    @Test func forcedBoardsAndInvalidMoves() throws {
        var state = GridOfGrids.start(testSetup(.gridOfGrids))
        #expect(throws: RuleError.notYourTurn) {
            try GridOfGrids.play(.mark(board: 0, cell: 0), by: 1, on: &state)
        }
        let opening = state
        #expect(throws: RuleError.illegal("No such square")) {
            try GridOfGrids.apply(.mark(board: 0, cell: Int.max), by: 0, to: &state)
        }
        #expect(state == opening)
        try GridOfGrids.play(.mark(board: 4, cell: 4), by: 0, on: &state)
        #expect(state.forcedBoard == 4)
        #expect(state.lastMove == 40)
        let afterMove = state
        #expect(throws: RuleError.illegal("Play in the highlighted board")) {
            try GridOfGrids.play(.mark(board: 0, cell: 0), by: 1, on: &state)
        }
        #expect(throws: RuleError.illegal("That square is taken")) {
            try GridOfGrids.apply(.mark(board: 4, cell: 4), by: 1, to: &state)
        }
        #expect(state == afterMove)
        try GridOfGrids.play(.mark(board: 4, cell: 6), by: 1, on: &state)
        #expect(state.forcedBoard == 6)
        #expect(state.cells[42] == 1)
    }

    @Test(arguments: ["classic", "majority", "reverse"])
    func lineDependsOnVariant(_ variant: String) throws {
        var state = GridOfGrids.start(testSetup(.gridOfGrids, variant: variant))
        state.boardWinner[0] = 0
        state.boardWinner[1] = 0
        state.cells[18] = 0
        state.cells[19] = 0
        try GridOfGrids.play(.mark(board: 2, cell: 2), by: 0, on: &state)
        #expect(state.boardWinner[2] == 0)
        #expect(state.forcedBoard == nil)
        if variant == "majority" {
            #expect(state.winningBoards.isEmpty)
            #expect(GridOfGrids.status(of: state) == .turn(1))
        } else {
            let winner: Seat = variant == "reverse" ? 1 : 0
            #expect(state.winningBoards == [0, 1, 2])
            #expect(state.outcome?.winners == [winner])
            #expect(state.outcome?.detail == "Three boards in a line")
            #expect(throws: RuleError.finished) {
                try GridOfGrids.play(.mark(board: 3, cell: 0), by: 1, on: &state)
            }
        }
    }

    @Test(arguments: ["classic", "majority", "reverse"], [false, true])
    func finalDeadBoardSettlesTheGame(_ variant: String, tied: Bool) throws {
        var state = GridOfGrids.start(testSetup(.gridOfGrids, variant: variant))
        state.boardWinner = [0, 1, 0, 1, 0, 1, 2, tied ? 2 : 0, nil]
        state.cells.replaceSubrange(72..<81, with: [0, 1, 0, 0, 1, 1, 1, 0, nil])
        try GridOfGrids.play(.mark(board: 8, cell: 8), by: 0, on: &state)
        #expect(state.boardWinner[8] == 2)
        #expect(state.outcome?.scores == [tied ? 3 : 4, 3])
        #expect(state.outcome?.isDraw == (tied || variant == "reverse"))
        if !tied && variant != "reverse" {
            #expect(state.outcome?.winners == [0])
            #expect(state.outcome?.detail == "Most boards")
        }
    }

    @Test func mediumWinsSmallBoardBeforeBlocking() throws {
        var state = GridOfGrids.start(testSetup(.gridOfGrids))
        state.forcedBoard = 4
        state.cells.replaceSubrange(36..<42, with: [0, 0, nil, 1, 1, nil])
        var random = SeededRandom(seed: 1)
        #expect(GridOfGrids.aiIntent(for: 0, in: state, level: .medium, random: &random) == .mark(board: 4, cell: 2))
        state.cells[37] = nil
        #expect(GridOfGrids.aiIntent(for: 0, in: state, level: .medium, random: &random) == .mark(board: 4, cell: 5))
    }

    @Test(arguments: AILevel.allCases)
    func computerReturnsLegalMoves(_ level: AILevel) throws {
        var state = GridOfGrids.start(testSetup(.gridOfGrids, starting: 1))
        var random = SeededRandom(seed: 2)
        #expect(GridOfGrids.aiIntent(for: 0, in: state, level: level, random: &random) == nil)
        let move = try #require(GridOfGrids.aiIntent(for: 1, in: state, level: level, random: &random))
        try GridOfGrids.play(move, by: 1, on: &state)
        #expect(state.forcedBoard != nil)
    }

    @Test(arguments: ["classic", "majority", "reverse"])
    func randomGameFinishes(_ variant: String) throws {
        var state = GridOfGrids.start(testSetup(.gridOfGrids, variant: variant))
        var random = SeededRandom(seed: 42)
        for _ in 0..<81 where state.outcome == nil {
            let seat = state.toMove
            let move = try #require(GridOfGrids.aiIntent(for: seat, in: state, level: .easy, random: &random))
            try GridOfGrids.play(move, by: seat, on: &state)
        }
        #expect(GridOfGrids.status(of: state).isFinished)
        #expect(GridOfGrids.redacted(state, for: nil) == state)
    }
}
