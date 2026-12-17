import PlayCore
import SwiftUI

struct BoxedInScreen: View {
    @State private var session: GameSession<BoxedIn>

    init(launch: GameLaunch) {
        _session = State(initialValue: GameSession(launch: launch))
    }

    var body: some View {
        GameScaffold(session: session) { BoxedInBoard(session: session) }
    }
}

private struct BoxedInBoard: View {
    let session: GameSession<BoxedIn>

    private var state: BoxedIn.State { session.view }

    var body: some View {
        VStack(spacing: PlayTheme.spacing) {
            GeometryReader { geometry in
                let side = min(geometry.size.width, geometry.size.height)
                let step = max(0, side - 48) / CGFloat(state.dots - 1)
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: Theme.radius).fill(PlayTheme.surface)
                    ForEach(state.boxes.indices, id: \.self) { index in
                        box(index)
                            .frame(width: step, height: step)
                            .position(x: 24 + (CGFloat(index % (state.dots - 1)) + 0.5) * step,
                                      y: 24 + (CGFloat(index / (state.dots - 1)) + 0.5) * step)
                            .allowsHitTesting(false)
                    }
                    ForEach(state.lines, id: \.self) { line in
                        edge(line, step: step)
                    }
                    ForEach(0..<(state.dots * state.dots), id: \.self) { index in
                        Circle().fill(.primary).frame(width: 8, height: 8)
                            .position(x: 24 + CGFloat(index % state.dots) * step,
                                      y: 24 + CGFloat(index / state.dots) * step)
                            .allowsHitTesting(false)
                            .accessibilityHidden(true)
                    }
                }
                .frame(width: side, height: side)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }

            HStack(spacing: PlayTheme.spacing) {
                ForEach(session.setup.seats, id: \.self) { seat in
                    HStack(spacing: 5) {
                        Circle().fill(PlayTheme.color(seat)).frame(width: 8, height: 8)
                        Text(state.scores[seat.index], format: .number).monospacedDigit()
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel("\(session.name(of: seat)), \(state.scores[seat.index]) points")
                }
            }
            .font(.subheadline)
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: session.revision)
    }

    @ViewBuilder
    private func box(_ index: Int) -> some View {
        if let owner = state.boxes[index] {
            let seat = Seat(owner)
            PlayTheme.color(seat).opacity(0.25)
                .overlay { Text(session.name(of: seat).prefix(1)).font(.caption.bold()) }
                .accessibilityLabel("Box \(index + 1), claimed by \(session.name(of: seat))")
        } else if state.golden.contains(index) {
            Image(systemName: "star.fill").font(.caption).foregroundStyle(.orange)
                .accessibilityLabel("Worth 3")
        }
    }

    private func edge(_ line: BoxedIn.Line, step: CGFloat) -> some View {
        let owner = state.owner(of: line)
        let label = "\(line.horizontal ? "Horizontal" : "Vertical") line, row \(line.row + 1), column \(line.col + 1)"
        let offset: CGFloat = max(0, step - 8)
        return Button {
            session.send(.draw(line))
        } label: {
            Canvas { context, size in
                let center = CGPoint(x: size.width / 2, y: size.height / 2)
                let dx = line.horizontal ? offset / 2 : 0
                let dy = line.horizontal ? 0 : offset / 2
                var path = Path()
                path.move(to: CGPoint(x: center.x - dx, y: center.y - dy))
                path.addLine(to: CGPoint(x: center.x + dx, y: center.y + dy))
                let color = owner.map { PlayTheme.color(Seat($0)) } ?? PlayTheme.line
                context.stroke(path, with: .color(color),
                               style: StrokeStyle(lineWidth: owner == nil ? 1 : 4, lineCap: .round,
                                                  dash: owner == nil ? [3, 4] : []))
            }
            .frame(width: line.horizontal ? max(step, 44) : 44,
                   height: line.horizontal ? 44 : max(step, 44))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(owner != nil || session.actingSeat == nil)
        .allowsHitTesting(owner == nil && session.actingSeat != nil)
        .accessibilityLabel(label)
        .accessibilityValue(owner.map { session.name(of: Seat($0)) } ?? "Empty")
        .position(x: 24 + (CGFloat(line.col) + (line.horizontal ? 0.5 : 0)) * step,
                  y: 24 + (CGFloat(line.row) + (line.horizontal ? 0 : 0.5)) * step)
    }
}
