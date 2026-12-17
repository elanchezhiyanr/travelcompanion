import PlayCore
import SwiftUI

struct HexScreen: View {
    @State private var session: GameSession<Hex>

    init(launch: GameLaunch) {
        _session = State(initialValue: GameSession(launch: launch))
    }

    var body: some View {
        GameScaffold(session: session) {
            HexBoard(session: session)
        }
    }
}

private struct HexBoard: View {
    let session: GameSession<Hex>

    private var state: Hex.State { session.view }
    private var canMove: Bool { session.actingSeat != nil }

    var body: some View {
        VStack(spacing: PlayTheme.spacing) {
            let state = state
            let width = HexLayout.widthUnits(state.size) + 1
            let height = HexLayout.heightUnits(state.size) + 1
            GeometryReader { proxy in
                let layout = HexLayout(size: state.size, available: proxy.size)
                Canvas { context, _ in
                    draw(state, layout: layout, in: context)
                }
                .contentShape(Rectangle())
                .onTapGesture(coordinateSpace: .local) { location in
                    guard canMove, let cell = layout.cell(at: location), state.cells[cell] == nil else { return }
                    session.send(.place(cell: cell))
                }
                .accessibilityLabel("Hex board")
                .accessibilityChildren {
                    ForEach(state.cells.indices, id: \.self) { cell in
                        Button {
                            session.send(.place(cell: cell))
                        } label: {
                            Text(cellLabel(cell, in: state))
                        }
                        .disabled(!canMove || state.cells[cell] != nil)
                    }
                }
            }
            .aspectRatio(width / height, contentMode: .fit)

            if state.canSwap, let seat = session.actingSeat {
                Button("Swap colours") { session.send(.swap) }
                    .buttonStyle(.bordered)
                    .rotationEffect(.degrees(session.mode == .table && seat == 1 ? 180 : 0))
            }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: session.revision)
    }

    private func cellLabel(_ cell: Int, in state: Hex.State) -> String {
        let position = "Row \(cell / state.size + 1), column \(cell % state.size + 1)"
        guard let owner = state.cells[cell] else { return "\(position), empty" }
        let player = session.displayName(of: Seat(owner))
        return state.winningPath.contains(cell) ? "\(position), \(player), winning chain" : "\(position), \(player)"
    }

    private func draw(_ state: Hex.State, layout: HexLayout, in context: GraphicsContext) {
        for seat in 0..<2 {
            for farEdge in [false, true] {
                context.stroke(
                    layout.band(for: seat, farEdge: farEdge),
                    with: .color(PlayTheme.color(Seat(seat))),
                    style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                )
            }
        }

        let winning = Set(state.winningPath)
        for cell in state.cells.indices {
            let shape = layout.hexagon(at: cell)
            let faded = !winning.isEmpty && !winning.contains(cell)
            let fill = state.cells[cell].map { PlayTheme.color(Seat($0)) } ?? PlayTheme.surface
            context.fill(shape, with: .color(fill.opacity(faded ? 0.4 : 1)))
            context.stroke(shape, with: .color(PlayTheme.line.opacity(faded ? 0.4 : 1)), lineWidth: 0.75)

            if cell == state.lastCell {
                let centre = layout.centre(of: cell)
                let dot = layout.radius * 0.2
                let rect = CGRect(x: centre.x - dot, y: centre.y - dot, width: dot * 2, height: dot * 2)
                context.fill(Path(ellipseIn: rect), with: .color(.white.opacity(faded ? 0.4 : 1)))
            }
        }
    }
}

private struct HexLayout {
    private static let rootThree = CGFloat(3).squareRoot()

    let size: Int
    let radius: CGFloat
    private let origin: CGPoint

    static func widthUnits(_ size: Int) -> CGFloat { rootThree * (1.5 * CGFloat(size - 1) + 1) }
    static func heightUnits(_ size: Int) -> CGFloat { 1.5 * CGFloat(size - 1) + 2 }

    init(size: Int, available: CGSize) {
        self.size = size
        let width = Self.widthUnits(size)
        let height = Self.heightUnits(size)
        radius = max(0, min((available.width - 14) / width, (available.height - 14) / height))
        origin = CGPoint(
            x: (available.width - radius * width) / 2 + Self.rootThree * radius / 2,
            y: (available.height - radius * height) / 2 + radius
        )
    }

    func centre(of cell: Int) -> CGPoint {
        let row = CGFloat(cell / size)
        let column = CGFloat(cell % size)
        return CGPoint(
            x: origin.x + Self.rootThree * radius * (column + row / 2),
            y: origin.y + 1.5 * radius * row
        )
    }

    func hexagon(at cell: Int) -> Path {
        let centre = centre(of: cell)
        let halfWidth = Self.rootThree * radius / 2
        return Path { path in
            path.move(to: CGPoint(x: centre.x, y: centre.y - radius))
            path.addLine(to: CGPoint(x: centre.x + halfWidth, y: centre.y - radius / 2))
            path.addLine(to: CGPoint(x: centre.x + halfWidth, y: centre.y + radius / 2))
            path.addLine(to: CGPoint(x: centre.x, y: centre.y + radius))
            path.addLine(to: CGPoint(x: centre.x - halfWidth, y: centre.y + radius / 2))
            path.addLine(to: CGPoint(x: centre.x - halfWidth, y: centre.y - radius / 2))
            path.closeSubpath()
        }
    }

    func band(for seat: Int, farEdge: Bool) -> Path {
        let halfWidth = Self.rootThree * radius / 2
        let edge = farEdge ? size - 1 : 0
        let sign: CGFloat = farEdge ? 1 : -1
        return Path { path in
            for index in 0..<size {
                let cell = seat == 0 ? edge * size + index : index * size + edge
                let centre = centre(of: cell)
                let points: [CGPoint]
                if seat == 0 {
                    points = [
                        CGPoint(x: centre.x - halfWidth, y: centre.y + sign * (radius / 2 + 4)),
                        CGPoint(x: centre.x, y: centre.y + sign * (radius + 4)),
                        CGPoint(x: centre.x + halfWidth, y: centre.y + sign * (radius / 2 + 4))
                    ]
                } else {
                    let x = centre.x + sign * (halfWidth + 4)
                    points = [CGPoint(x: x, y: centre.y - radius / 2), CGPoint(x: x, y: centre.y + radius / 2)]
                }
                if index == 0 { path.move(to: points[0]) }
                for point in points { path.addLine(to: point) }
            }
        }
    }

    func cell(at point: CGPoint) -> Int? {
        let nearest = (0..<(size * size)).min { distance(to: $0, from: point) < distance(to: $1, from: point) }
        guard let nearest, hexagon(at: nearest).contains(point) else { return nil }
        return nearest
    }

    private func distance(to cell: Int, from point: CGPoint) -> CGFloat {
        let centre = centre(of: cell)
        let dx = centre.x - point.x
        let dy = centre.y - point.y
        return dx * dx + dy * dy
    }
}
