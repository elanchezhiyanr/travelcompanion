import Foundation

public enum Carrom: GameRules {
    public static let game: GameID = .carrom
    public static let coinRadius = 0.016
    public static let strikerRadius = 0.021

    public enum Kind: String, Codable, Sendable {
        case white, black, queen

        var points: Int {
            switch self {
            case .black: 5
            case .white: 10
            case .queen: 25
            }
        }
    }

    public struct Coin: Codable, Sendable, Equatable {
        public var kind: Kind
        public var x: Double
        public var y: Double
        public var pocketedBy: Int?

        var position: SIMD2<Double> { SIMD2(x, y) }
    }

    public struct Frame: Codable, Sendable, Equatable {
        public var positions: [SIMD2<Float>]
        public var pocketed: UInt32

        public func isPocketed(_ index: Int) -> Bool { pocketed & (1 << index) != 0 }
    }

    public struct State: Codable, Sendable, Equatable {
        public var coins: [Coin]
        public var toMove: Seat
        public var queenPendingCover: Int?
        public var scores: [Int]
        public var lastShot: [Frame] = []
        public var lastShooter: Seat?
        public var lastFoul: String?
        public var shots = 0
        public var outcome: GameOutcome?
        public var points: Bool

        public var doubles: Bool { !points && scores.count == 4 }
    }

    public enum Intent: Codable, Sendable, Equatable {
        case strike(position: Double, angle: Double, power: Double)
    }

    public static func start(_ setup: GameSetup) -> State {
        var coins = [Coin(kind: .queen, x: 0.5, y: 0.5)]
        for (count, radius) in [(6, 0.033), (12, 0.066)] {
            for index in 0..<count {
                let angle = Double(index) * 2 * .pi / Double(count)
                coins.append(Coin(kind: index.isMultiple(of: 2) ? .white : .black,
                                  x: 0.5 + radius * cos(angle), y: 0.5 + radius * sin(angle)))
            }
        }
        return State(coins: coins, toMove: setup.startingSeat, scores: Array(repeating: 0, count: setup.seatCount),
                     points: setup.variant == "points")
    }

    public static func status(of state: State) -> GameStatus {
        state.outcome.map(GameStatus.finished) ?? .turn(state.toMove)
    }

    /// Sides run counterclockwise from the bottom edge.
    public static func side(for seat: Seat, playerCount: Int) -> Int {
        playerCount == 2 ? 2 * seat.index : seat.index
    }

    public static func rotate(_ point: SIMD2<Double>, quarterTurns: Int) -> SIMD2<Double> {
        switch (quarterTurns % 4 + 4) % 4 {
        case 1: SIMD2(point.y, 1 - point.x)
        case 2: SIMD2(1 - point.x, 1 - point.y)
        case 3: SIMD2(1 - point.y, point.x)
        default: point
        }
    }

    public static func baseline(position: Double, side: Int) -> SIMD2<Double> {
        rotate(SIMD2(0.18 + 0.64 * position, 0.865), quarterTurns: side)
    }

    public static func canPlace(_ position: Double, for seat: Seat, in state: State) -> Bool {
        guard (0...1).contains(position) else { return false }
        let origin = baseline(position: position, side: side(for: seat, playerCount: state.scores.count))
        let spacing = coinRadius + strikerRadius
        return !state.coins.contains { coin in
            let offset = coin.position - origin
            return coin.pocketedBy == nil && dot(offset, offset) < spacing * spacing
        }
    }

    public static func apply(_ intent: Intent, by seat: Seat, to state: inout State) throws(RuleError) {
        let position: Double
        let angle: Double
        let power: Double
        switch intent {
        case .strike(let placement, let direction, let strength):
            (position, angle, power) = (placement, direction, strength)
        }
        guard (0...1).contains(position), angle.isFinite, (0...1).contains(power) else {
            throw .illegal("Invalid shot")
        }
        guard canPlace(position, for: seat, in: state) else { throw .illegal("Striker overlaps a coin") }

        let origin = baseline(position: position, side: side(for: seat, playerCount: state.scores.count))
        let result = simulate(coins: state.coins, origin: origin, velocity: velocity(angle, power), record: true)
        let newlyPocketed = state.coins.indices.filter { state.coins[$0].pocketedBy == nil && result.contains($0) }
        for index in state.coins.indices where state.coins[index].pocketedBy == nil {
            state.coins[index].x = result.positions[index].x
            state.coins[index].y = result.positions[index].y
        }
        state.lastShot = result.frames
        state.lastShooter = seat
        state.lastFoul = nil
        state.shots += 1
        let foul = result.contains(state.coins.count)
        if foul { state.lastFoul = "Striker pocketed" }

        let again: Bool
        if state.points {
            for index in newlyPocketed {
                state.coins[index].pocketedBy = seat.index
                state.scores[seat.index] += state.coins[index].kind.points
            }
            if foul { state.scores[seat.index] = max(0, state.scores[seat.index] - 10) }
            if state.coins.allSatisfy({ $0.pocketedBy != nil }) {
                state.outcome = .ranked(byScores: state.scores, detail: "Most points")
            }
            again = !foul && !newlyPocketed.isEmpty
        } else {
            again = settleClassic(newlyPocketed, by: seat, foul: foul, in: &state)
        }
        if state.shots >= 300 && state.outcome == nil {
            state.outcome = .ranked(byScores: state.scores, detail: "Long game")
        }
        if !again { state.toMove = seat.next(of: state.scores.count) }
        if state.outcome == nil {
            for _ in state.scores.indices {
                if !legalPlacements(for: state.toMove, in: state).isEmpty { return }
                if state.queenPendingCover == state.toMove.index {
                    state.queenPendingCover = nil
                    respot(0, in: &state)
                }
                state.toMove = state.toMove.next(of: state.scores.count)
            }
            state.outcome = .ranked(byScores: state.scores, detail: "Baselines blocked")
        }
    }

    private static func settleClassic(_ pocketed: [Int], by seat: Seat, foul: Bool, in state: inout State) -> Bool {
        let ownKind = kind(for: seat)
        let own = pocketed.filter { state.coins[$0].kind == ownKind }
        let opponents = pocketed.filter { state.coins[$0].kind != ownKind && state.coins[$0].kind != .queen }
        let queenNow = pocketed.contains(0)
        let pending = state.queenPendingCover != nil
        for index in own { state.coins[index].pocketedBy = seat.index }
        for index in opponents { state.coins[index].pocketedBy = ownKind == .white ? 1 : 0 }
        if queenNow { state.coins[0].pocketedBy = seat.index }

        if queenNow || pending {
            state.queenPendingCover = nil
            if foul || (own.isEmpty && (pending || !opponents.isEmpty)) {
                respot(0, in: &state)
            } else if own.isEmpty {
                state.queenPendingCover = seat.index
            }
        }

        if foul, let penalty = state.coins.indices.first(where: {
            state.coins[$0].kind == ownKind && (state.doubles
                ? state.coins[$0].pocketedBy != nil
                : state.coins[$0].pocketedBy == seat.index)
        }) {
            respot(penalty, in: &state)
        }

        let queenCovered = state.coins[0].pocketedBy != nil && state.queenPendingCover == nil
        if !queenCovered {
            for index in [own.last, opponents.last].compactMap({ $0 }) {
                let kind = state.coins[index].kind
                if !state.coins.contains(where: { $0.kind == kind && $0.pocketedBy == nil }) {
                    respot(index, in: &state)
                    if state.lastFoul == nil { state.lastFoul = "Cover the queen first" }
                }
            }
        }

        state.scores = state.scores.indices.map { player in
            state.coins.filter { coin in
                coin.kind != .queen && (state.doubles
                    ? coin.kind == kind(for: Seat(player)) && coin.pocketedBy != nil
                    : coin.pocketedBy == player)
            }.count
        }

        if queenCovered {
            let winningSeat = [seat, Seat(ownKind == .white ? 1 : 0)].first { player in
                !state.coins.contains { $0.kind == kind(for: player) && $0.pocketedBy == nil }
            }
            if let winner = winningSeat {
                if state.doubles {
                    let seats = state.scores.indices.map { Seat($0) }
                    let parity = winner.index % 2
                    state.outcome = GameOutcome(
                        ranking: [seats.filter { $0.index % 2 == parity }, seats.filter { $0.index % 2 != parity }],
                        scores: state.scores, detail: "Board cleared"
                    )
                } else {
                    state.outcome = .winner(winner, of: state.scores.count, scores: state.scores, detail: "Board cleared")
                }
            }
        }
        return state.lastFoul == nil && opponents.isEmpty && (!own.isEmpty || state.queenPendingCover != nil)
    }

    private static func respot(_ index: Int, in state: inout State) {
        let center = SIMD2(0.5, 0.5)
        let diameter = 2 * coinRadius
        let offsets = [center] + (1...4).flatMap { ring in
            (0..<ring * 8).map { step in
                let angle = 2 * Double.pi * Double(step) / Double(ring * 8)
                return center + SIMD2(cos(angle), sin(angle)) * (Double(ring) * 0.034)
            }
        }
        for point in offsets where !state.coins.contains(where: { coin in
            let offset = coin.position - point
            return coin.pocketedBy == nil && dot(offset, offset) < diameter * diameter
        }) {
            state.coins[index].x = point.x
            state.coins[index].y = point.y
            state.coins[index].pocketedBy = nil
            return
        }
    }

    static func kind(for seat: Seat) -> Kind { seat.index.isMultiple(of: 2) ? .white : .black }

    static func velocity(_ angle: Double, _ power: Double) -> SIMD2<Double> {
        SIMD2(cos(angle), sin(angle)) * (3 * power)
    }
}

extension Carrom {
    private static func legalPlacements(for seat: Seat, in state: State) -> [Double] {
        let samples = (0...10).map { Double($0) / 10 }.filter { canPlace($0, for: seat, in: state) }
        if !samples.isEmpty { return samples }

        // A narrow gap starts where an exclusion circle intersects the baseline.
        let side = side(for: seat, playerCount: state.scores.count)
        return state.coins.filter { $0.pocketedBy == nil }.flatMap { coin -> [Double] in
            let point = rotate(coin.position, quarterTurns: -side)
            let offset = point.y - 0.865
            let radius = coinRadius + strikerRadius
            guard abs(offset) < radius else { return [] }
            let halfWidth = sqrt(radius * radius - offset * offset) + 0.00000001
            return [(point.x - halfWidth - 0.18) / 0.64, (point.x + halfWidth - 0.18) / 0.64]
        }.filter { canPlace($0, for: seat, in: state) }
    }

    public static func aiIntent(for seat: Seat, in state: State, level: AILevel, random: inout SeededRandom) -> Intent? {
        guard canAct(seat, in: state) else { return nil }
        let side = side(for: seat, playerCount: state.scores.count)
        let placements = legalPlacements(for: seat, in: state)
        guard !placements.isEmpty else { return nil }
        let ownKind = kind(for: seat)
        let ownRemaining = state.coins.count { $0.pocketedBy == nil && $0.kind == ownKind }
        let targets = state.coins.filter { coin in
            coin.pocketedBy == nil && (state.points || coin.kind == ownKind || (coin.kind == .queen && ownRemaining <= 6))
        }
        let limit = level == .easy ? 6 : level == .medium ? 14 : 24
        var aimed: [(alignment: Double, position: Double, angle: Double)] = []
        for position in placements {
            let origin = baseline(position: position, side: side)
            for coin in targets {
                for pocket in pockets {
                    let line = pocket - coin.position
                    let lineLength = sqrt(dot(line, line))
                    guard lineLength > 0 else { continue }
                    let direction = line / lineLength
                    let ghost = coin.position - direction * (coinRadius + strikerRadius)
                    let aim = ghost - origin
                    let aimLength = sqrt(dot(aim, aim))
                    guard aimLength > 0 else { continue }
                    let alignment = dot(aim / aimLength, direction)
                    guard alignment > 0.15 else { continue }
                    aimed.append((alignment - aimLength * 0.2, position, atan2(aim.y, aim.x)))
                }
            }
        }
        aimed.sort { $0.alignment > $1.alignment }
        var best: (score: Double, intent: Intent)?
        for candidate in 0..<limit {
            let position: Double
            let angle: Double
            let power: Double
            if candidate < aimed.count, candidate < limit * 3 / 4 {
                let shot = aimed[candidate]
                position = shot.position
                angle = shot.angle
                power = Double.random(in: 0.67...1, using: &random)
            } else {
                let placement = placements[random.int(below: placements.count)]
                let origin = baseline(position: placement, side: side)
                let goal = random.pick(targets)?.position ?? SIMD2(0.5, 0.5)
                position = placement
                angle = atan2(goal.y - origin.y, goal.x - origin.x) + Double.random(in: -0.45...0.45, using: &random)
                power = Double.random(in: 0.48...1, using: &random)
            }
            let origin = baseline(position: position, side: side)
            let result = simulate(coins: state.coins, origin: origin, velocity: velocity(angle, power),
                                  record: false, stepLimit: 360)
            var score = result.contains(state.coins.count) ? -35.0 : 0.0
            for index in state.coins.indices where state.coins[index].pocketedBy == nil {
                let coin = state.coins[index]
                if result.contains(index) {
                    if state.points {
                        score += Double(coin.kind.points)
                    } else if coin.kind == ownKind {
                        score += ownRemaining == 1 && state.coins[0].pocketedBy == nil && !result.contains(0) ? -8 : 20
                    } else if coin.kind == .queen {
                        score += ownRemaining <= 3 ? 24 : 12
                    } else {
                        score -= 14
                    }
                } else if state.points || coin.kind == ownKind {
                    let nearest = pockets.map {
                        let delta = $0 - result.positions[index]
                        return dot(delta, delta)
                    }.min() ?? 1
                    score -= nearest
                }
            }
            if best == nil || score > (best?.score ?? 0) {
                best = (score, .strike(position: position, angle: angle, power: power))
            }
        }
        return best?.intent
    }
}
