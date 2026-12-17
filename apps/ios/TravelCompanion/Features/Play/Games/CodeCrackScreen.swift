import PlayCore
import SwiftUI

struct CodeCrackScreen: View {
    @State private var session: GameSession<CodeCrack>

    init(launch: GameLaunch) {
        _session = State(initialValue: GameSession(launch: launch))
    }

    var body: some View {
        GameScaffold(session: session) {
            CodeCrackBoard(session: session)
                .id(session.setup.round)
        }
    }
}

private struct CodeCrackBoard: View {
    let session: GameSession<CodeCrack>

    private let names = ["Red circle", "Blue square", "Yellow triangle", "Green diamond",
                         "Purple star", "Orange heart", "Teal moon", "Pink bolt"]
    private let colors: [Color] = [.red, .blue, .yellow, .green, .purple, .orange, .teal, .pink]
    private let symbols = ["circle.fill", "square.fill", "triangle.fill", "diamond.fill",
                           "star.fill", "heart.fill", "moon.fill", "bolt.fill"]
    @State private var slots: [Int?] = Array(repeating: nil, count: 5)
    @State private var pending: Submission?

    private struct Submission: Equatable {
        let seat: Seat
        let round: Int
        let phase: CodeCrack.Phase
        let count: Int
    }

    private var state: CodeCrack.State { session.view }
    private var draft: [Int] { slots.prefix(state.pegCount).compactMap { $0 } }
    private var editing: Bool { session.actingSeat != nil && state.phase != .reveal && pending == nil }

    var body: some View {
        VStack(spacing: PlayTheme.spacing) {
            if state.phase == .reveal, let code = state.code {
                HStack {
                    Text("Code").font(.headline)
                    Spacer()
                    pegs(code)
                }
                .padding(8)
                .background(PlayTheme.surface, in: RoundedRectangle(cornerRadius: Theme.radius))
            }
            history
            if state.phase == .reveal {
                if !session.status.isFinished {
                    Button("Next round") { session.send(.nextRound) }
                        .buttonStyle(.borderedProminent)
                        .disabled(session.actingSeat == nil)
                }
            } else if session.actingSeat != nil {
                input
            }
        }
        .onChange(of: session.viewer) { clearDraft() }
        .onChange(of: session.revision) {
            if let pending, state.round != pending.round || state.phase != pending.phase
                || state.guesses[pending.seat.index].count != pending.count {
                clearDraft()
            }
        }
        .onChange(of: session.lastError) { if session.lastError != nil { pending = nil } }
        .sensoryFeedback(.impact(weight: .medium), trigger: session.revision)
    }

    private var history: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 10) {
                    if state.phase == .reveal {
                        ForEach(session.setup.seats.filter { $0 != state.maker }, id: \.self) { seat in
                            Text(session.name(of: seat)).font(.headline)
                            guessRows(state.guesses[seat.index])
                        }
                    } else {
                        ForEach(session.setup.seats.filter { $0 != session.viewer && $0 != state.maker }, id: \.self) { seat in
                            let count = state.guesses[seat.index].count
                            Text("\(session.name(of: seat)) · \(count) \(count == 1 ? "guess" : "guesses")")
                                .font(.subheadline).foregroundStyle(.secondary)
                        }
                        if let viewer = session.viewer {
                            if viewer == state.maker, let code = state.code {
                                pegs(code)
                            } else {
                                guessRows(state.guesses[viewer.index])
                            }
                        }
                    }
                    Color.clear.frame(height: 1).id("latest")
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .defaultScrollAnchor(.bottom, for: .initialOffset)
            .onChange(of: session.revision) {
                if state.phase == .guessing { proxy.scrollTo("latest", anchor: .bottom) }
            }
        }
    }

    private func guessRows(_ guesses: [CodeCrack.Guess]) -> some View {
        ForEach(guesses.indices, id: \.self) { index in
            let guess = guesses[index]
            if let near = guess.near {
                HStack {
                    pegs(guess.pegs)
                    Spacer()
                    VStack(alignment: .leading, spacing: 4) {
                        feedback(guess.exact, filled: true)
                        feedback(near, filled: false)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(guess.exact) right place, \(near) wrong place")
                }
                .padding(8)
                .background(PlayTheme.surface, in: RoundedRectangle(cornerRadius: Theme.radius))
            }
        }
    }

    private func feedback(_ count: Int, filled: Bool) -> some View {
        HStack(spacing: 4) {
            ForEach(0..<state.pegCount, id: \.self) { index in
                Circle().fill(filled && index < count ? Color.primary : .clear)
                    .overlay { if !filled && index < count { Circle().strokeBorder(.primary) } }
                    .frame(width: 7, height: 7)
            }
        }
    }

    private var input: some View {
        VStack(spacing: 8) {
            HStack(spacing: 4) {
                ForEach(0..<state.pegCount, id: \.self) { index in
                    Button {
                        slots[index] = nil
                    } label: {
                        ZStack {
                            RoundedRectangle(cornerRadius: Theme.radius).fill(PlayTheme.surface)
                            if let peg = slots[index] { pegIcon(peg) }
                        }
                        .frame(width: 44, height: 44)
                    }
                    .buttonStyle(.plain)
                    .disabled(!editing || slots[index] == nil)
                    .accessibilityLabel("Peg \(index + 1), \(slots[index].map { names[$0] } ?? "empty")")
                    .accessibilityHint("Clears this peg")
                }
            }
            ViewThatFits(in: .horizontal) {
                palette(0..<state.colors)
                VStack(spacing: 2) {
                    palette(0..<4)
                    palette(4..<state.colors)
                }
            }
            Button(state.phase == .setting ? "Set code" : "Guess") { submit() }
                .buttonStyle(.borderedProminent)
                .disabled(!editing || !state.isValid(draft))
        }
    }

    private func palette(_ range: Range<Int>) -> some View {
        HStack(spacing: 0) {
            ForEach(range, id: \.self) { peg in
                Button {
                    if let slot = slots.prefix(state.pegCount).firstIndex(where: { $0 == nil }) {
                        slots[slot] = peg
                    }
                } label: {
                    pegIcon(peg).frame(width: 44, height: 44).contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!editing || draft.count == state.pegCount || (!state.allowsRepeats && draft.contains(peg)))
                .accessibilityLabel(names[peg])
            }
        }
        .fixedSize(horizontal: true, vertical: false)
    }

    private func pegs(_ values: [Int]) -> some View {
        HStack(spacing: 8) {
            ForEach(values.indices, id: \.self) { pegIcon(values[$0]) }
        }
    }

    private func pegIcon(_ peg: Int) -> some View {
        Image(systemName: symbols[peg])
            .font(.body)
            .foregroundStyle(colors[peg])
            .accessibilityLabel(names[peg])
    }

    private func submit() {
        guard let seat = session.actingSeat else { return }
        pending = Submission(seat: seat, round: state.round, phase: state.phase, count: state.guesses[seat.index].count)
        session.send(state.phase == .setting ? .setCode(draft) : .guess(draft))
    }

    private func clearDraft() {
        slots = Array(repeating: nil, count: 5)
        pending = nil
    }
}
