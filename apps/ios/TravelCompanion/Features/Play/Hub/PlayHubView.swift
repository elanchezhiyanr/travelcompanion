import PlayCore
import SwiftData
import SwiftUI

struct PlayHubView: View {
    @Environment(\.modelContext) private var context
    @AppStorage(AppSettings.myNameKey) private var myName = "Me"
    @Query private var profiles: [PlayerProfile]
    @Query private var trips: [Trip]
    @Query private var records: [MatchRecord]
    @Query(sort: \SavedGame.updatedAt, order: .reverse) private var saves: [SavedGame]
    @State private var launch: GameLaunch?
    @State private var showingJoin = false

    private var me: PlayerProfile? { profiles.first(where: \.isMe) }

    var body: some View {
        NavigationStack {
            List {
                if !saves.isEmpty {
                    Section("Continue") {
                        ForEach(saves) { saved in savedRow(saved) }
                    }
                }
                rivalrySection
                Section("Games") {
                    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 10) {
                        ForEach(GameCatalog.all, id: \.id) { info in gameCard(info) }
                    }
                    .listRowBackground(Color.clear)
                    .listRowInsets(EdgeInsets(top: 0, leading: 0, bottom: 0, trailing: 0))
                }
            }
            .navigationTitle("Play")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        showingJoin = true
                    } label: {
                        Label("Join", systemImage: "antenna.radiowaves.left.and.right")
                    }
                    .accessibilityLabel("Join a nearby game")
                    .disabled(me == nil)
                    NavigationLink {
                        PlayersView()
                    } label: {
                        Label("Players", systemImage: "person.2")
                    }
                }
            }
        }
        .onAppear(perform: syncMe)
        .onChange(of: myName) { syncMe() }
        .sheet(isPresented: $showingJoin) {
            if let me { NearbyJoinView(me: me) }
        }
        .fullScreenCover(item: $launch) { GameRegistry.screen(for: $0) }
    }

    private func syncMe() {
        let trimmed = myName.trimmingCharacters(in: .whitespacesAndNewlines)
        let name = trimmed.isEmpty ? "Me" : trimmed
        if let me {
            if me.name != name { me.name = name }
        } else {
            let existing = (try? context.fetch(FetchDescriptor<PlayerProfile>()))?.first(where: \.isMe)
            if let existing { existing.name = name }
            else { context.insert(PlayerProfile(name: name, isMe: true)) }
        }
    }

    private func savedRow(_ saved: SavedGame) -> some View {
        let setup = saved.setup
        let info = (setup?.game ?? saved.game)?.info
        return Button {
            guard let setup else { return }
            launch = GameLaunch(setup: setup, mode: saved.mode, resumeState: saved.stateData,
                                tripID: PlayHubSupport.currentTripID(in: trips))
        } label: {
            HStack {
                Image(systemName: info?.symbol ?? "gamecontroller")
                    .foregroundStyle(Color.accentColor)
                    .frame(width: 28)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 2) {
                    Text(info?.name ?? "Saved game").foregroundStyle(.primary)
                    if let setup {
                        Text("\(setup.players.map(\.name).joined(separator: ", ")) · \(saved.updatedAt.formatted(.relative(presentation: .named)))")
                            .font(.footnote).foregroundStyle(.secondary)
                    } else {
                        Text("Save unavailable").font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        }
        .disabled(setup == nil)
        .swipeActions {
            Button("Delete", role: .destructive) { context.delete(saved) }
        }
    }

    @ViewBuilder
    private var rivalrySection: some View {
        if let me {
            let matches = records.compactMap(\.summary)
            let opponents = PlayHubSupport.sortedProfiles(profiles)
                .filter { !$0.isMe }
                .map { ($0, Progression.rivalry(me.id, $0.id, in: matches)) }
            if let (opponent, rivalry) = opponents.max(by: { $0.1.overall.played < $1.1.overall.played }),
               rivalry.overall.played > 0 {
                Section {
                    NavigationLink {
                        RivalryView(opponent: opponent)
                    } label: {
                        rivalryCard(opponent: opponent, rivalry: rivalry, matches: matches)
                    }
                    .listRowInsets(EdgeInsets())
                    .listRowBackground(Color.clear)
                }
            }
        }
    }

    private func rivalryCard(opponent: PlayerProfile, rivalry: Rivalry, matches: [MatchSummary]) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("You vs \(opponent.name)").font(.headline)
            Text("\(rivalry.overall.wins) – \(rivalry.overall.losses)")
                .font(.title.monospacedDigit())
                .accessibilityLabel("\(rivalry.overall.wins) wins, \(rivalry.overall.losses) losses")
            Text(rivalry.leader.map { $0 == rivalry.player ? "You lead" : "\(opponent.name) leads" } ?? "Level")
                .font(.subheadline)
            if abs(rivalry.streak) >= 2 {
                Text(PlayHubSupport.streakText(rivalry.streak, opponent: opponent.name))
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if rivalry.teamPlayed > 0 {
                Text("Team games: \(rivalry.teamWon) of \(rivalry.teamPlayed) cleared")
                    .font(.footnote).foregroundStyle(.secondary)
            }
            if let score = PlayHubSupport.tripScore(PlayHubSupport.currentTripID(in: trips),
                                                   me: rivalry.player, opponent: opponent, matches: matches) {
                Text("This trip: \(score)").font(.footnote).foregroundStyle(.secondary)
            }
        }
        .foregroundStyle(.primary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding()
        .background(PlayTheme.surface, in: RoundedRectangle(cornerRadius: Theme.radius))
    }

    private func gameCard(_ info: GameInfo) -> some View {
        let minimum = info.players.lowerBound
        let maximum = info.players.upperBound
        let players = minimum == maximum ? "\(minimum) players" : "\(minimum)–\(maximum) players"
        return NavigationLink {
            GameSetupView(game: info.id)
        } label: {
            VStack(alignment: .leading, spacing: 5) {
                Image(systemName: info.symbol)
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
                Text(info.name).font(.headline)
                Text(info.tagline).font(.footnote).foregroundStyle(.secondary).lineLimit(2)
                Spacer(minLength: 2)
                Text(players).font(.caption).foregroundStyle(.secondary)
            }
            .foregroundStyle(.primary)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(PlayTheme.surface, in: RoundedRectangle(cornerRadius: Theme.radius))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(info.name), \(players), \(info.tagline)")
        }
        .buttonStyle(.plain)
    }
}
