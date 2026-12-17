import Foundation
import Observation
import PlayCore

/// Everything needed to open a game screen.
struct GameLaunch: Identifiable {
    let id = UUID()
    var setup: GameSetup
    var mode: PlayMode
    /// Present for nearby games.
    var link: NearbyLink?
    /// Encoded `State` of a saved game to resume (local modes only).
    var resumeState: Data?
    var tripID: UUID?
}

/// Runs one match on this phone.
///
/// The host (every local game, and the phone that started a nearby game) owns the true state and applies
/// intents with `GameRules.play`. Guests send intents to the host and show the snapshots it sends back,
/// already redacted for their seat.
@MainActor
@Observable
final class GameSession<R: GameRules> {
    private(set) var setup: GameSetup
    let mode: PlayMode
    let link: NearbyLink?
    let tripID: UUID?
    let deviceID = DeviceIdentity.id

    /// Host: the true state. Guest: the last snapshot from the host.
    private(set) var state: R.State
    /// Short message after a refused move. Clears itself.
    private(set) var lastError: String?
    /// Pass-and-play with hidden information: the board stays covered until this player confirms.
    var handoffSeat: Seat?
    /// Increments after every accepted change, for animations and haptics.
    private(set) var revision = 0

    /// Called once when a round finishes, on every phone.
    @ObservationIgnored var onFinish: ((GameSetup, GameOutcome) -> Void)?
    /// Called after each change on a local host, to save the game for later.
    @ObservationIgnored var onSave: ((GameSetup, Data) -> Void)?

    @ObservationIgnored private var aiRandom: SeededRandom
    @ObservationIgnored private var aiTask: Task<Void, Never>?
    @ObservationIgnored private var clockTask: Task<Void, Never>?
    @ObservationIgnored private var errorTask: Task<Void, Never>?
    @ObservationIgnored private var sequence = 0
    @ObservationIgnored private var reportedRound: Int?
    @ObservationIgnored private var lastViewer: Seat?

    init(launch: GameLaunch) {
        setup = launch.setup
        mode = launch.mode
        link = launch.link
        tripID = launch.tripID
        aiRandom = SeededRandom(seed: launch.setup.seed ^ 0xA11CE)
        if let data = launch.resumeState, let saved = try? WireCodec.decodeValue(R.State.self, from: data) {
            state = saved
        } else {
            state = R.start(launch.setup)
        }
        if !isHost {
            state = R.redacted(state, for: localSeats.first)
        }
        link?.onMessage = { [weak self] message, from in self?.receive(message, from: from) }
        lastViewer = actingSeat ?? localSeats.first
        if isHost { stateChanged(broadcast: true) }
    }

    // MARK: - Reading

    var isHost: Bool { setup.hostDeviceID == deviceID }
    var info: GameInfo { setup.game.info }
    var status: GameStatus { R.status(of: state) }

    /// Seats played by people holding this phone.
    var localSeats: [Seat] {
        setup.seats.filter { setup.slot($0)?.deviceID == deviceID && setup.slot($0)?.isAI == false }
    }

    /// The local seat that may act right now.
    /// The local seat that may act right now. With several, the one nearest after the starting seat goes first.
    var actingSeat: Seat? {
        let count = max(setup.seatCount, 1)
        let start = setup.startingSeat.index
        return localSeats
            .sorted { ($0.index - start + count) % count < ($1.index - start + count) % count }
            .first { status.canAct($0) }
    }

    /// Whose eyes the board is drawn for. `nil` on a shared table screen (public information only).
    var viewer: Seat? {
        switch mode {
        case .nearby, .solo: localSeats.first
        case .table: info.hasHiddenInfo ? nil : localSeats.first
        case .passAndPlay: info.hasHiddenInfo ? (actingSeat ?? lastViewer) : actingSeat ?? localSeats.first
        }
    }

    /// The state to draw. Hidden information belonging to other seats is already removed.
    var view: R.State { isHost ? R.redacted(state, for: viewer) : state }

    func name(of seat: Seat) -> String { setup.slot(seat)?.name ?? "Player \(seat.index + 1)" }

    func isAI(_ seat: Seat) -> Bool { setup.slot(seat)?.isAI == true }

    /// "You" for this phone's player in nearby and solo games, otherwise the player's name.
    func displayName(of seat: Seat) -> String {
        if (mode == .nearby || mode == .solo), localSeats == [seat] { return "You" }
        return name(of: seat)
    }

    var statusText: String {
        switch status {
        case .finished(let outcome): return headline(for: outcome)
        case .live: return ""
        case .turn(let seat):
            if isAI(seat) { return "\(name(of: seat)) is thinking" }
            if localSeats.contains(seat) {
                return localSeats.count > 1 ? "\(name(of: seat))'s turn" : "Your turn"
            }
            return "Waiting for \(name(of: seat))"
        case .waiting(let seats):
            let others = seats.filter { !localSeats.contains($0) && !isAI($0) }.sorted()
            if let acting = actingSeat {
                return localSeats.count > 1 ? "\(name(of: acting))'s move" : "Your move"
            }
            if others.isEmpty { return "Working it out" }
            return "Waiting for " + others.map(name(of:)).formatted(.list(type: .and))
        }
    }

    func headline(for outcome: GameOutcome) -> String {
        if let succeeded = outcome.teamSucceeded { return succeeded ? "Cleared together" : "Out of tries" }
        if outcome.isDraw { return "Draw" }
        let winners = outcome.winners
        if winners.count == 1, let seat = winners.first {
            let name = displayName(of: seat)
            return name == "You" ? "You win" : "\(name) wins"
        }
        return winners.map(name(of:)).formatted(.list(type: .and)) + " win"
    }

    // MARK: - Acting

    /// Plays `intent` for `seat`, or for the local seat that may act now.
    func send(_ intent: R.Intent, as seat: Seat? = nil) {
        guard let seat = seat ?? actingSeat ?? (status == .live ? localSeats.first : nil) else {
            showError(RuleError.notYourTurn.message)
            return
        }
        guard localSeats.contains(seat) else { return }
        if isHost {
            apply(intent, by: seat)
        } else {
            sendToHost(intent, seat: seat)
        }
    }

    /// Starts the next round with the next player first. Host only.
    func rematch() {
        guard isHost else { return }
        aiTask?.cancel()
        setup = setup.rematch()
        aiRandom = SeededRandom(seed: setup.seed ^ 0xA11CE)
        state = R.start(setup)
        handoffSeat = nil
        link?.send(.start(setup.forGuests))
        stateChanged(broadcast: true)
    }

    /// Leaves the game. In a nearby game the other phones are told.
    func leave() {
        aiTask?.cancel()
        clockTask?.cancel()
        errorTask?.cancel()
        link?.onMessage = nil
        link?.send(.leave)
    }

    // MARK: - Host

    private func apply(_ intent: R.Intent, by seat: Seat) {
        do {
            try R.play(intent, by: seat, on: &state)
            afterIntent()
        } catch {
            showError(error.message)
        }
    }

    /// While a realtime game is live, the clock loop redraws and broadcasts; intents only move things.
    private func afterIntent() {
        if status == .live, clockTask != nil { return }
        stateChanged(broadcast: true)
    }

    private func stateChanged(broadcast: Bool) {
        revision &+= 1
        if broadcast { broadcastSnapshots() }
        updateHandoff()
        if isHost {
            scheduleComputer()
            runClockIfLive()
            if mode != .nearby, !info.isRealtime, !status.isFinished, let data = try? WireCodec.encodeValue(state) {
                onSave?(setup, data)
            }
        }
        if case .finished(let outcome) = status, reportedRound != setup.round {
            reportedRound = setup.round
            onFinish?(setup, outcome)
        }
    }

    private func broadcastSnapshots(reliable: Bool = true) {
        guard isHost, let link else { return }
        sequence += 1
        for device in Set(setup.players.compactMap(\.deviceID)) where device != deviceID {
            let seat = setup.seats.first { setup.slot($0)?.deviceID == device && setup.slot($0)?.isAI == false }
            guard let payload = try? WireCodec.encodeValue(R.redacted(state, for: seat)) else { continue }
            link.send(.snapshot(round: setup.round, sequence: sequence, payload: payload), to: [device], reliable: reliable)
        }
    }

    private func scheduleComputer() {
        aiTask?.cancel()
        let ready = setup.seats.filter { isAI($0) && R.canAct($0, in: state) }
        guard !ready.isEmpty, status != .live else { return }
        let delay: Duration = .milliseconds(Int(aiRandom.int(in: 450...900)))
        aiTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self else { return }
            for seat in ready {
                guard R.canAct(seat, in: self.state), let level = self.setup.slot(seat)?.ai,
                      let intent = R.aiIntent(for: seat, in: self.state, level: level, random: &self.aiRandom)
                else { continue }
                if (try? R.play(intent, by: seat, on: &self.state)) != nil {
                    self.stateChanged(broadcast: true)
                    return // stateChanged schedules the next computer move
                }
            }
        }
    }

    /// Realtime games tick at 60 frames a second while live; guests get a snapshot every other frame.
    private func runClockIfLive() {
        guard status == .live else {
            clockTask?.cancel()
            clockTask = nil
            return
        }
        guard clockTask == nil else { return }
        clockTask = Task { [weak self] in
            var clock = ContinuousClock.now
            var frame = 0
            while !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                guard let self, self.status == .live else { break }
                let now = ContinuousClock.now
                let elapsed = now - clock
                clock = now
                let seconds = min(Double(elapsed.components.attoseconds) / 1e18 + Double(elapsed.components.seconds), 0.05)
                R.advance(&self.state, by: seconds)
                for seat in self.setup.seats where self.isAI(seat) {
                    if let level = self.setup.slot(seat)?.ai,
                       let intent = R.aiIntent(for: seat, in: self.state, level: level, random: &self.aiRandom) {
                        try? R.play(intent, by: seat, on: &self.state)
                    }
                }
                frame += 1
                self.revision &+= 1
                if frame % 2 == 0 { self.broadcastSnapshots(reliable: false) }
                if self.status != .live { break }
            }
            guard let self else { return }
            self.clockTask = nil
            self.stateChanged(broadcast: true)
        }
    }

    private func updateHandoff() {
        guard mode == .passAndPlay, info.hasHiddenInfo else { return }
        let next = actingSeat
        if let next, next != lastViewer, localSeats.count > 1 {
            handoffSeat = next
        }
        if let next { lastViewer = next }
    }

    // MARK: - Network

    private func sendToHost(_ intent: R.Intent, seat: Seat) {
        guard let link, let payload = try? WireCodec.encodeValue(intent) else { return }
        sequence += 1
        link.send(
            .intent(round: setup.round, seat: seat.index, sequence: sequence, payload: payload),
            to: [setup.hostDeviceID], reliable: status != .live
        )
    }

    private func receive(_ message: WireMessage, from device: String) {
        switch message {
        case .intent(let round, let seatIndex, let sequence, let payload):
            guard isHost, round == setup.round else { return }
            let seat = Seat(seatIndex)
            guard setup.slot(seat)?.deviceID == device, let intent = try? WireCodec.decodeValue(R.Intent.self, from: payload) else {
                return
            }
            do {
                try R.play(intent, by: seat, on: &state)
                afterIntent()
            } catch {
                link?.send(.rejected(round: round, sequence: sequence, reason: error.message), to: [device])
            }
        case .snapshot(let round, _, let payload):
            guard !isHost, round == setup.round, let snapshot = try? WireCodec.decodeValue(R.State.self, from: payload) else { return }
            state = snapshot
            stateChanged(broadcast: false)
        case .rejected(let round, _, let reason):
            if round == setup.round { showError(reason) }
        case .start(let next):
            guard !isHost, next.game == setup.game else { return }
            setup = next
            state = R.redacted(R.start(next), for: localSeats.first)
            stateChanged(broadcast: false)
        case .hello(let device, _, _, _):
            // A guest reconnected mid-game: bring them back to the current round.
            guard isHost, setup.players.contains(where: { $0.deviceID == device }) else { return }
            link?.send(.start(setup.forGuests), to: [device])
            broadcastSnapshots()
        case .lobby, .closed, .leave:
            break
        }
    }

    private func showError(_ message: String) {
        lastError = message
        errorTask?.cancel()
        errorTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.5))
            guard !Task.isCancelled else { return }
            self?.lastError = nil
        }
    }
}

/// A stable identifier for this phone in nearby games.
enum DeviceIdentity {
    static var id: String {
        let key = "play.deviceID"
        if let existing = UserDefaults.standard.string(forKey: key) { return existing }
        let created = UUID().uuidString
        UserDefaults.standard.set(created, forKey: key)
        return created
    }
}
