import Foundation
import Testing
@testable import PlayCore

/// Builds a setup for tests. `players` seats, all on one phone.
func testSetup(_ game: GameID, variant: String? = nil, players: Int = 2, seed: UInt64 = 42, starting: Int = 0) -> GameSetup {
    GameSetup(
        game: game, variant: variant,
        players: (0..<players).map { PlayerSlot(name: "P\($0)", profileID: UUID(), deviceID: "phone") },
        seed: seed, startingSeat: Seat(starting), hostDeviceID: "phone"
    )
}

@Suite("Play core")
struct CoreTests {
    @Test func catalogCoversEveryGame() {
        #expect(GameCatalog.all.count == 13)
        for info in GameCatalog.all {
            #expect(!info.variants.isEmpty, "\(info.name) needs a variant")
            #expect(info.variants.first?.unlockAfter == 0, "\(info.name) default variant must be open")
            #expect(!info.howTo.isEmpty)
            #expect(Set(info.variants.map(\.id)).count == info.variants.count)
        }
    }

    @Test func seededRandomIsDeterministic() {
        var a = SeededRandom(seed: 7)
        var b = SeededRandom(seed: 7)
        #expect((0..<20).map { _ in a.roll() } == (0..<20).map { _ in b.roll() })
        #expect(SeededRandom.seed(from: "abc") == SeededRandom.seed(from: "abc"))
        #expect(SeededRandom.seed(from: "abc") != SeededRandom.seed(from: "abd"))
    }

    @Test func rematchRotatesStarterAndSeed() {
        let setup = testSetup(.dropFour)
        let next = setup.rematch()
        #expect(next.startingSeat == 1)
        #expect(next.seed != setup.seed)
        #expect(next.round == 1)
        #expect(next.rematch().startingSeat == 0)
    }

    @Test func outcomeHelpers() {
        let ranked = GameOutcome.ranked(byScores: [3, 7, 3], detail: "")
        #expect(ranked.ranking == [[1], [0, 2]])
        #expect(ranked.winners == [1])
        #expect(GameOutcome.draw(of: 2, detail: "").isDraw)
        #expect(GameOutcome.team(succeeded: true, of: 2, detail: "").winners.isEmpty)
    }

    @Test func wireRoundTripAndVersionCheck() throws {
        let setup = testSetup(.hex)
        let data = try WireCodec.encode(.start(setup))
        #expect(try WireCodec.decode(data) == .start(setup))
        #expect(throws: WireError.malformed) { try WireCodec.decode(Data("nope".utf8)) }
    }

    @Test func rivalryCountsWinsDrawsAndStreaks() {
        let a = UUID(), b = UUID()
        let day = Date(timeIntervalSince1970: 1_800_000_000)
        func match(_ outcome: GameOutcome, _ offset: Double, game: GameID = .dropFour) -> MatchSummary {
            MatchSummary(game: game, variant: "classic", finishedAt: day + offset, profiles: [a, b], outcome: outcome)
        }
        let matches = [
            match(.winner(0, of: 2, detail: ""), 1),
            match(.winner(1, of: 2, detail: ""), 2, game: .hex),
            match(.winner(1, of: 2, detail: ""), 3),
            match(.draw(of: 2, detail: ""), 4),
            match(.team(succeeded: true, of: 2, detail: ""), 5, game: .twoHalves),
            match(.winner(0, of: 2, detail: ""), 6),
            match(.winner(0, of: 2, detail: ""), 7)
        ]
        let rivalry = Progression.rivalry(a, b, in: matches)
        #expect(rivalry.overall == .init(wins: 3, losses: 2, draws: 1))
        #expect(rivalry.byGame[.hex] == .init(wins: 0, losses: 1, draws: 0))
        #expect(rivalry.streak == 2)
        #expect(rivalry.teamPlayed == 1 && rivalry.teamWon == 1)
        #expect(rivalry.leader == a)
        #expect(Progression.rivalry(b, a, in: matches).streak == -2)
    }

    @Test func seriesAndUnlocks() {
        let a = UUID(), b = UUID(), trip = UUID()
        let matches = [
            MatchSummary(game: .hex, variant: "small", finishedAt: .now, profiles: [a, b], outcome: .winner(1, of: 2, detail: ""), tripID: trip),
            MatchSummary(game: .hex, variant: "small", finishedAt: .now, profiles: [a, b], outcome: .winner(1, of: 2, detail: ""), tripID: nil)
        ]
        #expect(Progression.seriesStandings(tripID: trip, in: matches) == [a: 0, b: 1])
        #expect(Progression.playCount(of: .hex, in: matches) == 2)
        let next = Progression.nextUnlock(for: .hex, playCount: 2)
        #expect(next?.variant.id == "large")
        #expect(next?.remaining == 3)
        #expect(Progression.nextUnlock(for: .hex, playCount: 5) == nil)
    }

    @Test func dailySeedMatchesWithinADay() {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC")!
        let morning = Date(timeIntervalSince1970: 1_800_000_000)
        let evening = morning + 3600 * 5
        #expect(Progression.dailySeed(for: morning, game: .letterRush, calendar: calendar)
            == Progression.dailySeed(for: evening, game: .letterRush, calendar: calendar))
        #expect(Progression.dailySeed(for: morning, game: .letterRush, calendar: calendar)
            != Progression.dailySeed(for: morning + 86_400, game: .letterRush, calendar: calendar))
    }
}
