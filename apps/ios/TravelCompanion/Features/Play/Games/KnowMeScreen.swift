import PlayCore
import SwiftUI

struct KnowMeScreen: View {
    @State private var session: GameSession<KnowMe>

    init(launch: GameLaunch) {
        _session = State(initialValue: GameSession(launch: launch))
    }

    var body: some View {
        GameScaffold(session: session) {
            KnowMeBoard(session: session)
        }
    }
}

private struct KnowMeBoard: View {
    let session: GameSession<KnowMe>
    @State private var questionText = ""
    @State private var options = ["", ""]

    private var state: KnowMe.State { session.view }
    private var isSpotlight: Bool { session.viewer == state.spotlight }
    private var canAct: Bool { session.actingSeat != nil && session.handoffSeat == nil }

    var body: some View {
        GeometryReader { geometry in
            ScrollView {
                VStack(spacing: PlayTheme.spacing) {
                    VStack(spacing: PlayTheme.spacing) {
                        Text("Round \(state.round) of \(state.rounds)")
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                        if let question = state.question {
                            questionCard(question)
                        } else if isSpotlight && canAct {
                            composer
                        } else {
                            Text("Waiting for \(session.name(of: state.spotlight)) to write a question")
                                .multilineTextAlignment(.center)
                        }
                    }
                    .padding()
                    .frame(maxWidth: 460)
                    .background(PlayTheme.surface, in: RoundedRectangle(cornerRadius: Theme.radius))
                    PlayerStrip(session: session, scores: state.scores)
                }
                .frame(maxWidth: .infinity, minHeight: geometry.size.height)
            }
        }
        .onChange(of: state.round) { resetComposer() }
        .onChange(of: session.setup.round) { resetComposer() }
        .sensoryFeedback(.impact(weight: .light), trigger: session.revision)
    }

    private func questionCard(_ question: KnowMeQuestion) -> some View {
        VStack(spacing: PlayTheme.spacing) {
            Text(state.revealing ? "\(session.name(of: state.spotlight))'s answer"
                 : isSpotlight ? "Answer for yourself" : "What did \(session.name(of: state.spotlight)) pick?")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Text(question.text)
                .font(.title2.bold())
                .multilineTextAlignment(.center)
            ForEach(question.options.indices, id: \.self) { index in
                optionRow(question.options[index], index: index)
            }

            if state.revealing {
                if canAct && isSpotlight {
                    Button("Next") { session.send(.next) }
                        .buttonStyle(.borderedProminent)
                }
            } else if let viewer = session.viewer, state.answered[viewer.index] {
                let waiting = state.answered.indices.filter { !state.answered[$0] }.map { session.name(of: Seat($0)) }
                Text("Waiting for \(waiting.formatted(.list(type: .and)))")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private func optionRow(_ option: String, index: Int) -> some View {
        let highlightedSeat = state.revealing ? state.spotlight : session.viewer
        let selected = highlightedSeat.map { state.choices[$0.index] == index } ?? false
        let tint = highlightedSeat.map(PlayTheme.color) ?? .accentColor
        return VStack(alignment: .leading, spacing: 4) {
            Button {
                session.send(isSpotlight ? .answer(index) : .guess(index))
            } label: {
                HStack {
                    Text(option)
                        .multilineTextAlignment(.leading)
                    Spacer()
                    if selected {
                        Image(systemName: "checkmark").foregroundStyle(tint)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .frame(minHeight: 52)
                .background(selected ? tint.opacity(0.2) : Color.clear, in: RoundedRectangle(cornerRadius: Theme.radius))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.radius)
                        .strokeBorder(selected ? tint : PlayTheme.line)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(!canAct || state.revealing)
            .accessibilityAddTraits(selected ? .isSelected : [])

            if state.revealing {
                let guessers = session.setup.seats.filter { $0 != state.spotlight && state.choices[$0.index] == index }
                if !guessers.isEmpty {
                    ScrollView(.horizontal) {
                        HStack(spacing: 4) {
                            ForEach(guessers, id: \.self) { seat in
                                Text(session.name(of: seat))
                                    .font(.caption)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(PlayTheme.color(seat).opacity(0.2), in: Capsule())
                            }
                        }
                    }
                    .scrollIndicators(.hidden)
                }
            }
        }
    }

    private var composer: some View {
        VStack(spacing: PlayTheme.spacing) {
            TextField("Question", text: $questionText, axis: .vertical)
                .textFieldStyle(.roundedBorder)
            ForEach(options.indices, id: \.self) { index in
                HStack {
                    TextField("Option \(index + 1)", text: $options[index])
                        .textFieldStyle(.roundedBorder)
                    if options.count > 2 {
                        Button {
                            options.remove(at: index)
                        } label: {
                            Image(systemName: "minus.circle")
                                .frame(minWidth: 44, minHeight: 44)
                        }
                        .accessibilityLabel("Remove option \(index + 1)")
                    }
                }
            }
            if options.count < 4 {
                Button("Add option") { options.append("") }
            }
            Button("Ask") { session.send(.ask(questionText, options)) }
                .buttonStyle(.borderedProminent)
                .disabled(!([questionText] + options).allSatisfy {
                    (1...120).contains($0.trimmingCharacters(in: .whitespacesAndNewlines).count)
                })
        }
    }

    private func resetComposer() {
        questionText = ""
        options = ["", ""]
    }
}
