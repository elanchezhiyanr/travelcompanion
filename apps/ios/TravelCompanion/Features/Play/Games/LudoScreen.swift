import PlayCore
import SwiftUI

struct LudoScreen: View {
    @State private var session: GameSession<Ludo>

    init(launch: GameLaunch) {
        _session = State(initialValue: GameSession(launch: launch))
    }

    var body: some View {
        GameScaffold(session: session) {
            LudoBoard(session: session)
        }
    }
}

private struct LudoBoard: View {
    let session: GameSession<Ludo>
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Cell: Hashable {
        let x: Int
        let y: Int
    }

    private struct Token: Identifiable {
        let seat: Seat
        let index: Int
        let position: Int
        let cell: Cell
        let count: Int

        var id: Int { seat.index * 4 + index }
    }

    private static let quadrant = [
        Cell(x: 1, y: 6), Cell(x: 2, y: 6), Cell(x: 3, y: 6), Cell(x: 4, y: 6), Cell(x: 5, y: 6),
        Cell(x: 6, y: 5), Cell(x: 6, y: 4), Cell(x: 6, y: 3), Cell(x: 6, y: 2), Cell(x: 6, y: 1),
        Cell(x: 6, y: 0), Cell(x: 7, y: 0), Cell(x: 8, y: 0)
    ]
    private static let track = (0..<4).flatMap { corner in quadrant.map { rotate($0, corner) } }

    private var state: Ludo.State { session.view }
    private var movable: [Int] { session.actingSeat == nil ? [] : Ludo.movableTokens(in: state) }

    var body: some View {
        VStack(spacing: PlayTheme.spacing) {
            GeometryReader { geometry in
                let width = min(geometry.size.width, geometry.size.height, 560)
                let unit = width / 15
                let boardTokens = tokens
                ZStack(alignment: .topLeading) {
                    Canvas { context, _ in
                        drawBoard(context, unit: unit)
                    }
                    .accessibilityHidden(true)

                    ForEach(boardTokens) { token in
                        let stack = boardTokens.filter { $0.cell == token.cell }
                        let offset = stack.firstIndex { $0.id == token.id } ?? 0
                        let shift = (CGFloat(offset) - CGFloat(stack.count - 1) / 2) * unit * 0.27
                        let inset: CGFloat = token.position >= 56 ? (token.position == 57 ? 0.31 : -0.21) : 0
                        let x = CGFloat(token.cell.x) + 0.5
                        let y = CGFloat(token.cell.y) + 0.5
                        tokenView(token, size: unit * (stack.count > 1 || token.position >= 56 ? 0.52 : 0.86))
                            .position(x: (x + (7.5 - x) * inset) * unit + shift,
                                      y: (y + (7.5 - y) * inset) * unit + shift)
                            .zIndex(token.seat == session.actingSeat ? 1 : 0)
                    }
                }
                .frame(width: width, height: width)
                .background(PlayTheme.surface, in: RoundedRectangle(cornerRadius: Theme.radius))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
            die
            if let eventText {
                Text(eventText)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: session.revision)
    }

    private var die: some View {
        let shouldAnimate = !reduceMotion
        let didRoll = state.phase == .moving || state.lastEvent == .passed
        return Button {
            session.send(.roll)
        } label: {
            Canvas { context, size in
                let roll = state.lastRoll ?? 1
                let corners = roll >= 2 ? [CGPoint(x: 0.28, y: 0.28), CGPoint(x: 0.72, y: 0.72)] : []
                let diagonal = roll >= 4 ? [CGPoint(x: 0.72, y: 0.28), CGPoint(x: 0.28, y: 0.72)] : []
                let middle = roll == 6 ? [CGPoint(x: 0.28, y: 0.5), CGPoint(x: 0.72, y: 0.5)] : []
                let center = roll % 2 == 1 ? [CGPoint(x: 0.5, y: 0.5)] : []
                for pip in corners + diagonal + middle + center {
                    context.fill(Path(ellipseIn: CGRect(x: pip.x * size.width - 3.5, y: pip.y * size.height - 3.5,
                                                        width: 7, height: 7)), with: .foreground)
                }
            }
            .frame(width: 64, height: 64)
            .background(PlayTheme.surface, in: RoundedRectangle(cornerRadius: Theme.radius))
            .keyframeAnimator(initialValue: 0.0, trigger: session.revision) { content, degrees in
                content.rotationEffect(.degrees(shouldAnimate ? degrees : 0))
            } keyframes: { _ in
                if shouldAnimate && didRoll {
                    LinearKeyframe(-9, duration: 0.05)
                    LinearKeyframe(8, duration: 0.07)
                    LinearKeyframe(0, duration: 0.09)
                } else {
                    LinearKeyframe(0, duration: 0)
                }
            }
        }
        .buttonStyle(.plain)
        .disabled(session.actingSeat == nil || state.phase != .rolling)
        .accessibilityLabel("Roll")
        .accessibilityValue(state.lastRoll.map { String($0) } ?? "")
    }

    private var eventText: String? {
        switch state.lastEvent {
        case .captured(let player, let victim):
            "\(session.name(of: player)) sent \(session.name(of: victim)) home"
        case .passed: "No move, next player"
        case .home: "Token reached home"
        case .moved, nil: nil
        }
    }

    private var tokens: [Token] {
        state.tokens.indices.flatMap { player in
            let seat = Seat(player)
            let corner = state.corners[player]
            return state.tokens[player].indices.compactMap { index -> Token? in
                let position = state.tokens[player][index]
                let count = position >= 0 && position < 57 ? state.tokens[player].count { $0 == position } : 1
                if count > 1 && state.tokens[player].firstIndex(of: position) != index { return nil }
                let cell: Cell
                if let square = Ludo.trackSquare(position: position, corner: corner) {
                    cell = Self.track[square]
                } else if position == -1 {
                    cell = Self.rotate(Cell(x: 2 + index % 2 * 2, y: 2 + index / 2 * 2), corner)
                } else if position == 57 {
                    cell = Self.rotate(Cell(x: 6, y: 7), corner)
                } else {
                    cell = Self.rotate(Cell(x: position - 50, y: 7), corner)
                }
                let homeCount = position == 57 ? state.tokens[player].count { $0 == 57 } : count
                if position == 57 && state.tokens[player].firstIndex(of: 57) != index { return nil }
                return Token(seat: seat, index: index, position: position, cell: cell, count: homeCount)
            }
        }
    }

    private func tokenView(_ token: Token, size: CGFloat) -> some View {
        let active = token.seat == session.actingSeat && movable.contains(token.index)
        return Button {
            session.send(.move(token: token.index))
        } label: {
            TimelineView(.animation(paused: reduceMotion || !active)) { timeline in
                let pulse = active && !reduceMotion ? 1 + 0.09 * sin(timeline.date.timeIntervalSinceReferenceDate * 5) : 1
                Circle()
                    .fill(PlayTheme.color(token.seat))
                    .overlay { Circle().strokeBorder(.white, lineWidth: active && reduceMotion ? 3.5 : 2) }
                    .overlay {
                        if token.count > 1 {
                            Text("\(token.count)").font(.caption2.bold()).foregroundStyle(.white)
                                .minimumScaleFactor(0.5)
                        }
                    }
                    .frame(width: size, height: size)
                    .scaleEffect(pulse)
            }
            .contentShape(Rectangle().inset(by: -4))
        }
        .buttonStyle(.plain)
        .disabled(!active)
        .accessibilityLabel("\(session.name(of: token.seat)), \(token.count == 1 ? "token \(token.index + 1)" : "\(token.count) tokens")")
        .accessibilityValue(token.position == -1 ? "Yard" : token.position == 57 ? "Home" :
            "Row \(token.cell.y + 1), column \(token.cell.x + 1)")
    }

    private func drawBoard(_ context: GraphicsContext, unit: CGFloat) {
        for (index, cell) in Self.track.enumerated() {
            let rect = cellRect(cell, unit: unit)
            let path = Path(roundedRect: rect.insetBy(dx: 0.75, dy: 0.75), cornerRadius: 3)
            context.fill(path, with: .color(Color(.systemBackground)))
            context.stroke(path, with: .color(PlayTheme.line), lineWidth: 0.5)
            if Ludo.safeSquares.contains(index) {
                let star = Text(Image(systemName: "star"))
                    .font(.system(size: unit * 0.48))
                    .foregroundStyle(.secondary)
                context.draw(star, at: CGPoint(x: rect.midX, y: rect.midY))
            }
        }
        for corner in 0..<4 {
            let color = state.corners.firstIndex(of: corner).map { PlayTheme.color(Seat($0)) } ?? .secondary
            let yard = Self.rotate(Cell(x: 0, y: 0), corner)
            let rect = CGRect(x: yard.x == 0 ? 0 : 9 * unit, y: yard.y == 0 ? 0 : 9 * unit,
                              width: 6 * unit, height: 6 * unit)
            context.fill(Path(roundedRect: rect.insetBy(dx: 1, dy: 1), cornerRadius: Theme.radius),
                         with: .color(color.opacity(0.18)))
            for x in 1...5 {
                let cell = Self.rotate(Cell(x: x, y: 7), corner)
                context.fill(Path(roundedRect: cellRect(cell, unit: unit).insetBy(dx: 0.75, dy: 0.75), cornerRadius: 3),
                             with: .color(color.opacity(0.35)))
            }
            let first = Self.rotate(Cell(x: 6, y: 6), corner)
            let second = Self.rotate(Cell(x: 6, y: 8), corner)
            let center = CGPoint(x: 7.5 * unit, y: 7.5 * unit)
            func boundary(_ cell: Cell) -> CGPoint {
                CGPoint(x: (cell.x == 6 ? 6 : 9) * unit, y: (cell.y == 6 ? 6 : 9) * unit)
            }
            var triangle = Path()
            triangle.move(to: center)
            triangle.addLine(to: boundary(first))
            triangle.addLine(to: boundary(second))
            triangle.closeSubpath()
            context.fill(triangle, with: .color(color.opacity(0.65)))
        }
    }

    private func cellRect(_ cell: Cell, unit: CGFloat) -> CGRect {
        CGRect(x: CGFloat(cell.x) * unit, y: CGFloat(cell.y) * unit, width: unit, height: unit)
    }

    private static func rotate(_ cell: Cell, _ corner: Int) -> Cell {
        switch corner {
        case 1: Cell(x: 14 - cell.y, y: cell.x)
        case 2: Cell(x: 14 - cell.x, y: 14 - cell.y)
        case 3: Cell(x: cell.y, y: 14 - cell.x)
        default: cell
        }
    }
}
