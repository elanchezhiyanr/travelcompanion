import PlayCore
import SwiftUI

struct CarromScreen: View {
    @State private var session: GameSession<Carrom>

    init(launch: GameLaunch) {
        _session = State(initialValue: GameSession(launch: launch))
    }

    var body: some View {
        GameScaffold(session: session) {
            CarromBoard(session: session)
        }
    }
}

private struct CarromBoard: View {
    let session: GameSession<Carrom>
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var placement = 0.5
    @State private var pull = SIMD2<Double>.zero
    @State private var dragMode: DragMode?
    @State private var gestureStarted = false
    @State private var dragStartPlacement = 0.5
    @State private var playback: [Shot] = []
    @State private var shotStart = Date.now
    @State private var waitingForShot = false
    @State private var accessibleAngle = 0.0
    @State private var accessiblePower = 0.6

    private enum DragMode { case placing, aiming }

    private struct Shot {
        let frames: [Carrom.Frame]
        let shooter: Seat
    }

    private let wood = Color(red: 0.93, green: 0.85, blue: 0.70)
    private let trim = Color(red: 0.45, green: 0.30, blue: 0.18)
    private let queen = Color(red: 0.80, green: 0.15, blue: 0.20)
    private let pockets: [SIMD2<Double>] = [SIMD2(0.045, 0.045), SIMD2(0.955, 0.045),
                                           SIMD2(0.955, 0.955), SIMD2(0.045, 0.955)]

    private var state: Carrom.State { session.view }
    private var side: Int { Carrom.side(for: state.toMove, playerCount: state.scores.count) }
    private var orientation: Int {
        guard session.mode == .nearby || session.mode == .solo, let local = session.localSeats.first else { return 0 }
        return Carrom.side(for: session.actingSeat ?? local, playerCount: state.scores.count)
    }
    private var canShoot: Bool { session.actingSeat != nil && playback.isEmpty && !waitingForShot }
    private var striker: SIMD2<Double> { Carrom.baseline(position: placement, side: side) }
    private var power: Double { min(1, hypot(pull.x, pull.y) / 0.23) }

    var body: some View {
        VStack(spacing: PlayTheme.spacing) {
            GeometryReader { geometry in
                let width = min(geometry.size.width, geometry.size.height, 560)
                board(width: max(0, width - 20))
                    .padding(10)
                    .background(trim, in: RoundedRectangle(cornerRadius: Theme.radius))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            PlayerStrip(session: session, scores: state.scores)
            if let foul = state.lastFoul, playback.isEmpty {
                Text(foul).font(.subheadline).foregroundStyle(.red).lineLimit(1)
            }
        }
        .onChange(of: state.shots) { previous, current in
            waitingForShot = false
            if current < previous { playback.removeAll() }
            guard current > previous, !reduceMotion, !state.lastShot.isEmpty, let shooter = state.lastShooter else { return }
            if playback.isEmpty { shotStart = .now }
            playback.append(Shot(frames: state.lastShot, shooter: shooter))
        }
        .onChange(of: session.revision) {
            gestureStarted = false
            dragMode = nil
            pull = .zero
        }
        .onChange(of: state.toMove) {
            placement = 0.5
            accessibleAngle = 0
            accessiblePower = 0.6
        }
        .onChange(of: session.lastError) { _, error in
            if error != nil { waitingForShot = false }
        }
        .onChange(of: reduceMotion) {
            if reduceMotion { playback.removeAll() }
        }
        .task(id: playback.isEmpty) {
            while let shot = playback.first, !Task.isCancelled {
                let duration = Double(shot.frames.count) / 30
                do { try await Task.sleep(for: .seconds(duration)) } catch { return }
                guard !playback.isEmpty else { return }
                shotStart = .now
                playback.removeFirst()
            }
        }
        .task(id: waitingForShot) {
            guard waitingForShot else { return }
            do { try await Task.sleep(for: .seconds(3)) } catch { return }
            waitingForShot = false
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: session.revision)
    }

    private func board(width: CGFloat) -> some View {
        TimelineView(.animation(paused: playback.isEmpty)) { timeline in
            Canvas { context, _ in
                drawBoard(context, width: width)
                if let shot = playback.first {
                    let elapsed = max(0, timeline.date.timeIntervalSince(shotStart))
                    let frame = shot.frames[min(shot.frames.count - 1, Int(elapsed * 30))]
                    for index in frame.positions.indices where !frame.isPocketed(index) {
                        let position = frame.positions[index]
                        drawPiece(context, index: index, position: SIMD2(Double(position.x), Double(position.y)),
                                  shooter: shot.shooter, width: width)
                    }
                } else {
                    for (index, coin) in state.coins.enumerated() where coin.pocketedBy == nil {
                        drawPiece(context, index: index, position: SIMD2(coin.x, coin.y),
                                  shooter: state.toMove, width: width)
                    }
                    if state.outcome == nil {
                        drawPiece(context, index: state.coins.count, position: striker, shooter: state.toMove, width: width)
                    }
                    if dragMode == .aiming, power > 0 { drawAim(context, width: width) }
                }
            }
        }
        .frame(width: width, height: width)
        .contentShape(Rectangle())
        .gesture(strikerGesture(width: width))
        .accessibilityRepresentation {
            VStack {
                Text("Carrom board")
                    .accessibilityValue(boardSummary)
                if canShoot {
                    Text("Striker position")
                        .accessibilityValue(placement.formatted(.percent.precision(.fractionLength(0))))
                        .accessibilityAdjustableAction { direction in
                            adjust(direction, value: &placement, step: 0.05, range: 0...1)
                        }
                    Text("Aim")
                        .accessibilityValue("\(Int(accessibleAngle * 180 / .pi)) degrees from centre")
                        .accessibilityAdjustableAction { direction in
                            adjust(direction, value: &accessibleAngle, step: .pi / 36, range: -.pi / 2 ... .pi / 2)
                        }
                    Text("Power")
                        .accessibilityValue(accessiblePower.formatted(.percent.precision(.fractionLength(0))))
                        .accessibilityAdjustableAction { direction in
                            adjust(direction, value: &accessiblePower, step: 0.05, range: 0.05...1)
                        }
                    Button("Strike") {
                        let angle = -.pi / 2 - Double(side) * .pi / 2 + accessibleAngle
                        send(angle: angle, power: accessiblePower)
                    }
                    .disabled(!Carrom.canPlace(placement, for: state.toMove, in: state))
                }
            }
        }
    }

    private var boardSummary: String {
        let remaining = state.coins.filter { $0.pocketedBy == nil }
        let whites = remaining.count { $0.kind == .white }
        let blacks = remaining.count { $0.kind == .black }
        let queen = remaining.contains { $0.kind == .queen } ? "Queen on board" :
            state.queenPendingCover != nil ? "Queen needs cover" : "Queen pocketed"
        return "\(whites) white, \(blacks) black. \(queen)"
    }

    private func adjust(_ direction: AccessibilityAdjustmentDirection, value: inout Double,
                        step: Double, range: ClosedRange<Double>) {
        switch direction {
        case .increment: value = min(range.upperBound, value + step)
        case .decrement: value = max(range.lowerBound, value - step)
        @unknown default: break
        }
    }

    private func strikerGesture(width: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                guard canShoot, width > 0 else { return }
                if !gestureStarted {
                    gestureStarted = true
                    let center = point(striker, width: width)
                    guard hypot(value.startLocation.x - center.x, value.startLocation.y - center.y) <= max(22, width * 0.045) else {
                        return
                    }
                    let delta = localVector(value.translation, width: width)
                    dragMode = abs(delta.x) > abs(delta.y) * 1.2 ? .placing : .aiming
                    dragStartPlacement = placement
                }
                guard let dragMode else { return }
                if dragMode == .placing {
                    let delta = localVector(value.translation, width: width)
                    placement = min(1, max(0, dragStartPlacement + delta.x / 0.64))
                } else {
                    pull = worldVector(value.translation, width: width)
                }
            }
            .onEnded { _ in
                defer {
                    gestureStarted = false
                    dragMode = nil
                    pull = .zero
                }
                guard canShoot, dragMode == .aiming, power >= 0.05 else { return }
                send(angle: atan2(-pull.y, -pull.x), power: power)
            }
    }

    private func send(angle: Double, power: Double) {
        if Carrom.canPlace(placement, for: state.toMove, in: state) {
            waitingForShot = true
        }
        session.send(.strike(position: placement, angle: angle, power: power))
    }

    private func worldVector(_ translation: CGSize, width: CGFloat) -> SIMD2<Double> {
        let center = SIMD2(0.5, 0.5)
        let motion = SIMD2(Double(translation.width / width), Double(translation.height / width))
        return Carrom.rotate(center + motion, quarterTurns: orientation) - center
    }

    private func localVector(_ translation: CGSize, width: CGFloat) -> SIMD2<Double> {
        let center = SIMD2(0.5, 0.5)
        return Carrom.rotate(center + worldVector(translation, width: width), quarterTurns: -side) - center
    }

    private func point(_ position: SIMD2<Double>, width: CGFloat) -> CGPoint {
        let oriented = Carrom.rotate(position, quarterTurns: -orientation)
        return CGPoint(x: CGFloat(oriented.x) * width, y: CGFloat(oriented.y) * width)
    }

    private func disc(_ center: CGPoint, radius: CGFloat) -> Path {
        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
    }

    private func drawBoard(_ context: GraphicsContext, width: CGFloat) {
        context.fill(Path(roundedRect: CGRect(x: 0, y: 0, width: width, height: width), cornerRadius: 3),
                     with: .color(wood))
        let center = CGPoint(x: width / 2, y: width / 2)
        context.stroke(disc(center, radius: width * 0.085), with: .color(trim), lineWidth: 1)
        for pocket in pockets {
            context.fill(disc(point(pocket, width: width), radius: width * 0.045), with: .color(.black.opacity(0.88)))
        }
        let highlighted = playback.first?.shooter ?? state.toMove
        for baselineSide in 0..<4 {
            let active = state.outcome == nil && baselineSide == Carrom.side(for: highlighted, playerCount: state.scores.count)
            let color = active ? PlayTheme.color(highlighted) : trim.opacity(0.75)
            for y in [0.85, 0.88] {
                var line = Path()
                let start = Carrom.rotate(SIMD2(0.18, y), quarterTurns: baselineSide)
                let end = Carrom.rotate(SIMD2(0.82, y), quarterTurns: baselineSide)
                line.move(to: point(start, width: width))
                line.addLine(to: point(end, width: width))
                context.stroke(line, with: .color(color), lineWidth: active ? 2 : 1)
            }
        }
    }

    private func drawPiece(_ context: GraphicsContext, index: Int, position: SIMD2<Double>, shooter: Seat, width: CGFloat) {
        let isStriker = index == state.coins.count
        let color: Color
        if isStriker {
            color = PlayTheme.color(shooter)
        } else {
            switch state.coins[index].kind {
            case .white: color = Color(red: 0.99, green: 0.97, blue: 0.91)
            case .black: color = Color(white: 0.19)
            case .queen: color = queen
            }
        }
        let radius = isStriker ? Carrom.strikerRadius : Carrom.coinRadius
        let path = disc(point(position, width: width), radius: radius * width)
        context.fill(path, with: .color(color))
        let blocked = isStriker && playback.isEmpty && !Carrom.canPlace(placement, for: shooter, in: state)
        context.stroke(path, with: .color(blocked ? .red : trim), lineWidth: blocked ? 2 : 0.8)
    }

    private func drawAim(_ context: GraphicsContext, width: CGFloat) {
        let center = point(striker, width: width)
        let end = point(striker - pull * 2.6, width: width)
        let color = PlayTheme.color(state.toMove)
        var aim = Path()
        aim.move(to: center)
        aim.addLine(to: end)
        context.stroke(aim, with: .color(color), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [1, 5]))
        var arc = Path()
        arc.addArc(center: center, radius: width * 0.045, startAngle: .degrees(-90),
                   endAngle: .degrees(-90 + power * 360), clockwise: false)
        context.stroke(arc, with: .color(color), style: StrokeStyle(lineWidth: 3, lineCap: .round))
    }
}
