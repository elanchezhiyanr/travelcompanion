import PlayCore
import SwiftUI

struct DoodleGuessScreen: View {
    @State private var session: GameSession<DoodleGuess>

    init(launch: GameLaunch) {
        _session = State(initialValue: GameSession(launch: launch))
    }

    var body: some View {
        GameScaffold(session: session, keepsake: keepsake) {
            DoodleGuessBoard(session: session)
        }
    }

    private func keepsake() -> Data? {
        guard !session.view.lastWord.isEmpty else { return nil }
        let renderer = ImageRenderer(content: DoodleGuessCanvas(strokes: session.view.lastDrawing)
            .frame(width: 512, height: 512))
        renderer.scale = 1
        return renderer.uiImage?.pngData()
    }
}

private struct DoodleGuessBoard: View {
    let session: GameSession<DoodleGuess>
    @State private var color: UInt8 = 0
    @State private var width: UInt8 = 2
    @State private var points: [UInt16] = []
    @State private var guess = ""
    @State private var secondsLeft = 0
    @State private var didTimeUp = false
    @GestureState private var peeking = false

    private var state: DoodleGuess.State { session.view }
    private var isArtist: Bool { session.actingSeat == state.artist && session.handoffSeat == nil }
    private var drawing: Bool { !state.revealing && !session.status.isFinished }
    private var canDraw: Bool { isArtist && drawing && !didTimeUp }

    private var canTick: Bool {
        drawing && session.handoffSeat == nil && (session.mode == .nearby || isArtist)
    }

    private var draft: [DoodleGuess.Stroke] {
        guard canDraw, !points.isEmpty else { return state.strokes }
        let stroke = DoodleGuess.Stroke(points: points, color: color, width: width)
        return state.oneLine ? [stroke] : state.strokes + [stroke]
    }

    var body: some View {
        ScrollView {
            VStack(spacing: PlayTheme.spacing) {
                Text("Round \(state.round) of \(state.rounds)")
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                if state.revealing {
                    reveal
                } else {
                    header
                }
                canvas
                if canDraw {
                    toolbar
                    if session.mode == .passAndPlay { awards }
                } else if drawing && session.mode == .nearby, let seat = session.localSeats.first, seat != state.artist {
                    guessField(for: seat)
                }
            }
            .frame(maxWidth: 460)
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .safeAreaPadding(.bottom, session.status.isFinished ? 200 : 0)
        .onChange(of: state.round) { reset() }
        .onChange(of: session.setup.round) { reset() }
        .task(id: ClockID(match: session.setup.round, round: state.round, active: canTick)) {
            guard canTick else { return }
            let end = Date.now.addingTimeInterval(TimeInterval(state.seconds))
            secondsLeft = state.seconds
            while !Task.isCancelled {
                secondsLeft = max(0, Int(ceil(end.timeIntervalSinceNow)))
                if secondsLeft == 0 {
                    if canDraw { endDrawing() }
                    return
                }
                try? await Task.sleep(for: .milliseconds(150))
            }
        }
        .sensoryFeedback(.impact(weight: .light), trigger: session.revision)
    }

    private struct ClockID: Equatable {
        let match: Int
        let round: Int
        let active: Bool
    }

    private var header: some View {
        VStack(spacing: 4) {
            Text(Duration.seconds(secondsLeft).formatted(.time(pattern: .minuteSecond)))
                .font(.title2.bold().monospacedDigit())
                .foregroundStyle(secondsLeft < 10 ? Color.red : Color.primary)
                .accessibilityLabel("\(secondsLeft) seconds left")
            if isArtist {
                if session.mode == .passAndPlay && secondsLeft <= state.seconds - 3 {
                    Button { } label: {
                        Text(peeking ? "Draw: \(state.word)" : "Hold to peek")
                    }
                    .buttonStyle(.bordered)
                    .simultaneousGesture(
                        DragGesture(minimumDistance: 0).updating($peeking) { _, held, _ in held = true }
                    )
                    .accessibilityAction(named: "Read the word") {
                        AccessibilityNotification.Announcement(state.word).post()
                    }
                } else {
                    Text("Draw: \(state.word)").font(.title3.bold())
                }
            } else {
                Text(state.word)
                    .font(.title3.monospaced())
                    .accessibilityLabel("Hidden word, \(state.wordLength) characters")
            }
        }
        .frame(minHeight: 68)
    }

    private var canvas: some View {
        GeometryReader { geometry in
            DoodleGuessCanvas(strokes: draft)
                .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
                .overlay {
                    RoundedRectangle(cornerRadius: Theme.radius)
                        .strokeBorder(PlayTheme.line)
                        .allowsHitTesting(false)
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            guard canDraw else { return }
                            if points.isEmpty { addPoint(value.startLocation, size: geometry.size) }
                            addPoint(value.location, size: geometry.size)
                        }
                        .onEnded { value in
                            defer { points = [] }
                            guard canDraw else { return }
                            addPoint(value.location, size: geometry.size)
                            guard !points.isEmpty else { return }
                            session.send(.stroke(.init(points: points, color: color, width: width)))
                        },
                    including: canDraw ? .all : .none
                )
                .accessibilityLabel("Drawing canvas")
                .accessibilityValue("\(state.strokes.count) strokes")
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private var toolbar: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 0) {
                colors
                tools
            }
            VStack(spacing: 0) {
                colors
                tools
            }
        }
    }

    private var colors: some View {
        HStack(spacing: 0) {
            ForEach(DoodleGuessCanvas.palette.indices, id: \.self) { index in
                Button {
                    color = UInt8(index)
                } label: {
                    Circle()
                        .fill(DoodleGuessCanvas.palette[index])
                        .frame(width: 20, height: 20)
                        .padding(4)
                        .overlay {
                            if color == index {
                                Circle().strokeBorder(Color.primary, lineWidth: 2)
                            }
                        }
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(DoodleGuessCanvas.colorNames[index])
                .accessibilityAddTraits(color == index ? .isSelected : [])
            }
        }
    }

    private var tools: some View {
        HStack(spacing: 0) {
            ForEach(1...3, id: \.self) { index in
                Button {
                    width = UInt8(index)
                } label: {
                    Circle().fill(width == index ? Color.accentColor : Color.primary)
                        .frame(width: CGFloat(index * 4 + 2), height: CGFloat(index * 4 + 2))
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(["Thin", "Medium", "Thick"][index - 1])
                .accessibilityAddTraits(width == index ? .isSelected : [])
            }
            Button {
                session.send(.undo)
            } label: {
                Image(systemName: "arrow.uturn.backward")
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("Undo stroke")
            .disabled(state.strokes.isEmpty)

            Button {
                session.send(.clear)
            } label: {
                Image(systemName: "trash")
                    .frame(minWidth: 44, minHeight: 44)
            }
            .accessibilityLabel("Clear drawing")
            .disabled(state.strokes.isEmpty)
        }
    }

    private var awards: some View {
        VStack(spacing: 8) {
            Text("Who got it?").font(.headline)
            ScrollView(.horizontal) {
                HStack {
                    ForEach(session.setup.seats.filter { $0 != state.artist }, id: \.self) { seat in
                        Button(session.name(of: seat)) { session.send(.award(seat)) }
                            .tint(PlayTheme.color(seat))
                            .buttonStyle(.bordered)
                            .disabled(state.correct.contains(seat))
                    }
                }
            }
            .scrollIndicators(.hidden)
            HStack {
                Button("Time's up", action: endDrawing).buttonStyle(.bordered)
                if !state.correct.isEmpty {
                    Button("Next") { session.send(.next) }.buttonStyle(.borderedProminent)
                }
            }
        }
    }

    private func guessField(for seat: Seat) -> some View {
        VStack(spacing: 8) {
            if state.correct.contains(seat) {
                Label("You got it", systemImage: "checkmark.circle")
                    .foregroundStyle(.green)
            } else {
                HStack {
                    TextField("Your guess", text: $guess)
                        .textFieldStyle(.roundedBorder)
                        .autocorrectionDisabled()
                        .submitLabel(.go)
                        .onSubmit { sendGuess(as: seat) }
                    Button("Guess") { sendGuess(as: seat) }
                        .buttonStyle(.borderedProminent)
                        .disabled(!validGuess)
                }
            }
            ScrollView(.horizontal) {
                HStack {
                    ForEach(Array(state.recentGuesses.enumerated()), id: \.offset) { _, guess in
                        Text(guess)
                            .font(.caption)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background(PlayTheme.surface, in: Capsule())
                    }
                }
            }
            .scrollIndicators(.hidden)
        }
    }

    private var reveal: some View {
        VStack(spacing: 8) {
            Text(state.word).font(.largeTitle.bold())
            Text(state.correct.isEmpty
                 ? "No correct guesses"
                 : state.correct.map { session.name(of: $0) }.formatted(.list(type: .and)))
            if isArtist {
                Button("Next") { session.send(.next) }.buttonStyle(.borderedProminent)
            }
        }
    }

    private var validGuess: Bool { (1...100).contains(guess.trimmingCharacters(in: .whitespacesAndNewlines).count) }

    private func sendGuess(as seat: Seat) {
        guard drawing, DoodleGuess.canAct(seat, in: state), validGuess else { return }
        session.send(.guess(guess, secondsLeft: secondsLeft), as: seat)
        guess = ""
    }

    private func addPoint(_ point: CGPoint, size: CGSize) {
        guard points.count < 800, size.width > 0, size.height > 0 else { return }
        let x = UInt16((1000 * point.x / size.width).rounded().clampedToCanvas)
        let y = UInt16((1000 * point.y / size.height).rounded().clampedToCanvas)
        if points.count >= 2, points[points.count - 2] == x, points[points.count - 1] == y { return }
        points.append(x)
        points.append(y)
    }

    private func endDrawing() {
        guard canDraw else { return }
        didTimeUp = true
        points = []
        session.send(.timeUp)
    }

    private func reset() {
        points = []
        guess = ""
        didTimeUp = false
        secondsLeft = state.seconds
    }
}

private extension CGFloat {
    var clampedToCanvas: CGFloat { Swift.min(1000, Swift.max(0, self)) }
}

private struct DoodleGuessCanvas: View {
    static let palette: [Color] = [.black, .red, .blue, .green, .orange, .brown]
    static let colorNames = ["Black", "Red", "Blue", "Green", "Orange", "Brown"]
    let strokes: [DoodleGuess.Stroke]

    var body: some View {
        Canvas { context, size in
            for stroke in strokes {
                let points = stride(from: 0, to: stroke.points.count - 1, by: 2).map { index in
                    CGPoint(x: CGFloat(stroke.points[index]) * size.width / 1000,
                            y: CGFloat(stroke.points[index + 1]) * size.height / 1000)
                }
                guard let first = points.first else { continue }
                let color = Self.palette[Int(stroke.color)]
                let width = CGFloat(stroke.width) * size.width / 100
                if points.count == 1 {
                    let dot = CGRect(x: first.x - width / 2, y: first.y - width / 2, width: width, height: width)
                    context.fill(Path(ellipseIn: dot), with: .color(color))
                    continue
                }
                let path = Path { path in
                    path.move(to: first)
                    for (current, next) in zip(points, points.dropFirst()) {
                        let middle = CGPoint(x: (current.x + next.x) / 2, y: (current.y + next.y) / 2)
                        path.addQuadCurve(to: middle, control: current)
                    }
                    if let last = points.last { path.addLine(to: last) }
                }
                context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
            }
        }
        .background(Color.white)
    }
}
