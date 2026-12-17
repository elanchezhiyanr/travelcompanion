import PlayCore
import SwiftUI

struct SeaHuntScreen: View {
    @State private var session: GameSession<SeaHunt>

    init(launch: GameLaunch) {
        _session = State(initialValue: GameSession(launch: launch))
    }

    var body: some View {
        GameScaffold(session: session) {
            SeaHuntBoard(session: session)
                .id(session.setup.round)
        }
    }
}

private struct SeaHuntBoard: View {
    let session: GameSession<SeaHunt>
    @State private var draft: [SeaHunt.Ship] = []
    @State private var selected: [Int] = []
    @State private var armed = false
    @State private var rejectedShip: Int?
    @State private var rejection = 0
    @State private var dragIndex: Int?
    @State private var translation = CGSize.zero

    private var state: SeaHunt.State { session.view }

    var body: some View {
        ScrollView {
            VStack(spacing: PlayTheme.spacing) {
                if let viewer = session.viewer {
                    if state.placing {
                        placement(for: viewer)
                    } else {
                        battle(for: viewer)
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onChange(of: session.viewer, initial: true) {
            selected.removeAll()
            armed = false
            if state.placing { shuffle() }
        }
        .onChange(of: session.status) {
            if session.actingSeat == nil || !state.placing { selected.removeAll(); armed = false }
        }
        .task(id: rejection) {
            guard rejectedShip != nil else { return }
            try? await Task.sleep(for: .milliseconds(350))
            if !Task.isCancelled { rejectedShip = nil }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: session.revision)
        .sensoryFeedback(.error, trigger: rejection)
    }

    @ViewBuilder
    private func placement(for seat: Seat) -> some View {
        let canPlace = session.actingSeat == seat
        let ships = state.placed[seat.index] ? state.fleets[seat.index] : draft
        Text("Your fleet").font(.headline)
        GeometryReader { geometry in
            let step = geometry.size.width / CGFloat(state.size)
            grid(step: step)
                .overlay(alignment: .topLeading) {
                    ForEach(ships.indices, id: \.self) { index in
                        let ship = ships[index]
                        Button {
                            var rotated = ship
                            rotated.horizontal.toggle()
                            update(index, to: rotated)
                        } label: {
                            Capsule().fill(rejectedShip == index ? Color.red : Color.secondary)
                                .padding(3)
                                .frame(width: step * CGFloat(ship.horizontal ? ship.length : 1),
                                       height: step * CGFloat(ship.horizontal ? 1 : ship.length))
                                .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .disabled(!canPlace)
                        .accessibilityLabel("\(ship.length)-cell ship at \(coordinate(ship.origin)), \(ship.horizontal ? "horizontal" : "vertical")")
                        .accessibilityHint("Rotates this ship")
                        .accessibilityAction(named: "Move up") { move(index, ship: ship, rows: -1, columns: 0) }
                        .accessibilityAction(named: "Move down") { move(index, ship: ship, rows: 1, columns: 0) }
                        .accessibilityAction(named: "Move left") { move(index, ship: ship, rows: 0, columns: -1) }
                        .accessibilityAction(named: "Move right") { move(index, ship: ship, rows: 0, columns: 1) }
                        .offset(x: CGFloat(ship.origin % state.size) * step,
                                y: CGFloat(ship.origin / state.size) * step)
                        .offset(dragIndex == index ? translation : .zero)
                        .zIndex(dragIndex == index ? 1 : 0)
                        .gesture(DragGesture(coordinateSpace: .named("fleet")).onChanged { value in
                            guard canPlace else { return }
                            dragIndex = index
                            translation = value.translation
                        }.onEnded { value in
                            guard canPlace else { return }
                            dragIndex = nil
                            translation = .zero
                            move(index, ship: ship, rows: Int((value.translation.height / step).rounded()),
                                 columns: Int((value.translation.width / step).rounded()))
                        })
                    }
                }
        }
        .coordinateSpace(name: "fleet")
        .aspectRatio(1, contentMode: .fit)
        HStack {
            Button("Shuffle", systemImage: "shuffle", action: shuffle).buttonStyle(.bordered)
            Button("Ready") { session.send(.placeFleet(draft)) }.buttonStyle(.borderedProminent)
        }
        .disabled(!canPlace || draft.isEmpty)
    }

    private func battle(for seat: Seat) -> some View {
        let target = seat.next(of: 2)
        let canFire = session.actingSeat == seat
        let count = state.shotCount(for: seat)
        return VStack(spacing: PlayTheme.spacing) {
            Text("Their sea").font(.headline)
            sea(for: target, attacker: seat, interactive: canFire)
            if state.variant == "salvo" {
                Button("Fire \(count)") {
                    session.send(.salvo(selected))
                }
                .buttonStyle(.borderedProminent)
                .disabled(!canFire || selected.count != count)
            } else if state.variant == "sonar" {
                Toggle(isOn: $armed) {
                    Label("Sonar", systemImage: "dot.radiowaves.left.and.right")
                }
                .toggleStyle(.button)
                .disabled(!canFire || state.pings[seat.index] != nil)
            }
            Text("Your fleet").font(.headline)
            sea(for: seat, attacker: target, interactive: false)
                .frame(maxWidth: 200)
            if let shot = state.lastShot {
                Text(result(shot))
                    .font(.subheadline)
                    .accessibilityAddTraits(.updatesFrequently)
            }
        }
    }

    private func sea(for owner: Seat, attacker: Seat, interactive: Bool) -> some View {
        GeometryReader { geometry in
            let step = geometry.size.width / CGFloat(state.size)
            let board = state.shots[owner.index]
            let ping = owner != session.viewer ? state.pings[attacker.index] : nil
            let area = ping.map { Set(state.area(around: $0.center)) } ?? []
            ZStack(alignment: .topLeading) {
                grid(step: step)
                ForEach(state.fleets[owner.index], id: \.self) { ship in
                    let sunk = state.sunk[owner.index].contains(ship)
                    Capsule()
                        .fill(sunk ? .clear : Color.secondary.opacity(0.42))
                        .overlay { if sunk { Capsule().strokeBorder(.secondary, lineWidth: 2) } }
                        .padding(3)
                        .frame(width: step * CGFloat(ship.horizontal ? ship.length : 1),
                               height: step * CGFloat(ship.horizontal ? 1 : ship.length))
                        .offset(x: CGFloat(ship.origin % state.size) * step, y: CGFloat(ship.origin / state.size) * step)
                        .allowsHitTesting(false)
                        .accessibilityHidden(true)
                }
                ForEach(board.indices, id: \.self) { cell in
                    let shot = board[cell]
                    let isSelected = owner != session.viewer && selected.contains(cell)
                    let label = cellLabel(cell, owner: owner, shot: shot, selected: isSelected)
                    Group {
                        if owner != session.viewer {
                            Button { tap(cell, as: attacker) } label: {
                                marker(shot, attacker: attacker, selected: isSelected, pinged: area.contains(cell), step: step)
                            }
                            .buttonStyle(.plain)
                            .disabled(!interactive || (!armed && shot != nil))
                            .accessibilityLabel(label)
                        } else {
                            marker(shot, attacker: attacker, selected: false, pinged: false, step: step)
                                .accessibilityLabel(label)
                        }
                    }
                    .position(x: (CGFloat(cell % state.size) + 0.5) * step, y: (CGFloat(cell / state.size) + 0.5) * step)
                }
                if let ping {
                    Text(ping.count, format: .number).font(.caption.bold())
                        .padding(3).background(.regularMaterial, in: Circle())
                        .position(x: (CGFloat(ping.center % state.size) + 0.5) * step,
                                  y: (CGFloat(ping.center / state.size) + 0.5) * step)
                        .allowsHitTesting(false)
                        .accessibilityLabel("Sonar at \(coordinate(ping.center)), \(ping.count) ship cells")
                }
            }
        }
        .aspectRatio(1, contentMode: .fit)
    }

    private func grid(step: CGFloat) -> some View {
        Canvas { context, size in
            var path = Path()
            for line in 1..<state.size {
                let offset = CGFloat(line) * step
                path.move(to: CGPoint(x: offset, y: 0))
                path.addLine(to: CGPoint(x: offset, y: size.height))
                path.move(to: CGPoint(x: 0, y: offset))
                path.addLine(to: CGPoint(x: size.width, y: offset))
            }
            context.stroke(path, with: .color(PlayTheme.line), lineWidth: 0.5)
        }
        .background(PlayTheme.surface, in: RoundedRectangle(cornerRadius: Theme.radius))
        .accessibilityHidden(true)
    }

    private func marker(_ shot: SeaHunt.Shot?, attacker: Seat, selected: Bool, pinged: Bool, step: CGFloat) -> some View {
        ZStack {
            if pinged { Rectangle().fill(PlayTheme.color(attacker).opacity(0.16)) }
            switch shot {
            case .miss:
                Circle().fill(PlayTheme.line).frame(width: 6, height: 6)
            case .hit, .sunk:
                Circle().fill(PlayTheme.color(attacker))
                    .frame(width: step * 0.66, height: step * 0.66)
                    .overlay {
                        Image(systemName: "xmark").font(.system(size: step * 0.29, weight: .bold))
                            .foregroundStyle(.white)
                    }
            case nil:
                if selected {
                    Circle().strokeBorder(PlayTheme.color(attacker), lineWidth: 2).padding(step * 0.18)
                }
            }
        }
        .frame(width: step, height: step)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
    }

    private func coordinate(_ cell: Int) -> String {
        let letters = Array("ABCDEFGHIJ")
        return "\(letters[cell % state.size])\(cell / state.size + 1)"
    }

    private func cellLabel(_ cell: Int, owner: Seat, shot: SeaHunt.Shot?, selected: Bool) -> String {
        let sunk = state.sunk[owner.index].contains { $0.cells(size: state.size).contains(cell) }
        let ship = state.fleets[owner.index].contains { $0.cells(size: state.size).contains(cell) }
        let description = sunk ? "sunk" : shot.map { result($0).lowercased() } ?? (selected ? "selected" : ship ? "ship" : "unfired")
        return "\(coordinate(cell)), \(description)"
    }

    private func result(_ shot: SeaHunt.Shot) -> String {
        switch shot {
        case .miss: "Miss"
        case .hit: "Hit"
        case .sunk(let length): "Sunk a \(length)-ship"
        }
    }

    private func shuffle() {
        var random = SeededRandom(seed: UInt64.random(in: .min ... .max))
        draft = SeaHunt.randomFleet(size: state.size, lengths: state.lengths, random: &random)
    }

    private func move(_ index: Int, ship: SeaHunt.Ship, rows: Int, columns: Int) {
        let row = ship.origin / state.size + rows
        let col = ship.origin % state.size + columns
        guard (0..<state.size).contains(row), (0..<state.size).contains(col) else { reject(index); return }
        var moved = ship
        moved.origin = row * state.size + col
        update(index, to: moved)
    }

    private func update(_ index: Int, to ship: SeaHunt.Ship) {
        guard session.actingSeat == session.viewer, draft.indices.contains(index) else { return }
        var changed = draft
        changed[index] = ship
        guard SeaHunt.validFleet(changed, size: state.size, lengths: state.lengths) else { reject(index); return }
        draft = changed
    }

    private func reject(_ index: Int) {
        rejectedShip = index
        rejection += 1
    }

    private func tap(_ cell: Int, as seat: Seat) {
        if armed {
            session.send(.sonar(cell))
        } else if state.variant == "salvo" {
            if let index = selected.firstIndex(of: cell) {
                selected.remove(at: index)
            } else if selected.count < state.shotCount(for: seat) {
                selected.append(cell)
            }
        } else {
            session.send(.fire(cell))
        }
    }
}
