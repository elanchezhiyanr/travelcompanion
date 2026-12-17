import Testing
@testable import PlayCore

@Suite("Drop Four")
struct DropFourTests {
    private func play(_ columns: [Int], variant: String? = nil) throws -> DropFour.State {
        var state = DropFour.start(testSetup(.dropFour, variant: variant))
        for column in columns {
            guard case .turn(let seat) = DropFour.status(of: state) else { break }
            try DropFour.play(.drop(column: column), by: seat, on: &state)
        }
        return state
    }

    @Test func verticalWin() throws {
        let state = try play([0, 1, 0, 1, 0, 1, 0])
        #expect(DropFour.status(of: state).outcome?.winners == [0])
        #expect(state.winningCells.count == 4)
    }

    @Test func diagonalWin() throws {
        // Seat 0 builds the rising diagonal 0,1,2,3.
        let state = try play([0, 1, 1, 2, 2, 3, 2, 3, 3, 6, 3])
        #expect(DropFour.status(of: state).outcome?.winners == [0])
    }

    @Test func rejectsWrongTurnFullColumnAndFinishedGame() throws {
        var state = DropFour.start(testSetup(.dropFour))
        #expect(throws: RuleError.notYourTurn) { try DropFour.play(.drop(column: 0), by: 1, on: &state) }
        state = try play([0, 0, 0, 0, 0, 0])
        #expect(throws: RuleError.illegal("That column is full")) { try DropFour.play(.drop(column: 0), by: 0, on: &state) }
        var won = try play([0, 1, 0, 1, 0, 1, 0])
        #expect(throws: RuleError.finished) { try DropFour.play(.drop(column: 2), by: 1, on: &won) }
    }

    @Test func fullBoardIsADraw() throws {
        // Column pairs filled in an order that never lines up four.
        let order = [0, 1, 0, 1, 0, 1, 1, 0, 1, 0, 1, 0,
                     2, 3, 2, 3, 2, 3, 3, 2, 3, 2, 3, 2,
                     4, 5, 4, 5, 4, 5, 5, 4, 5, 4, 5, 4,
                     6, 6, 6, 6, 6, 6]
        let state = try play(order)
        #expect(DropFour.status(of: state).outcome?.isDraw == true)
    }

    @Test func startingSeatAndVariants() {
        let state = DropFour.start(testSetup(.dropFour, variant: "wide", starting: 1))
        #expect(state.toMove == 1)
        #expect(state.columns == 9 && state.rows == 7)
    }

    @Test func popOutRemovesOwnBottomDisc() throws {
        var state = try play([3, 4], variant: "popOut")
        #expect(throws: RuleError.illegal("You can only pop your own disc")) { try DropFour.play(.pop(column: 4), by: 0, on: &state) }
        try DropFour.play(.pop(column: 3), by: 0, on: &state)
        #expect(state.cells[3][0] == nil)
        #expect(state.toMove == 1)
    }

    @Test func computerTakesAWinAndBlocksALoss() throws {
        var random = SeededRandom(seed: 1)
        // Seat 0 has three in column 0; seat 1 to move must block.
        let state = try play([0, 1, 0, 2, 0])
        #expect(DropFour.aiIntent(for: 1, in: state, level: .medium, random: &random) == .drop(column: 0))
        // Seat 0 to move with three in column 0 takes the win.
        let winning = try play([0, 1, 0, 2, 0, 3])
        #expect(DropFour.aiIntent(for: 0, in: winning, level: .medium, random: &random) == .drop(column: 0))
    }
}
