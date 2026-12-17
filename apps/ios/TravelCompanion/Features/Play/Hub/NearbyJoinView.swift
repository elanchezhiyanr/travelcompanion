import PlayCore
import SwiftData
import SwiftUI

struct NearbyJoinView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @Query private var trips: [Trip]
    @State private var link: NearbyLink
    @State private var host: NearbyLink.FoundHost?
    @State private var code = ""
    @State private var launch: GameLaunch?
    @State private var didStart = false
    @FocusState private var enteringCode: Bool

    init(me: PlayerProfile) {
        _link = State(initialValue: NearbyLink(name: me.name, profileID: me.id))
    }

    private var hostName: String { link.lobby?.players.first?.name ?? host?.name ?? "the host" }

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("Join a game")
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { dismiss() }
                    }
                }
        }
        .onAppear {
            if !didStart, link.phase == .idle { browse() }
        }
        .onDisappear {
            if !didStart { link.stop() }
        }
        .onChange(of: link.startedSetup) { _, setup in
            if let setup { openGame(setup) }
        }
        .fullScreenCover(item: $launch, onDismiss: finish) { GameRegistry.screen(for: $0) }
    }

    @ViewBuilder
    private var content: some View {
        switch link.phase {
        case .idle, .browsing:
            if let host {
                codeEntry(host)
            } else if link.foundHosts.isEmpty {
                ContentUnavailableView {
                    Label("Looking for games nearby", systemImage: "antenna.radiowaves.left.and.right")
                } description: {
                    Text("Both phones need Wi-Fi or Bluetooth on. Airplane mode is fine.")
                } actions: {
                    ProgressView()
                }
            } else {
                List(link.foundHosts) { item in
                    Button {
                        code = ""
                        host = item
                    } label: {
                        Label(item.name, systemImage: "person.crop.circle")
                    }
                }
            }
        case .joining(let name):
            ProgressView("Joining \(name)…")
        case .connected:
            lobby
        case .failed(let message):
            NearbyFailureView(message: message, retry: browse)
        }
    }

    private func codeEntry(_ host: NearbyLink.FoundHost) -> some View {
        Form {
            Section {
                TextField("Room code", text: $code)
                    .keyboardType(.numberPad)
                    .font(.largeTitle.monospacedDigit())
                    .focused($enteringCode)
                    .onAppear { enteringCode = true }
                    .onChange(of: code) { _, value in
                        let digits = String(value.filter { "0123456789".contains($0) }.prefix(4))
                        if digits != code { code = digits }
                        if digits.count == 4, link.foundHosts.contains(where: { $0.id == host.id }) {
                            enteringCode = false
                            link.join(host, code: digits)
                        }
                    }
            } header: {
                Text(host.name)
            } footer: {
                if !link.foundHosts.contains(where: { $0.id == host.id }) {
                    Text("This room is no longer available.")
                } else {
                    Text("Enter the four digits shown on the host's phone.")
                }
            }
            Button("Back to games") {
                enteringCode = false
                self.host = nil
                code = ""
            }
        }
    }

    private var lobby: some View {
        List {
            Section {
                if let lobby = link.lobby, let game = lobby.game {
                    Label(game.info.name, systemImage: game.info.symbol)
                    if let variant = lobby.variant.flatMap({ game.info.variant($0) }) {
                        Text(variant.name).foregroundStyle(.secondary)
                    }
                } else {
                    Text("\(hostName) is choosing a game")
                }
            }
            if let lobby = link.lobby {
                Section("Players") {
                    ForEach(Array(lobby.players.enumerated()), id: \.offset) { index, player in
                        PlaySeatRow(index: index, name: player.deviceID == link.deviceID ? "You" : player.name)
                    }
                }
            }
            Section {
                ProgressView("Waiting for \(hostName) to start")
            }
        }
    }

    private func browse() {
        enteringCode = false
        host = nil
        code = ""
        link.browse()
    }

    private func openGame(_ setup: GameSetup) {
        link.startedSetup = nil
        guard !didStart, setup.players.contains(where: { $0.deviceID == link.deviceID }) else { return }
        didStart = true
        PlayHubSupport.upsertGuests(setup.players, in: context)
        launch = GameLaunch(setup: setup, mode: .nearby, link: link, tripID: PlayHubSupport.currentTripID(in: trips))
    }

    private func finish() {
        link.stop()
        dismiss()
    }
}
