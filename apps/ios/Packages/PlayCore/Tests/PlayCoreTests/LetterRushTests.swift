import Testing
@testable import PlayCore

@Suite("Letter Rush")
struct LetterRushTests {
    @Test func variantsAreDeterministicAndRotateOrder() {
        for (variant, size, seconds) in [("classic", 4, 120), ("blitz", 4, 60), ("large", 5, 180)] {
            let setup = testSetup(.letterRush, variant: variant, players: 3, starting: 2)
            let state = LetterRush.start(setup)
            #expect(state.tiles.count == size * size && state.size == size)
            #expect(state.seconds == seconds)
            #expect(state.order == [2, 0, 1])
            #expect(state == LetterRush.start(setup))
        }
    }

    @Test func tracingPrivacyAndSharedWordScoring() throws {
        var state = LetterRush.start(testSetup(.letterRush))
        state.tiles = ["C", "A", "T", "S", "X", "R", "E", "X", "Qu", "I", "E", "T", "X", "X", "X", "X"]
        #expect(LetterRush.canTrace("quiet", on: state))
        #expect(LetterRush.canTrace("cart", on: state))
        #expect(!LetterRush.canTrace("catac", on: state))
        #expect(!LetterRush.canTrace("at", on: state))
        #expect([3, 4, 5, 6, 7, 8].map { LetterRush.points(for: String(repeating: "a", count: $0)) } == [1, 1, 2, 3, 5, 11])
        try LetterRush.play(.submit(words: [" cat ", "CAT", "quiet", "bogus"]), by: 0, on: &state)
        for viewer: Seat? in [nil, 1] {
            let visible = LetterRush.redacted(state, for: viewer)
            #expect(visible.words[0].isEmpty)
            #expect(visible.submissionCounts[0] == 2)
            #expect(LetterRush.status(of: visible) == LetterRush.status(of: state))
        }
        #expect(LetterRush.redacted(state, for: 0).words[0] == ["CAT", "QUIET"])
        #expect(throws: RuleError.notYourTurn) { try LetterRush.play(.submit(words: []), by: 0, on: &state) }
        try LetterRush.play(.submit(words: ["cat"]), by: 1, on: &state)
        #expect(state.outcome?.scores == [2, 0])
        #expect(state.outcome?.winners == [0])
        #expect(LetterRush.redacted(state, for: nil).words == [["CAT", "QUIET"], ["CAT"]])
    }

    @Test func soloAndDrawOutcomes() throws {
        var solo = LetterRush.start(testSetup(.letterRush, players: 1))
        try LetterRush.play(.submit(words: []), by: 0, on: &solo)
        #expect(solo.outcome == GameOutcome(ranking: [[0]], scores: [0], detail: "0 words"))

        var pair = LetterRush.start(testSetup(.letterRush))
        for seat: Seat in [0, 1] {
            try LetterRush.play(.submit(words: []), by: seat, on: &pair)
        }
        #expect(pair.outcome?.isDraw == true)
        #expect(throws: RuleError.finished) { try LetterRush.play(.submit(words: []), by: 1, on: &pair) }
    }

    @Test(arguments: AILevel.allCases) func computersFinish(level: AILevel) throws {
        let setup = testSetup(.letterRush, variant: "large", players: 8, starting: 3)
        var state = LetterRush.start(setup)
        var random = SeededRandom(seed: 4)
        for seat in random.shuffled(setup.seats) {
            let intent = try #require(LetterRush.aiIntent(for: seat, in: state, level: level, random: &random))
            try LetterRush.play(intent, by: seat, on: &state)
        }
        #expect(LetterRush.status(of: state).isFinished)
    }
}
