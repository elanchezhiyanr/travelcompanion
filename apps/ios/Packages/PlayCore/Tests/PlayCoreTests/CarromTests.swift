import Foundation
import Testing
@testable import PlayCore

@Suite("Carrom")
struct CarromTests {
    private let pocket = SIMD2(0.045, 0.955)
    private let origin = SIMD2(0.18, 0.865)
    private let idle = Carrom.Intent.strike(position: 0.5, angle: -.pi / 2, power: 0)

    private var cornerShot: Carrom.Intent {
        .strike(position: 0, angle: atan2(pocket.y - origin.y, pocket.x - origin.x), power: 0.21)
    }

    @Test func openingVariantsSidesAndPublicState() {
        for variant in ["classic", "points"] {
            let setup = testSetup(.carrom, variant: variant, players: 4, starting: 3)
            let state = Carrom.start(setup)
            #expect(state == Carrom.start(setup))
            #expect(Carrom.status(of: state) == .turn(3))
            #expect(state.coins.count == 19)
            #expect(state.coins.count { $0.kind == .white } == 9)
            #expect(state.coins.count { $0.kind == .black } == 9)
            #expect(state.doubles == (variant == "classic"))
            #expect(Carrom.redacted(state, for: nil) == state)
            #expect(Carrom.redacted(state, for: 1) == state)
        }
        #expect(Carrom.side(for: 1, playerCount: 2) == 2)
        #expect(Carrom.side(for: 2, playerCount: 3) == 2)
        #expect(Carrom.side(for: 1, playerCount: 3) == 1)
    }

    @Test func rejectsWrongTurnNonfiniteInputAndOverlapAtomically() {
        var state = Carrom.start(testSetup(.carrom))
        state.coins[0].x = 0.5
        state.coins[0].y = 0.865
        let before = state
        #expect(throws: RuleError.notYourTurn) { try Carrom.play(idle, by: 1, on: &state) }
        #expect(throws: RuleError.illegal("Striker overlaps a coin")) { try Carrom.play(idle, by: 0, on: &state) }
        #expect(throws: RuleError.illegal("Invalid shot")) {
            try Carrom.play(.strike(position: 0.5, angle: .nan, power: 1), by: 0, on: &state)
        }
        #expect(state == before)
    }

    @Test func shotIsDeterministicAndFramesRoundTrip() throws {
        let opening = Carrom.start(testSetup(.carrom))
        var first = opening
        var second = opening
        let strike = Carrom.Intent.strike(position: 0.5, angle: -.pi / 2, power: 0.8)
        try Carrom.play(strike, by: 0, on: &first)
        try Carrom.play(strike, by: 0, on: &second)
        #expect(first == second)
        #expect(first.lastShot.count > 1 && first.lastShot.count <= 242)
        #expect(first.coins != opening.coins)
        #expect(first.lastShot.first?.positions.count == 20)
        #expect(try WireCodec.decodeValue(Carrom.State.self, from: WireCodec.encodeValue(first)) == first)
    }

    @Test func pointsWinAndStrikerFoul() throws {
        var state = fixture(variant: "points", target: 0)
        state.scores = [0, 10]
        try Carrom.play(cornerShot, by: 0, on: &state)
        #expect(state.scores == [25, 10])
        #expect(state.outcome == .ranked(byScores: [25, 10], detail: "Most points"))

        var foul = Carrom.start(testSetup(.carrom, variant: "points"))
        foul.scores = [6, 11]
        let direct = Carrom.Intent.strike(position: 0, angle: atan2(pocket.y - origin.y, pocket.x - origin.x), power: 0.3)
        try Carrom.play(direct, by: 0, on: &foul)
        #expect(foul.lastFoul == "Striker pocketed" && foul.scores == [0, 11] && foul.toMove == 1)
    }

    @Test func queenNeedsCoverAndLastCoinBeforeQueenReturns() throws {
        var state = fixture(target: 0)
        state.coins[1] = Carrom.Coin(kind: .white, x: 0.7, y: 0.7)
        try Carrom.play(cornerShot, by: 0, on: &state)
        #expect(state.queenPendingCover == 0 && state.toMove == 0)
        try Carrom.play(idle, by: 0, on: &state)
        #expect(state.queenPendingCover == nil && state.coins[0].pocketedBy == nil)

        var premature = fixture(target: 1)
        premature.coins[0] = Carrom.Coin(kind: .queen, x: 0.5, y: 0.5)
        try Carrom.play(cornerShot, by: 0, on: &premature)
        #expect(premature.lastFoul == "Cover the queen first")
        #expect(premature.coins[1].pocketedBy == nil && premature.outcome == nil)
    }

    @Test func coveredQueenAllowsBoardClearAndOpponentCoinEndsTurn() throws {
        var state = fixture(target: 1)
        state.queenPendingCover = 0
        try Carrom.play(cornerShot, by: 0, on: &state)
        #expect(state.queenPendingCover == nil)
        #expect(state.outcome?.detail == "Board cleared" && state.outcome?.winners == [0])

        var opponent = fixture(target: 2)
        opponent.coins[4] = Carrom.Coin(kind: .black, x: 0.7, y: 0.7)
        try Carrom.play(cornerShot, by: 0, on: &opponent)
        #expect(opponent.coins[2].pocketedBy == 1 && opponent.toMove == 1)
    }

    @Test func tiedSafetyCapRanksADraw() throws {
        var state = Carrom.start(testSetup(.carrom, variant: "points"))
        state.shots = 299
        try Carrom.play(idle, by: 0, on: &state)
        #expect(state.outcome == .draw(of: 2, scores: [0, 0], detail: "Long game"))
    }

    @Test func doublesShareScoreAndWin() throws {
        var state = fixture(target: 1, players: 4)
        state.toMove = 2
        let angle = atan2(pocket.y - origin.y, pocket.x - origin.x) + .pi
        let target = Carrom.rotate(SIMD2(state.coins[1].x, state.coins[1].y), quarterTurns: 2)
        state.coins[1].x = target.x
        state.coins[1].y = target.y
        try Carrom.play(.strike(position: 0, angle: angle, power: 0.21), by: 2, on: &state)
        #expect(state.scores == [9, 9, 9, 9])
        #expect(state.outcome?.ranking == [[0, 2], [1, 3]])
    }

    @Test func blockedBaselinePassesToNextPlayableSide() throws {
        var state = Carrom.start(testSetup(.carrom, variant: "points", players: 3))
        for index in 0..<10 {
            let point = Carrom.baseline(position: Double(index) / 9, side: 1)
            state.coins[index].x = point.x
            state.coins[index].y = point.y
        }
        try Carrom.play(idle, by: 0, on: &state)
        #expect(state.toMove == 2)
        #expect(state.outcome == nil)
    }

    @Test(arguments: AILevel.allCases)
    func computerReturnsLegalIntent(level: AILevel) throws {
        var state = Carrom.start(testSetup(.carrom))
        var random = SeededRandom(seed: 41)
        let intent = try #require(Carrom.aiIntent(for: 0, in: state, level: level, random: &random))
        try Carrom.play(intent, by: 0, on: &state)
        #expect(state.shots == 1)
    }

    @Test func computerPlaysAFullGame() throws {
        var state = Carrom.start(testSetup(.carrom, variant: "points"))
        var random = SeededRandom(seed: 43)
        for _ in 0..<300 {
            guard case .turn(let seat) = Carrom.status(of: state) else { break }
            let intent = try #require(Carrom.aiIntent(for: seat, in: state, level: .easy, random: &random))
            try Carrom.play(intent, by: seat, on: &state)
        }
        #expect(state.outcome != nil)
    }

    private func fixture(variant: String = "classic", target: Int, players: Int = 2) -> Carrom.State {
        var state = Carrom.start(testSetup(.carrom, variant: variant, players: players))
        for index in state.coins.indices {
            state.coins[index].pocketedBy = state.coins[index].kind == .black ? 1 : 0
        }
        let point = origin + (pocket - origin) * 0.6
        state.coins[target].x = point.x
        state.coins[target].y = point.y
        state.coins[target].pocketedBy = nil
        return state
    }
}
