import PlayCore
import SwiftUI

struct GridOfGridsScreen: View {
    @State private var session: GameSession<GridOfGrids>

    init(launch: GameLaunch) {
        _session = State(initialValue: GameSession(launch: launch))
    }

    var body: some View {
        GameScaffold(session: session) {
            GridOfGridsBoard(session: session)
        }
    }
}

private struct GridOfGridsBoard: View {
    let session: GameSession<GridOfGrids>

    private var state: GridOfGrids.State { session.view }

    var body: some View {
        VStack(spacing: 8) {
            ForEach(0..<3) { row in
                HStack(spacing: 8) {
                    ForEach(0..<3) { column in
                        smallBoard(row * 3 + column)
                    }
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .frame(maxWidth: 520)
        .sensoryFeedback(.impact(weight: .medium), trigger: session.revision)
    }

    private func smallBoard(_ board: Int) -> some View {
        let owner = state.boardWinner[board]
        let playable = state.isPlayable(board)
        let winning = state.winningBoards.contains(board)
        let shape = RoundedRectangle(cornerRadius: Theme.radius)
        return VStack(spacing: 0) {
            ForEach(0..<3) { row in
                HStack(spacing: 0) {
                    ForEach(0..<3) { column in
                        square(row * 3 + column, in: board)
                    }
                }
            }
        }
        .opacity(owner == 0 || owner == 1 ? 0.25 : 1)
        .background(PlayTheme.surface)
        .overlay {
            GridLines()
                .stroke(PlayTheme.line, lineWidth: 1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .overlay {
            if let owner, owner < 2 {
                mark(owner, scale: 0.58)
                    .opacity(0.85)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .clipShape(shape)
        .overlay {
            if playable || winning {
                shape.strokeBorder(Color.accentColor, lineWidth: 2)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .opacity(owner == 2 || (owner == nil && state.forcedBoard != nil && !playable) ? 0.5 : 1)
    }

    private func square(_ cell: Int, in board: Int) -> some View {
        let index = board * 9 + cell
        let owner = state.cells[index]
        let description = switch owner {
        case 0?: "cross"
        case 1?: "ring"
        default: "empty"
        }
        return Button {
            session.send(.mark(board: board, cell: cell))
        } label: {
            Color.clear
                .overlay {
                    if let owner {
                        mark(owner, scale: 0.56)
                    }
                }
                .background {
                    if let owner, state.lastMove == index {
                        PlayTheme.color(Seat(owner)).opacity(0.15)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(session.actingSeat == nil || !state.isPlayable(board) || owner != nil)
        .accessibilityLabel("Board \(board + 1), square \(cell + 1), \(description)")
    }

    private func mark(_ owner: Int, scale: CGFloat) -> some View {
        GeometryReader { proxy in
            let size = min(proxy.size.width, proxy.size.height) * scale
            let color = PlayTheme.color(Seat(owner))
            let stroke = max(2, size * 0.13)
            Group {
                if owner == 0 {
                    CrossMark().stroke(color, style: StrokeStyle(lineWidth: stroke, lineCap: .round))
                } else {
                    Circle().strokeBorder(color, lineWidth: stroke)
                }
            }
            .frame(width: size, height: size)
            .position(x: proxy.size.width / 2, y: proxy.size.height / 2)
        }
    }
}

private struct CrossMark: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        }
    }
}

private struct GridLines: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            for divider in 1...2 {
                let x = rect.minX + rect.width * CGFloat(divider) / 3
                let y = rect.minY + rect.height * CGFloat(divider) / 3
                path.move(to: CGPoint(x: x, y: rect.minY))
                path.addLine(to: CGPoint(x: x, y: rect.maxY))
                path.move(to: CGPoint(x: rect.minX, y: y))
                path.addLine(to: CGPoint(x: rect.maxX, y: y))
            }
        }
    }
}
