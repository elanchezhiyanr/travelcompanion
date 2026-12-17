import PlayCore
import SwiftData
import SwiftUI

struct GameSetupView: View {
    let game: GameID

    @Environment(\.modelContext) private var context
    @Query private var profiles: [PlayerProfile]
    @Query private var records: [MatchRecord]
    @Query private var saves: [SavedGame]
    @Query private var trips: [Trip]
    @AppStorage("play.difficulty") private var difficulty: AILevel = .medium
    @AppStorage private var preferredVariant: String
    @State private var mode: PlayMode
    @State private var playerIDs: [UUID]?
    @State private var computerCount = 1
    @State private var showingRules = false
    @State private var addingPlayer = false
    @State private var newName = ""
    @State private var replacingSave = false
    @State private var openingRoom = false
    @State private var launch: GameLaunch?

    init(game: GameID) {
        self.game = game
        _mode = State(initialValue: game.info.modes.first ?? .passAndPlay)
        _preferredVariant = AppStorage(wrappedValue: game.info.defaultVariant, "play.variant.\(game.rawValue)")
    }

    private var info: GameInfo { game.info }
    private var me: PlayerProfile? { profiles.first(where: \.isMe) }
    private var localRange: ClosedRange<Int> {
        let tableCount = max(2, info.players.lowerBound)
        return mode == .table ? tableCount...tableCount : info.players
    }

    private var selectedPlayers: [PlayerProfile] {
        let ids = playerIDs ?? defaultPlayerIDs
        return ids.compactMap { id in profiles.first { $0.id == id } }
    }

    private var defaultPlayerIDs: [UUID] {
        guard let me else { return [] }
        var ids = [me.id]
        if let recent = PlayHubSupport.sortedProfiles(profiles).first(where: { !$0.isMe && $0.lastPlayedAt != nil }) {
            ids.append(recent.id)
        }
        return ids
    }

    private var playCount: Int {
        Progression.playCount(of: game, in: records.compactMap(\.summary))
    }

    private var variant: String {
        if let choice = info.variant(preferredVariant), Progression.isUnlocked(choice, playCount: playCount) {
            return choice.id
        }
        return info.defaultVariant
    }

    private var canStart: Bool {
        switch mode {
        case .nearby, .solo: me != nil
        case .passAndPlay, .table: localRange.contains(selectedPlayers.count)
        }
    }

    var body: some View {
        Form {
            Section {
                Label {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(info.name).font(.headline)
                        Text(info.tagline).font(.footnote).foregroundStyle(.secondary)
                    }
                } icon: {
                    Image(systemName: info.symbol).foregroundStyle(Color.accentColor)
                }
                Button("How to play") { showingRules = true }
            }
            Section("How you're playing") {
                ForEach(info.modes, id: \.self) { item in
                    Button { selectMode(item) } label: {
                        HStack {
                            Label(item.setupTitle, systemImage: item.setupSymbol)
                            Spacer()
                            if mode == item { Image(systemName: "checkmark").foregroundStyle(Color.accentColor) }
                        }
                        .foregroundStyle(.primary)
                    }
                    .accessibilityAddTraits(mode == item ? .isSelected : [])
                }
            }
            playersSection
            Section("Variant") {
                ForEach(info.variants) { item in variantRow(item) }
            }
        }
        .navigationTitle(info.name)
        .navigationBarTitleDisplayMode(.inline)
        .safeAreaInset(edge: .bottom) {
            PlayStartButton(title: mode == .nearby ? "Open room" : "Start", enabled: canStart, action: requestStart)
        }
        .sheet(isPresented: $showingRules) { HowToPlayView(info: info) }
        .fullScreenCover(item: $launch) { GameRegistry.screen(for: $0) }
        .navigationDestination(isPresented: $openingRoom) {
            if let me { NearbyHostView(game: game, variant: variant, me: me) }
        }
        .alert("New player", isPresented: $addingPlayer) {
            TextField("Name", text: $newName)
            Button("Add", action: addNewPlayer)
                .disabled(newName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            Button("Cancel", role: .cancel) {}
        }
        .alert("Start a new game?", isPresented: $replacingSave) {
            Button("Start new", role: .destructive) {
                PlayHistory.discardSave(for: game, in: context)
                startLocal()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("Your saved \(info.name) game will be replaced.")
        }
    }

    @ViewBuilder
    private var playersSection: some View {
        switch mode {
        case .passAndPlay, .table: localPlayersSection
        case .nearby:
            Section("Players") { Text("Players join from their phones.").foregroundStyle(.secondary) }
        case .solo:
            Section("Players") {
                PlaySeatRow(index: 0, name: "You")
                if info.players.lowerBound > 1 {
                    if info.players.upperBound > 2 {
                        Stepper("Computer players: \(computerCount)", value: $computerCount, in: 1...(info.players.upperBound - 1))
                    }
                    Picker("Difficulty", selection: $difficulty) {
                        ForEach(AILevel.allCases, id: \.self) { level in
                            Text(level.rawValue.capitalized).tag(level)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
        }
    }

    private var localPlayersSection: some View {
        let players = selectedPlayers
        let unchosen = PlayHubSupport.sortedProfiles(profiles).filter { profile in
            !players.contains { $0.id == profile.id }
        }
        return Section {
            ForEach(Array(players.enumerated()), id: \.element.id) { index, profile in
                PlaySeatRow(index: index, name: profile.name)
                    .swipeActions {
                        Button("Remove", role: .destructive) {
                            playerIDs = players.map(\.id).filter { $0 != profile.id }
                        }
                    }
            }
            .onMove { offsets, destination in
                var ids = players.map(\.id)
                ids.move(fromOffsets: offsets, toOffset: destination)
                playerIDs = ids
            }
            if players.count < localRange.upperBound {
                Menu("Add player") {
                    ForEach(unchosen) { profile in
                        Button(profile.name) { playerIDs = players.map(\.id) + [profile.id] }
                    }
                    Button("New player…") {
                        newName = ""
                        addingPlayer = true
                    }
                }
            }
        } header: {
            HStack {
                Text("Players")
                if players.count > 1 {
                    Spacer()
                    EditButton()
                        .textCase(nil)
                }
            }
        } footer: {
            let missing = localRange.lowerBound - players.count
            if missing > 0 { Text("Add \(missing) more \(missing == 1 ? "player" : "players")") }
        }
    }

    private func variantRow(_ item: GameVariant) -> some View {
        let remaining = item.unlockAfter - playCount
        return Button {
            preferredVariant = item.id
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.name)
                    if remaining > 0 {
                        Text("Play \(remaining) more to open").font(.footnote).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if remaining > 0 {
                    Image(systemName: "lock.fill").foregroundStyle(.secondary).accessibilityHidden(true)
                } else if variant == item.id {
                    Image(systemName: "checkmark").foregroundStyle(Color.accentColor).accessibilityHidden(true)
                }
            }
            .foregroundStyle(remaining > 0 ? .secondary : .primary)
        }
        .accessibilityAddTraits(variant == item.id ? .isSelected : [])
        .disabled(remaining > 0)
    }

    private func selectMode(_ item: PlayMode) {
        mode = item
        if selectedPlayers.count > localRange.upperBound, item == .table {
            playerIDs = Array(selectedPlayers.prefix(localRange.upperBound)).map(\.id)
        }
    }

    private func addNewPlayer() {
        let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty, selectedPlayers.count < localRange.upperBound else { return }
        let profile = PlayerProfile(name: name)
        let ids = selectedPlayers.map(\.id)
        context.insert(profile)
        playerIDs = ids + [profile.id]
    }

    private func requestStart() {
        guard canStart else { return }
        if mode == .nearby {
            openingRoom = true
        } else if saves.contains(where: { $0.game == game }) {
            replacingSave = true
        } else {
            startLocal()
        }
    }

    private func startLocal() {
        guard canStart else { return }
        let players: [PlayerSlot]
        if mode == .solo, let me {
            let count = info.players.lowerBound == 1 ? 0 : computerCount
            let computers = (0..<count).map { index in
                PlayerSlot(name: count == 1 ? "Phone" : "Phone \(index + 1)", ai: difficulty)
            }
            players = [PlayHubSupport.slot(for: me)] + computers
        } else {
            players = selectedPlayers.map { PlayHubSupport.slot(for: $0) }
        }
        let setup = PlayHubSupport.setup(game: game, variant: variant, players: players)
        launch = GameLaunch(setup: setup, mode: mode, tripID: PlayHubSupport.currentTripID(in: trips))
    }
}

private extension PlayMode {
    var setupTitle: String {
        switch self {
        case .passAndPlay: "One phone, pass it around"
        case .table: "One phone on the tray table"
        case .nearby: "Each on their own phone"
        case .solo: "Against the phone"
        }
    }

    var setupSymbol: String {
        switch self {
        case .passAndPlay: "iphone"
        case .table: "rectangle.split.1x2"
        case .nearby: "antenna.radiowaves.left.and.right"
        case .solo: "cpu"
        }
    }
}
