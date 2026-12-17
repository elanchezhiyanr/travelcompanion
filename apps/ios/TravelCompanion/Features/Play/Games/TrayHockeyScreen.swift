import PlayCore
import SwiftUI

struct TrayHockeyScreen: View {
    @State private var session: GameSession<TrayHockey>

    init(launch: GameLaunch) {
        _session = State(initialValue: GameSession(launch: launch))
    }

    var body: some View {
        GameScaffold(session: session) {
            TrayHockeyBoard(session: session)
        }
    }
}

private struct TrayHockeyBoard: View {
    let session: GameSession<TrayHockey>
    @GestureState private var finger: TrayHockey.Point?

    private var table: Bool { session.mode == .table }
    private var flipped: Bool { !table && session.localSeats.first == 1 }

    var body: some View {
        GeometryReader { geometry in
            let width = min(geometry.size.width, geometry.size.height / TrayHockey.height)
            let height = width * TrayHockey.height
            ZStack {
                TimelineView(.animation(paused: session.status.isFinished)) { _ in
                    rink(session.view, width: width)
                }
                .accessibilityHidden(true)

                scores(width: width, height: height)
                    .allowsHitTesting(false)

                if session.view.serveTimer > 0, session.view.lastGoalBy == nil {
                    Text("\(max(1, Int(ceil(session.view.serveTimer / 0.4))))")
                        .font(.largeTitle.bold().monospacedDigit())
                        .padding(12)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Theme.radius))
                        .accessibilityLabel("Serve in \(max(1, Int(ceil(session.view.serveTimer / 0.4))))")
                        .allowsHitTesting(false)
                }

                if table {
                    VStack(spacing: 0) {
                        touchArea(seat: 1, width: width, height: height / 2)
                        touchArea(seat: 0, width: width, height: height / 2, offset: height / 2)
                    }
                } else if let seat = session.localSeats.first {
                    touchArea(seat: seat, width: width, height: height, optimistic: true)
                }
            }
            .frame(width: width, height: height)
            .background(PlayTheme.surface)
            .clipShape(RoundedRectangle(cornerRadius: Theme.radius))
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .sensoryFeedback(.success, trigger: session.view.scores.reduce(0, +)) { old, new in new > old }
        .sensoryFeedback(.impact(weight: .light), trigger: session.view.hits) { old, new in new > old }
    }

    private func rink(_ state: TrayHockey.State, width: CGFloat) -> some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            var line = Path()
            line.move(to: CGPoint(x: 0, y: center.y))
            line.addLine(to: CGPoint(x: size.width, y: center.y))
            line.addEllipse(in: CGRect(x: center.x - width * 0.13, y: center.y - width * 0.13,
                                       width: width * 0.26, height: width * 0.26))
            context.stroke(line, with: .color(PlayTheme.line), lineWidth: 1)
            for seat in [Seat(0), Seat(1)] {
                let bottom = (seat == 0) != flipped
                let goalWidth = width * state.goalWidth
                let goal = CGRect(x: (width - goalWidth) / 2, y: bottom ? size.height - 6 : 0,
                                  width: goalWidth, height: 6)
                let color = PlayTheme.color(seat)
                context.fill(Path(roundedRect: goal, cornerRadius: 3), with: .color(color))
                let position = session.localSeats.first == seat && !table
                    ? finger ?? state.mallets[seat.index].position
                    : state.mallets[seat.index].position
                let disc = circle(at: position, radius: TrayHockey.malletRadius, width: width)
                context.fill(Path(ellipseIn: disc), with: .color(color))
                context.stroke(Path(ellipseIn: disc.insetBy(dx: width * 0.014, dy: width * 0.014)),
                               with: .color(.white.opacity(0.65)), lineWidth: 2)
            }
            for puck in state.pucks {
                context.fill(Path(ellipseIn: circle(at: puck.position, radius: TrayHockey.puckRadius, width: width)),
                             with: .foreground)
            }
        }
    }

    private func circle(at point: TrayHockey.Point, radius: Double, width: CGFloat) -> CGRect {
        let x = flipped ? 1 - point.x : point.x
        let y = flipped ? TrayHockey.height - point.y : point.y
        return CGRect(x: width * (x - radius), y: width * (y - radius),
                      width: width * radius * 2, height: width * radius * 2)
    }

    private func scores(width: CGFloat, height: CGFloat) -> some View {
        ForEach([Seat(0), Seat(1)], id: \.self) { seat in
            let bottom = (seat == 0) != flipped
            Text("\(session.view.scores[seat.index])")
                .font(.largeTitle.bold().monospacedDigit())
                .foregroundStyle(PlayTheme.color(seat))
                .rotationEffect(.degrees(table && seat == 1 ? 180 : 0))
                .position(x: width * (bottom ? 0.82 : 0.18), y: height / 2 + (bottom ? 28 : -28))
                .accessibilityLabel("\(session.displayName(of: seat)), \(session.view.scores[seat.index]) goals")
        }
    }

    private func touchArea(
        seat: Seat, width: CGFloat, height: CGFloat, offset: CGFloat = 0, optimistic: Bool = false
    ) -> some View {
        let enabled = session.actingSeat != nil && session.localSeats.contains(seat)
        return Color.clear
            .frame(width: width, height: height)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .updating($finger) { value, finger, _ in
                        if optimistic && enabled && width > 0 {
                            finger = point(value.location, offset: offset, width: width, seat: seat)
                        }
                    }
                    .onChanged { value in
                        guard enabled, width > 0 else { return }
                        let target = point(value.location, offset: offset, width: width, seat: seat)
                        session.send(.move(x: target.x, y: target.y), as: seat)
                    }
            )
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(session.displayName(of: seat)) mallet")
            .accessibilityAdjustableAction { direction in
                guard enabled else { return }
                let target = session.view.targets[seat.index]
                let delta: Double = direction == .increment ? 0.1 : -0.1
                session.send(.move(x: target.x + (flipped ? -delta : delta), y: target.y), as: seat)
            }
            .accessibilityAction(named: "Move toward centre") { moveVertically(seat, inward: true) }
            .accessibilityAction(named: "Move toward goal") { moveVertically(seat, inward: false) }
    }

    private func moveVertically(_ seat: Seat, inward: Bool) {
        guard session.actingSeat != nil, session.localSeats.contains(seat) else { return }
        let target = session.view.targets[seat.index]
        let delta: Double = (seat == 0) == inward ? -0.1 : 0.1
        session.send(.move(x: target.x, y: target.y + delta), as: seat)
    }

    private func point(_ location: CGPoint, offset: CGFloat, width: CGFloat, seat: Seat) -> TrayHockey.Point {
        let x = location.x / width
        let y = (location.y + offset) / width
        return TrayHockey.clamp(.init(x: flipped ? 1 - x : x, y: flipped ? TrayHockey.height - y : y), for: seat)
    }
}
