import PlayCore
import SwiftData
import SwiftUI

struct RivalryView: View {
    @Query private var profiles: [PlayerProfile]
    @Query private var records: [MatchRecord]
    @Query private var trips: [Trip]
    @State private var opponent: PlayerProfile

    init(opponent: PlayerProfile) {
        _opponent = State(initialValue: opponent)
    }

    var body: some View {
        List {
            if let me = profiles.first(where: \.isMe) {
                let matches = records.compactMap(\.summary)
                let rivalry = Progression.rivalry(me.id, opponent.id, in: matches)
                Section("Overall") {
                    ViewThatFits(in: .horizontal) {
                        HStack(spacing: 20) { totals(rivalry.overall) }
                        VStack(alignment: .leading, spacing: 12) { totals(rivalry.overall) }
                    }
                }
                Section("Streak") {
                    Text(PlayHubSupport.streakText(rivalry.streak, opponent: opponent.name))
                }
                if rivalry.teamPlayed > 0 {
                    Section("Together") {
                        LabeledContent("Played", value: "\(rivalry.teamPlayed)")
                        LabeledContent("Cleared", value: "\(rivalry.teamWon)")
                    }
                }
                if !rivalry.byGame.isEmpty {
                    Section("By game") {
                        ForEach(GameCatalog.all, id: \.id) { info in
                            if let tally = rivalry.byGame[info.id] {
                                LabeledContent {
                                    Text("\(tally.wins) – \(tally.losses) – \(tally.draws)")
                                        .monospacedDigit()
                                        .accessibilityLabel("\(tally.wins) wins, \(tally.losses) losses, \(tally.draws) draws")
                                } label: {
                                    Label(info.name, systemImage: info.symbol)
                                }
                            }
                        }
                    }
                }
                if let score = PlayHubSupport.tripScore(PlayHubSupport.currentTripID(in: trips),
                                                       me: me.id, opponent: opponent, matches: matches) {
                    Section("This trip") { Text(score).monospacedDigit() }
                }
            }
        }
        .navigationTitle("You vs \(opponent.name)")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                opponentMenu
            }
        }
    }

    @ViewBuilder
    private var opponentMenu: some View {
        if let me = profiles.first(where: \.isMe) {
            let matches = records.compactMap(\.summary).filter { $0.seat(of: me.id) != nil }
            let opponents = PlayHubSupport.sortedProfiles(profiles).filter { profile in
                !profile.isMe && matches.contains { $0.seat(of: profile.id) != nil }
            }
            if opponents.count > 1 {
                Menu {
                    Picker("Opponent", selection: $opponent) {
                        ForEach(opponents) { profile in Text(profile.name).tag(profile) }
                    }
                } label: {
                    Label("Switch opponent", systemImage: "person.2")
                }
            }
        }
    }

    @ViewBuilder
    private func totals(_ tally: Rivalry.Tally) -> some View {
        total(tally.wins, label: "Wins")
        total(tally.losses, label: "Losses")
        total(tally.draws, label: "Draws")
    }

    private func total(_ count: Int, label: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(count.formatted()).font(.largeTitle.monospacedDigit())
            Text(label).font(.footnote).foregroundStyle(.secondary)
        }
        .fixedSize(horizontal: true, vertical: false)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
