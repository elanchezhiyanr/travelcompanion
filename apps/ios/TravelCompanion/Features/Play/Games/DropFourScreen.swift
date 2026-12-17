import PlayCore
import SwiftUI

/// Reference game screen: owns a `GameSession`, wraps the board in `GameScaffold`.
struct DropFourScreen: View {
    @State private var session: GameSession<DropFour>

    init(launch: GameLaunch) {
        _session = State(initialValue: GameSession(launch: launch))
    }

    var body: some View {
        GameScaffold(session: session) {
            DropFourBoard(session: session)
        }
    }
}

private struct DropFourBoard: View {
    let session: GameSession<DropFour>

    private var state: DropFour.State { session.view }
    private var canMove: Bool { session.actingSeat != nil }

    var body: some View {
        VStack(spacing: PlayTheme.spacing) {
            Spacer(minLength: 0)
            HStack(spacing: 6) {
                ForEach(0..<state.columns, id: \.self) { column in
                    columnView(column)
                }
            }
            .padding(8)
            .background(PlayTheme.surface, in: RoundedRectangle(cornerRadius: Theme.radius))
            .aspectRatio(CGFloat(state.columns) / CGFloat(state.rows), contentMode: .fit)
            if state.popOut {
                HStack(spacing: 6) {
                    ForEach(0..<state.columns, id: \.self) { column in
                        popButton(column)
                    }
                }
                .padding(.horizontal, 8)
            }
            Spacer(minLength: 0)
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: session.revision)
    }

    private func columnView(_ column: Int) -> some View {
        Button {
            session.send(.drop(column: column))
        } label: {
            VStack(spacing: 6) {
                ForEach((0..<state.rows).reversed(), id: \.self) { row in
                    cell(column, row)
                }
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .disabled(!canMove || state.height(of: column) >= state.rows)
        .accessibilityLabel("Column \(column + 1)")
        .accessibilityValue("\(state.rows - state.height(of: column)) free")
    }

    private func cell(_ column: Int, _ row: Int) -> some View {
        let owner = state.disc(column, row)
        let winning = state.winningCells.contains(column * state.rows + row)
        return Circle()
            .fill(owner.map { PlayTheme.color(Seat($0)) } ?? Color(.systemBackground))
            .overlay {
                if winning {
                    Circle().strokeBorder(Color(.systemBackground), lineWidth: 3).padding(3)
                }
            }
            .animation(.spring(duration: 0.35, bounce: 0.3), value: owner)
    }

    private func popButton(_ column: Int) -> some View {
        let mine = state.disc(column, 0) == session.actingSeat?.index && canMove
        return Button {
            session.send(.pop(column: column))
        } label: {
            Image(systemName: "arrow.down.circle")
                .frame(maxWidth: .infinity, minHeight: 32)
        }
        .disabled(!mine)
        .accessibilityLabel("Pop your disc from column \(column + 1)")
    }
}
