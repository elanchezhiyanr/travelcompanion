import PlayCore
import SwiftData
import SwiftUI

struct NearbyHostView: View {
    let game: GameID
    let variant: String

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @Query private var trips: [Trip]
    @State private var link: NearbyLink
    @State private var launch: GameLaunch?
    @State private var didStart = false

    init(game: GameID, variant: String, me: PlayerProfile) {
        self.game = game
        self.variant = variant
        _link = State(initialValue: NearbyLink(name: me.name, profileID: me.id))
    }

    private var host: PlayerSlot {
        PlayerSlot(name: link.name, profileID: link.profileID, deviceID: link.deviceID)
    }

    private var connectedPlayers: [PlayerSlot] { [host] + link.members.filter(\.isConnected).map(slot) }
    private var playerRange: ClosedRange<Int> { game.info.players }

    var body: some View {
        Group {
            if case .failed(let message) = link.phase {
                NearbyFailureView(message: message) { link.host() }
            } else {
                room
                    .safeAreaInset(edge: .bottom) {
                        PlayStartButton(title: "Start", enabled: playerRange.contains(connectedPlayers.count), action: start)
                    }
            }
        }
        .navigationTitle(game.info.name)
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            if !didStart, link.phase == .idle { link.host() }
        }
        .onDisappear {
            if !didStart { link.stop() }
        }
        .onChange(of: link.members) {
            if !didStart {
                link.publish(.init(game: game, variant: variant, players: [host] + link.members.map(slot)))
            }
        }
        .fullScreenCover(item: $launch, onDismiss: finish) { GameRegistry.screen(for: $0) }
    }

    private var room: some View {
        List {
            Section {
                VStack(alignment: .leading, spacing: 8) {
                    Text("Room code").font(.caption).foregroundStyle(.secondary)
                    if let code = link.roomCode {
                        Text(code)
                            .font(.largeTitle.weight(.semibold).monospacedDigit())
                            .tracking(5)
                            .accessibilityLabel(code.map(String.init).joined(separator: " "))
                    }
                    Text("On the other phones: Play › Join, then enter this code.")
                        .font(.footnote).foregroundStyle(.secondary)
                    Text("Airplane mode works with Wi-Fi or Bluetooth on.")
                        .font(.footnote).foregroundStyle(.secondary)
                }
            }
            Section {
                PlaySeatRow(index: 0, name: "You", detail: "Connected")
                ForEach(Array(link.members.enumerated()), id: \.element.id) { index, member in
                    PlaySeatRow(index: index + 1, name: member.name, detail: member.isConnected ? "Connected" : "Joining…")
                        .swipeActions {
                            Button("Remove", role: .destructive) { link.remove(member) }
                        }
                }
            } header: {
                Text("Players")
            } footer: {
                let count = connectedPlayers.count
                let missing = playerRange.lowerBound - count
                if missing > 0 {
                    Text("Waiting for \(missing) more \(missing == 1 ? "player" : "players")")
                } else if count > playerRange.upperBound {
                    Text("Up to \(playerRange.upperBound) players")
                }
            }
        }
    }

    private func slot(_ member: NearbyLink.Member) -> PlayerSlot {
        PlayerSlot(name: member.name, profileID: member.profileID, deviceID: member.deviceID)
    }

    private func start() {
        let players = connectedPlayers
        guard !didStart, playerRange.contains(players.count) else { return }
        let setup = PlayHubSupport.setup(game: game, variant: variant, players: players)
        didStart = true
        link.closeRoom()
        link.send(.start(setup.forGuests), to: players.dropFirst().compactMap(\.deviceID))
        PlayHubSupport.upsertGuests(players, in: context)
        launch = GameLaunch(setup: setup, mode: .nearby, link: link, tripID: PlayHubSupport.currentTripID(in: trips))
    }

    private func finish() {
        link.stop()
        dismiss()
    }
}
