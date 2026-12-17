import Testing
@testable import PlayCore

@Suite("Boxed In")
struct BoxedInTests {
    private func top(_ row: Int, _ col: Int) -> BoxedIn.Line {
        .init(horizontal: true, row: row, col: col)
    }

    @Test(arguments: ["classic", "large", "golden"])
    func setupAndAIMatches(_ variant: String) throws {
        let setup = testSetup(.boxedIn, variant: variant, players: 4, starting: 2)
        let start = BoxedIn.start(setup)
        #expect(start == BoxedIn.start(setup))
        #expect(start.dots == (variant == "large" ? 7 : variant == "golden" ? 6 : 5))
        #expect(Set(start.golden).count == (variant == "golden" ? 4 : 0))
        #expect(BoxedIn.status(of: start) == .turn(2))
        #expect(BoxedIn.redacted(start, for: nil) == start)
        for level in AILevel.allCases {
            var state = start
            var random = SeededRandom(seed: 11)
            for _ in state.lines {
                let seat = state.toMove
                let intent = try #require(BoxedIn.aiIntent(for: seat, in: state, level: level, random: &random))
                try BoxedIn.play(intent, by: seat, on: &state)
            }
            let outcome = try #require(state.outcome)
            #expect(outcome.detail == "Most boxes")
            #expect(state.scores.reduce(0, +) == state.boxes.count + start.golden.count * 2)
            #expect(state.boxes.allSatisfy { $0 != nil })
        }
    }

    @Test func rejectsWrongTurnBoundsAndDuplicate() throws {
        var state = BoxedIn.start(testSetup(.boxedIn))
        #expect(throws: RuleError.notYourTurn) { try BoxedIn.play(.draw(top(0, 0)), by: 1, on: &state) }
        #expect(throws: RuleError.illegal("Choose a line on the board")) {
            try BoxedIn.play(.draw(top(0, 4)), by: 0, on: &state)
        }
        try BoxedIn.play(.draw(top(0, 0)), by: 0, on: &state)
        let unchanged = state
        #expect(throws: RuleError.illegal("That line is already drawn")) {
            try BoxedIn.play(.draw(top(0, 0)), by: 1, on: &state)
        }
        #expect(state == unchanged)
    }

    @Test func doubleCaptureAndExtraTurn() throws {
        var state = BoxedIn.start(testSetup(.boxedIn, variant: "golden"))
        let golden = try #require(state.golden.first)
        let width = state.dots - 1
        let col = golden % width
        let neighbor = col == 0 ? golden + 1 : golden - 1
        let common = try #require(state.sides(of: golden).first { state.sides(of: neighbor).contains($0) })
        for line in (state.sides(of: golden) + state.sides(of: neighbor)) where line != common {
            try BoxedIn.play(.draw(line), by: state.toMove, on: &state)
        }
        let seat = state.toMove
        try BoxedIn.play(.draw(common), by: seat, on: &state)
        #expect(state.boxes[golden] == seat.index)
        #expect(state.boxes[neighbor] == seat.index)
        #expect(state.scores[seat.index] == (state.golden.contains(neighbor) ? 6 : 4))
        #expect(BoxedIn.status(of: state) == .turn(seat))
    }

    @Test func hardHandsOverTwoBoxesToKeepControl() throws {
        var state = BoxedIn.start(testSetup(.boxedIn))
        state.horizontal = state.horizontal.map { _ in 0 }
        state.vertical = state.vertical.map { _ in 1 }
        state.boxes = state.boxes.map { _ in 0 }
        // The top pair can be handed over. The untouched four-box chain is below it.
        for edge in [0, 1, 10, 11, 12, 13, 14] { state.vertical[edge] = nil }
        for box in [0, 1, 8, 9, 10, 11] { state.boxes[box] = nil }
        var random = SeededRandom(seed: 11)
        let intent = BoxedIn.aiIntent(for: 0, in: state, level: .hard, random: &random)
        #expect(intent == .draw(.init(horizontal: false, row: 0, col: 0)))
        try BoxedIn.play(try #require(intent), by: 0, on: &state)
        let reply = BoxedIn.aiIntent(for: 1, in: state, level: .medium, random: &random)
        try BoxedIn.play(try #require(reply), by: 1, on: &state)
        #expect(state.scores[1] == 2)
        #expect(state.toMove == 1)
    }

    @Test func equalScoresDraw() throws {
        var state = BoxedIn.start(testSetup(.boxedIn))
        state.horizontal = state.horizontal.map { _ in 0 }
        state.vertical = state.vertical.map { _ in 1 }
        state.vertical[0] = nil
        state.boxes = [nil] + Array(repeating: 0, count: 7) + Array(repeating: 1, count: 8)
        state.scores = [7, 8]
        try BoxedIn.play(.draw(.init(horizontal: false, row: 0, col: 0)), by: 0, on: &state)
        #expect(state.outcome?.isDraw == true)
    }
}
