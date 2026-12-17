import PlayCore
import SwiftUI

struct TwoHalvesScreen: View {
    @State private var session: GameSession<TwoHalves>

    init(launch: GameLaunch) {
        _session = State(initialValue: GameSession(launch: launch))
    }

    var body: some View {
        GameScaffold(session: session) {
            TwoHalvesBoard(session: session)
        }
    }
}

private struct TwoHalvesBoard: View {
    let session: GameSession<TwoHalves>
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var showingCleared = false

    private var state: TwoHalves.State { session.view }

    var body: some View {
        Group {
            if session.mode == .table {
                VStack(spacing: 4) {
                    side(1).rotationEffect(.degrees(180))
                    Divider()
                    side(0)
                }
            } else if let seat = session.viewer {
                side(seat)
            }
        }
        .animation(reduceMotion ? nil : .easeInOut(duration: 0.25), value: state.cleared)
        .sensoryFeedback(.success, trigger: state.cleared) { old, new in new > old }
        .sensoryFeedback(.error, trigger: state.mistakes) { old, new in new > old }
        .sensoryFeedback(.impact(weight: .light), trigger: session.revision) { _, _ in
            state.variant == .maze && state.outcome == nil
        }
        .task(id: state.cleared) {
            showingCleared = state.cleared > 0
            if showingCleared {
                try? await Task.sleep(for: .milliseconds(550))
                if !Task.isCancelled { showingCleared = false }
            }
        }
    }

    private func side(_ seat: Seat) -> some View {
        GeometryReader { geometry in
            let compact = session.mode == .table
            let view = TwoHalves.redacted(state, for: seat)
            VStack(spacing: 6) {
                progress
                ViewThatFits(in: .vertical) {
                    role(view, seat: seat, boardSize: min(geometry.size.width, geometry.size.height * (compact ? 0.57 : 0.69)))
                    ScrollView {
                        role(view, seat: seat, boardSize: min(geometry.size.width, compact ? 170 : 360))
                    }
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .overlay(alignment: .center) {
                if showingCleared {
                    Text("Cleared")
                        .font(.headline)
                        .padding(10)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: Theme.radius))
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
            }
        }
    }

    private var progress: some View {
        HStack {
            HStack(spacing: 5) {
                ForEach(0..<3) { index in
                    Circle()
                        .fill(index < state.mistakes ? Color.red : PlayTheme.line)
                        .frame(width: 8, height: 8)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(state.mistakes) of 3 mistakes")
            Spacer()
            Text("Cleared \(state.cleared)")
                .monospacedDigit()
        }
        .font(.caption.weight(.semibold))
        .foregroundStyle(.secondary)
    }

    private func role(_ view: TwoHalves.State, seat: Seat, boardSize: CGFloat) -> some View {
        let guiding = seat == view.guide
        let other = session.name(of: seat.next(of: 2))
        let enabled = session.actingSeat != nil && session.localSeats.contains(seat)
            && TwoHalves.canAct(seat, in: view)
        return VStack(spacing: 6) {
            switch view.variant {
            case .maze:
                header(guiding ? "You're guiding" : "You're walking",
                       hint: guiding ? "Tell \(other) which way to go." : "Follow \(other)'s directions.")
                maze(view, enabled: enabled, seat: seat)
                    .frame(width: boardSize, height: boardSize)
                if !guiding {
                    HStack(spacing: 4) {
                        ForEach(TwoHalves.Direction.allCases, id: \.self) { direction in
                            Button {
                                session.send(.step(direction), as: seat)
                            } label: {
                                Image(systemName: "arrow.\(direction.label.lowercased())")
                                    .frame(width: 56, height: 56)
                                    .background(PlayTheme.surface, in: RoundedRectangle(cornerRadius: Theme.radius))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel(direction.label)
                            .disabled(!enabled)
                        }
                    }
                }
            case .panel:
                header(guiding ? "You're reading the manual" : "You're at the panel",
                       hint: guiding ? "Tell \(other) which wire to cut." : "Read the serial and wires to \(other).")
                if guiding {
                    VStack(alignment: .leading, spacing: 6) {
                        ForEach(Array(view.manual.enumerated()), id: \.offset) { index, rule in
                            Text("\(index + 1). \(rule.text)")
                        }
                    }
                    .font(.subheadline)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
                    .background(PlayTheme.surface, in: RoundedRectangle(cornerRadius: Theme.radius))
                } else {
                    panel(view, seat: seat, enabled: enabled)
                }
            case .spot:
                header("Spot it", hint: "Find the tile that's different on \(other)'s board.")
                tiles(view, seat: seat, enabled: enabled)
                    .frame(width: boardSize, height: boardSize)
            }
        }
        .frame(maxWidth: .infinity)
        .id(view.cleared)
        .transition(.opacity)
    }

    private func header(_ title: String, hint: String) -> some View {
        VStack(spacing: 2) {
            Text(title).font(.headline).accessibilityAddTraits(.isHeader)
            Text(hint).font(.caption).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
    }

    private func maze(_ view: TwoHalves.State, enabled: Bool, seat: Seat) -> some View {
        let walls = view.walls.isEmpty ? view.bumped : view.walls
        return GeometryReader { geometry in
            let cell = geometry.size.width / CGFloat(view.size)
            ZStack(alignment: .topLeading) {
                Path { path in
                    for index in walls.indices {
                        let x = CGFloat(index % view.size) * cell
                        let y = CGFloat(index / view.size) * cell
                        for direction in TwoHalves.Direction.allCases where walls[index] & direction.wall != 0 {
                            let start = CGPoint(x: x + (direction == .right ? cell : 0),
                                                y: y + (direction == .down ? cell : 0))
                            let horizontal = direction == .up || direction == .down
                            path.move(to: start)
                            path.addLine(to: CGPoint(x: start.x + (horizontal ? cell : 0),
                                                     y: start.y + (horizontal ? 0 : cell)))
                        }
                    }
                }
                .stroke(.primary, lineWidth: 3)
                .allowsHitTesting(false)
                VStack(spacing: 0) {
                    ForEach(0..<view.size, id: \.self) { row in
                        HStack(spacing: 0) {
                            ForEach(0..<view.size, id: \.self) { column in
                                let index = row * view.size + column
                                ZStack {
                                    Rectangle().strokeBorder(PlayTheme.line.opacity(0.5))
                                    if view.position == index {
                                        Circle().fill(PlayTheme.color(view.doer)).padding(cell * 0.25)
                                    } else if view.exit == index {
                                        Image(systemName: "flag.fill").font(.system(size: cell * 0.48))
                                    } else if view.visited.contains(index) {
                                        Circle().fill(PlayTheme.color(view.doer).opacity(0.32)).padding(cell * 0.4)
                                    }
                                }
                                .frame(width: cell, height: cell)
                                .accessibilityElement(children: .ignore)
                                .accessibilityLabel(cellLabel(view, index: index, walls: walls[index]))
                            }
                        }
                    }
                }
            }
        }
        .padding(2)
        .background(PlayTheme.surface, in: RoundedRectangle(cornerRadius: Theme.radius))
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 18).onEnded { value in
            guard enabled else { return }
            let x = value.translation.width
            let y = value.translation.height
            let direction: TwoHalves.Direction = abs(x) > abs(y) ? (x > 0 ? .right : .left) : (y > 0 ? .down : .up)
            session.send(.step(direction), as: seat)
        })
    }

    private func cellLabel(_ view: TwoHalves.State, index: Int, walls: UInt8) -> String {
        let location = "Row \(index / view.size + 1), column \(index % view.size + 1)"
        let contents = index == view.position ? "Player" : index == view.exit ? "Exit" : view.visited.contains(index) ? "Visited" : "Empty"
        let directions = TwoHalves.Direction.allCases.filter { walls & $0.wall != 0 }.map(\.label)
        return ([location, contents] + directions.map { "Wall \($0.lowercased())" }).joined(separator: ", ")
    }

    private func panel(_ view: TwoHalves.State, seat: Seat, enabled: Bool) -> some View {
        VStack(spacing: 0) {
            if let serial = view.serial {
                Text("Serial \(serial)").font(.subheadline.monospaced())
            }
            ForEach(view.wires.indices, id: \.self) { index in
                let wire = view.wires[index]
                let cut = view.cutWires.contains(index)
                HStack(spacing: 8) {
                    Image(systemName: wire.symbol.image)
                        .foregroundStyle(wire.color.tint)
                        .frame(width: 24, height: 24)
                        .background(wire.color.backdrop, in: RoundedRectangle(cornerRadius: Theme.radius))
                        .accessibilityHidden(true)
                    HStack(spacing: cut ? 14 : 0) {
                        ForEach(0..<2) { _ in
                            Capsule()
                                .fill(wire.color.tint)
                                .overlay { Capsule().strokeBorder(.gray.opacity(0.75), lineWidth: 1) }
                                .frame(height: 6)
                        }
                    }
                    .accessibilityHidden(true)
                    Button(cut ? "Cut wire" : "Cut") { session.send(.cut(index), as: seat) }
                        .frame(minHeight: 44)
                        .disabled(!enabled || cut)
                        .accessibilityLabel("\(cut ? "Cut" : "Cut wire") \(index + 1), \(wire.color.rawValue), \(wire.symbol.rawValue)")
                }
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .background(PlayTheme.surface, in: RoundedRectangle(cornerRadius: Theme.radius))
    }

    private func tiles(_ view: TwoHalves.State, seat: Seat, enabled: Bool) -> some View {
        GeometryReader { geometry in
            let size = (geometry.size.width - CGFloat(view.size - 1) * 4) / CGFloat(view.size)
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(size), spacing: 4), count: view.size), spacing: 4) {
                ForEach(view.grids[seat.index].indices, id: \.self) { index in
                    let tile = view.grids[seat.index][index]
                    Button {
                        session.send(.pick(index), as: seat)
                    } label: {
                        Image(systemName: tile.symbol.image)
                            .font(.system(size: size * 0.43, weight: .semibold))
                            .foregroundStyle(tile.color.tint)
                            .frame(width: size, height: size)
                            .background(tile.color.backdrop, in: RoundedRectangle(cornerRadius: Theme.radius))
                    }
                    .buttonStyle(.plain)
                    .disabled(!enabled)
                    .accessibilityLabel("Row \(index / view.size + 1), column \(index % view.size + 1), \(tile.color.rawValue) \(tile.symbol.rawValue)")
                }
            }
        }
        .modifier(TwoHalvesMistakeEffect(mistakes: view.mistakes, reduceMotion: reduceMotion))
    }
}

private struct TwoHalvesMistakeEffect: ViewModifier {
    let mistakes: Int
    let reduceMotion: Bool
    @State private var flashing = false

    func body(content: Content) -> some View {
        content
            .overlay {
                RoundedRectangle(cornerRadius: Theme.radius)
                    .strokeBorder(.red, lineWidth: 2)
                    .opacity(flashing ? 1 : 0)
                    .allowsHitTesting(false)
            }
            .keyframeAnimator(initialValue: CGFloat.zero, trigger: mistakes) { view, offset in
                view.offset(x: reduceMotion ? 0 : offset)
            } keyframes: { _ in
                LinearKeyframe(-5, duration: 0.05)
                LinearKeyframe(5, duration: 0.08)
                LinearKeyframe(0, duration: 0.07)
            }
            .task(id: mistakes) {
                flashing = mistakes > 0
                try? await Task.sleep(for: .milliseconds(250))
                if !Task.isCancelled { flashing = false }
            }
    }
}

private extension TwoHalves.Direction {
    var label: String {
        switch self {
        case .up: "Up"
        case .right: "Right"
        case .down: "Down"
        case .left: "Left"
        }
    }
}

private extension TwoHalves.TileColor {
    var backdrop: Color {
        switch self {
        case .white, .yellow: .gray.opacity(0.85)
        case .black: .gray.opacity(0.55)
        case .red, .blue: PlayTheme.surface
        }
    }

    var tint: Color {
        switch self {
        case .red: .red
        case .blue: .blue
        case .yellow: .yellow
        case .white: .white
        case .black: .black
        }
    }
}
