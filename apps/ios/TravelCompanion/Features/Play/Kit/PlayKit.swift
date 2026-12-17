import PlayCore
import SwiftData
import SwiftUI

/// Shared look for every game. Boards use these instead of picking their own colours.
enum PlayTheme {
    /// One colour per seat, readable in light and dark mode.
    static let seatColors: [Color] = [
        Color(red: 0.89, green: 0.29, blue: 0.27), // coral
        Color(red: 0.16, green: 0.47, blue: 0.82), // blue
        Color(red: 0.93, green: 0.66, blue: 0.13), // amber
        Color(red: 0.49, green: 0.36, blue: 0.82), // violet
        Color(red: 0.18, green: 0.62, blue: 0.45), // green
        Color(red: 0.86, green: 0.36, blue: 0.62), // pink
        Color(red: 0.36, green: 0.42, blue: 0.50), // slate
        Color(red: 0.93, green: 0.49, blue: 0.20)  // orange
    ]

    static func color(_ seat: Seat) -> Color { seatColors[seat.index % seatColors.count] }

    /// Background of a board or table surface.
    static let surface = Color(.secondarySystemBackground)
    /// Lines and empty slots on a board.
    static let line = Color(.separator)
    static let spacing: CGFloat = 12
}

/// The frame around every game: players, status line, menu, pass-and-play cover and the result card.
struct GameScaffold<R: GameRules, Board: View>: View {
    @Bindable var session: GameSession<R>
    var keepsake: (() -> Data?)?
    @ViewBuilder var board: () -> Board

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    @State private var showingRules = false
    @State private var confirmLeave = false

    var body: some View {
        NavigationStack {
            VStack(spacing: PlayTheme.spacing) {
                if !session.info.isRealtime {
                    PlayerStrip(session: session)
                    statusLine
                }
                board()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            .padding(.horizontal)
            .padding(.bottom, 8)
            .overlay(alignment: .bottom) {
                if let outcome = session.status.outcome {
                    ResultCard(session: session, outcome: outcome, onDone: leave)
                        .padding()
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
            }
            .animation(.snappy, value: session.status.isFinished)
            .overlay {
                if let seat = session.handoffSeat {
                    HandoffCover(name: session.name(of: seat)) { session.handoffSeat = nil }
                }
            }
            .navigationTitle(session.info.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button {
                        if session.status.isFinished { leave() } else { confirmLeave = true }
                    } label: {
                        Label("Leave game", systemImage: "xmark")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button("How to play", systemImage: "questionmark.circle") { showingRules = true }
                        if session.isHost, session.mode != .nearby {
                            Button("Start over", systemImage: "arrow.counterclockwise") { session.rematch() }
                        }
                    } label: {
                        Label("Game menu", systemImage: "ellipsis.circle")
                    }
                }
            }
            .confirmationDialog("Leave this game?", isPresented: $confirmLeave, titleVisibility: .visible) {
                Button("Leave", role: .destructive, action: leave)
            } message: {
                Text(session.mode == .nearby
                    ? "The game ends for everyone."
                    : "It's saved, so you can pick it up from Play later.")
            }
            .sheet(isPresented: $showingRules) { HowToPlayView(info: session.info) }
            .sensoryFeedback(.error, trigger: session.lastError) { _, new in new != nil }
            .task { attachRecorder() }
        }
    }

    private var statusLine: some View {
        Group {
            if let error = session.lastError {
                Text(error).foregroundStyle(.red)
            } else {
                Text(session.statusText).foregroundStyle(.secondary)
            }
        }
        .font(.subheadline.weight(.medium))
        .frame(maxWidth: .infinity)
        .animation(.default, value: session.lastError)
        .accessibilityAddTraits(.updatesFrequently)
    }

    private func leave() {
        session.leave()
        if session.mode == .nearby { session.link?.stop() }
        dismiss()
    }

    private func attachRecorder() {
        let context = context
        let tripID = session.tripID
        let mode = session.mode
        let keepsake = keepsake
        session.onFinish = { setup, outcome in
            PlayHistory.record(setup: setup, outcome: outcome, tripID: tripID, keepsake: keepsake?(), clearsSave: mode != .nearby, in: context)
        }
        session.onSave = { setup, data in
            PlayHistory.save(setup: setup, mode: mode, state: data, in: context)
        }
    }
}

/// Player chips with the seat colour; the player who acts next is highlighted.
struct PlayerStrip<R: GameRules>: View {
    let session: GameSession<R>
    /// Optional score per seat, shown after the name.
    var scores: [Int]?

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(session.setup.seats, id: \.self) { seat in
                    let active = session.status.canAct(seat)
                    HStack(spacing: 6) {
                        Circle().fill(PlayTheme.color(seat)).frame(width: 10, height: 10)
                        if session.isAI(seat) {
                            Image(systemName: "cpu").font(.caption2).foregroundStyle(.secondary)
                        }
                        Text(session.displayName(of: seat)).lineLimit(1)
                        if let score = (scores ?? session.status.outcome?.scores)?[safe: seat.index] {
                            Text("\(score)").monospacedDigit().foregroundStyle(.secondary)
                        }
                    }
                    .font(.subheadline.weight(active ? .semibold : .regular))
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        active ? PlayTheme.color(seat).opacity(0.16) : PlayTheme.surface,
                        in: RoundedRectangle(cornerRadius: Theme.radius)
                    )
                    .accessibilityElement(children: .combine)
                    .accessibilityAddTraits(active ? .isSelected : [])
                }
            }
            .padding(.vertical, 2)
        }
        .scrollBounceBehavior(.basedOnSize)
    }
}

/// Covers the board between turns when players must not see each other's screen.
struct HandoffCover: View {
    let name: String
    let onReady: () -> Void

    var body: some View {
        ZStack {
            Rectangle().fill(.background).ignoresSafeArea()
            VStack(spacing: 16) {
                Image(systemName: "iphone.and.arrow.forward")
                    .font(.system(size: 44))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
                Text("Pass to \(name)").font(.title2.bold())
                Text("Tap when only \(name) can see the screen.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                Button("I'm \(name)", action: onReady)
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
            }
            .padding(32)
        }
    }
}

struct ResultCard<R: GameRules>: View {
    let session: GameSession<R>
    let outcome: GameOutcome
    let onDone: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            Text(session.headline(for: outcome)).font(.title2.bold())
            if !outcome.detail.isEmpty {
                Text(outcome.detail).foregroundStyle(.secondary)
            }
            if let scores = outcome.scores {
                HStack(spacing: 16) {
                    ForEach(session.setup.seats, id: \.self) { seat in
                        VStack(spacing: 2) {
                            Text("\(scores[safe: seat.index] ?? 0)").font(.title3.bold()).monospacedDigit()
                            Text(session.displayName(of: seat)).font(.caption).lineLimit(1)
                        }
                        .foregroundStyle(PlayTheme.color(seat))
                    }
                }
            }
            if let score = outcome.teamScore {
                Text("Team score \(score)").font(.headline).monospacedDigit()
            }
            HStack(spacing: 12) {
                Button("Done", action: onDone)
                    .buttonStyle(.bordered)
                if session.isHost {
                    Button("Play again") { session.rematch() }
                        .buttonStyle(.borderedProminent)
                } else {
                    Text("Waiting for the host").font(.subheadline).foregroundStyle(.secondary)
                }
            }
            .controlSize(.large)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Theme.radius))
        .accessibilityElement(children: .contain)
    }
}

struct HowToPlayView: View {
    let info: GameInfo
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(Array(info.howTo.enumerated()), id: \.offset) { _, line in Text(line) }
                }
                Section("Variants") {
                    ForEach(info.variants) { variant in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(variant.name)
                            Text(variant.detail).font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                }
            }
            .navigationTitle(info.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}

/// Writes finished matches and saved games.
@MainActor
enum PlayHistory {
    /// `clearsSave` is false for nearby matches, which never replace a game saved on this phone.
    static func record(
        setup: GameSetup, outcome: GameOutcome, tripID: UUID?, keepsake: Data?, clearsSave: Bool, in context: ModelContext
    ) {
        guard let record = try? MatchRecord(setup: setup, outcome: outcome, tripID: tripID, keepsake: keepsake) else { return }
        context.insert(record)
        let ids = Set(setup.players.compactMap(\.profileID))
        if let profiles = try? context.fetch(FetchDescriptor<PlayerProfile>()) {
            for profile in profiles where ids.contains(profile.id) { profile.lastPlayedAt = .now }
        }
        if clearsSave { discardSave(for: setup.game, in: context) }
    }

    static func save(setup: GameSetup, mode: PlayMode, state: Data, in context: ModelContext) {
        let raw = setup.game.rawValue
        let existing = try? context.fetch(FetchDescriptor<SavedGame>(predicate: #Predicate { $0.gameRaw == raw })).first
        if let existing, let setupData = try? WireCodec.encodeValue(setup) {
            existing.setupData = setupData
            existing.stateData = state
            existing.modeRaw = mode.rawValue
            existing.updatedAt = .now
        } else if let saved = try? SavedGame(setup: setup, mode: mode, stateData: state) {
            context.insert(saved)
        }
    }

    static func discardSave(for game: GameID, in context: ModelContext) {
        let raw = game.rawValue
        try? context.delete(model: SavedGame.self, where: #Predicate { $0.gameRaw == raw })
    }
}
