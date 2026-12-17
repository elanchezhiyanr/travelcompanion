import Foundation

public enum TrayHockey: GameRules {
    public static let game = GameID.trayHockey
    public static let height = 1.6
    public static let puckRadius = 0.035
    public static let malletRadius = 0.06

    public struct Point: Codable, Sendable, Equatable {
        public var x: Double
        public var y: Double

        public init(x: Double, y: Double) {
            self.x = x
            self.y = y
        }

        fileprivate static let zero = Point(x: 0, y: 0)
        fileprivate var length: Double { hypot(x, y) }

        fileprivate static func + (a: Point, b: Point) -> Point { Point(x: a.x + b.x, y: a.y + b.y) }
        fileprivate static func - (a: Point, b: Point) -> Point { Point(x: a.x - b.x, y: a.y - b.y) }
        fileprivate static func * (a: Point, b: Double) -> Point { Point(x: a.x * b, y: a.y * b) }

        fileprivate func limited(to maximum: Double) -> Point {
            let speed = length
            return speed > maximum ? self * (maximum / speed) : self
        }
    }

    public struct Body: Codable, Sendable, Equatable {
        public var position: Point
        public var velocity: Point = .zero
    }

    public struct State: Codable, Sendable, Equatable {
        public var pucks: [Body]
        public var mallets: [Body]
        public var targets: [Point]
        public var scores = [0, 0]
        public var serveTimer = 1.2
        public let target: Int
        public let goalWidth: Double
        public var lastGoalBy: Int?
        public var hits = 0
        public var outcome: GameOutcome?

        fileprivate var idleTimes: [Double]
        fileprivate var serving: Seat
    }

    public enum Intent: Codable, Sendable, Equatable {
        case move(x: Double, y: Double)
    }

    public static func start(_ setup: GameSetup) -> State {
        let targets = [home(0), home(1)]
        let count = setup.variant == "twoPucks" ? 2 : 1
        return State(
            pucks: serve(count: count, toward: setup.startingSeat),
            mallets: targets.map { Body(position: $0) },
            targets: targets, target: 7, goalWidth: setup.variant == "narrow" ? 0.26 : 0.36,
            idleTimes: Array(repeating: 0, count: count), serving: setup.startingSeat
        )
    }

    public static func status(of state: State) -> GameStatus {
        state.outcome.map(GameStatus.finished) ?? .live
    }

    public static func canAct(_ seat: Seat, in state: State) -> Bool {
        state.outcome == nil && state.mallets.indices.contains(seat.index)
    }

    public static func clamp(_ point: Point, for seat: Seat) -> Point {
        let lower = seat == 0 ? height / 2 + malletRadius : malletRadius
        let upper = seat == 0 ? height - malletRadius : height / 2 - malletRadius
        return Point(x: min(max(point.x, malletRadius), 1 - malletRadius), y: min(max(point.y, lower), upper))
    }

    public static func apply(_ intent: Intent, by seat: Seat, to state: inout State) throws(RuleError) {
        guard state.outcome == nil else { throw .finished }
        guard canAct(seat, in: state) else { throw .notYourTurn }
        switch intent {
        case .move(let x, let y):
            guard x.isFinite, y.isFinite else { throw .illegal("Invalid mallet position") }
            state.targets[seat.index] = clamp(Point(x: x, y: y), for: seat)
        }
    }

    public static func advance(_ state: inout State, by seconds: Double) {
        guard seconds.isFinite, seconds > 0, state.outcome == nil else { return }
        let elapsed = min(seconds, 0.1)
        let steps = max(4, Int(ceil(elapsed * 240)))
        let dt = elapsed / Double(steps)
        for _ in 0..<steps {
            for index in state.mallets.indices {
                let movement = (state.targets[index] - state.mallets[index].position).limited(to: 4 * dt)
                state.mallets[index].position = state.mallets[index].position + movement
                state.mallets[index].velocity = movement * (1 / dt)
            }
            if state.serveTimer > 0 {
                state.serveTimer = max(0, state.serveTimer - dt)
                continue
            }
            for index in state.pucks.indices {
                var puck = state.pucks[index]
                puck.velocity = puck.velocity * exp(-0.6 * dt)
                puck.position = puck.position + puck.velocity * dt
                if let scorer = bounce(&puck, goalWidth: state.goalWidth) {
                    score(scorer, in: &state)
                    return
                }
                for mallet in state.mallets {
                    if collide(&puck, with: mallet) { state.hits += 1 }
                }
                state.pucks[index] = puck
                let corner = (puck.position.x < 0.14 || puck.position.x > 0.86)
                    && (puck.position.y < 0.14 || puck.position.y > height - 0.14)
                let idle = puck.velocity.length < (corner ? 0.2 : 0.03)
                state.idleTimes[index] = idle ? state.idleTimes[index] + dt : 0
                if state.idleTimes[index] > 4 {
                    // Alternate the side on a dead puck so the same player doesn't retain the serve.
                    state.serving = state.serving.next(of: 2)
                    state.pucks[index] = serve(count: state.pucks.count, toward: state.serving)[index]
                    state.idleTimes[index] = 0
                }
            }
        }
    }

    private static func home(_ seat: Seat) -> Point {
        Point(x: 0.5, y: seat == 0 ? height - 0.2 : 0.2)
    }

    private static func serve(count: Int, toward seat: Seat) -> [Body] {
        (0..<count).map { index in
            Body(position: Point(x: count == 1 ? 0.5 : 0.39 + Double(index) * 0.22,
                                 y: height / 2 + (seat == 0 ? 0.12 : -0.12)))
        }
    }

    private static func score(_ seat: Seat, in state: inout State) {
        state.scores[seat.index] += 1
        state.lastGoalBy = seat.index
        if state.scores[seat.index] == state.target {
            state.outcome = .winner(seat, of: 2, scores: state.scores, detail: "First to seven")
            return
        }
        state.serving = seat.next(of: 2)
        state.pucks = serve(count: state.pucks.count, toward: state.serving)
        state.idleTimes = Array(repeating: 0, count: state.pucks.count)
        state.serveTimer = 1.2
    }

    private static func bounce(_ puck: inout Body, goalWidth: Double) -> Seat? {
        if puck.position.x < puckRadius || puck.position.x > 1 - puckRadius {
            puck.position.x = min(max(puck.position.x, puckRadius), 1 - puckRadius)
            puck.velocity.x = (puck.position.x == puckRadius ? 1 : -1) * abs(puck.velocity.x) * 0.9
        }
        if abs(puck.position.x - 0.5) <= goalWidth / 2 {
            if puck.position.y <= 0 { return 0 }
            if puck.position.y >= height { return 1 }
        } else if puck.position.y < puckRadius || puck.position.y > height - puckRadius {
            puck.position.y = min(max(puck.position.y, puckRadius), height - puckRadius)
            puck.velocity.y = (puck.position.y == puckRadius ? 1 : -1) * abs(puck.velocity.y) * 0.9
        }
        return nil
    }

    private static func collide(_ puck: inout Body, with mallet: Body) -> Bool {
        let offset = puck.position - mallet.position
        let distance = offset.length
        let clearance = puckRadius + malletRadius
        guard distance < clearance else { return false }
        let normal = distance > 0.000001 ? offset * (1 / distance) : Point(x: 0, y: mallet.position.y > height / 2 ? -1 : 1)
        puck.position = mallet.position + normal * clearance
        let relative = puck.velocity - mallet.velocity
        let approach = relative.x * normal.x + relative.y * normal.y
        guard approach < 0 else { return false }
        puck.velocity = (puck.velocity - normal * (1.95 * approach)).limited(to: 3.2)
        return true
    }

    public static func aiIntent(for seat: Seat, in state: State, level: AILevel, random: inout SeededRandom) -> Intent? {
        guard canAct(seat, in: state) else { return nil }
        let home = home(seat)
        let forward: Double = seat == 0 ? -1 : 1
        let mallet = state.mallets[seat.index].position
        guard let puck = state.pucks.min(by: {
            abs($0.position.y - home.y) < abs($1.position.y - home.y)
        }) else { return .move(x: home.x, y: home.y) }
        let inHalf = (puck.position.y - height / 2) * forward <= 0
        let resting = puck.velocity.length < 0.15
        if level == .easy {
            // Follow at reduced speed, leaving the corners open. Take a short swing at a dead puck.
            if inHalf && resting && state.serveTimer == 0 {
                return .move(x: puck.position.x + 0.04 * forward, y: puck.position.y + 0.05 * forward)
            }
            let dx = (puck.position.x - mallet.x) * 0.01
            return .move(x: mallet.x + dx, y: home.y)
        }
        guard state.serveTimer == 0, inHalf || level == .hard else { return .move(x: home.x, y: home.y) }
        if level == .medium {
            return .move(x: puck.position.x + 0.035 * forward, y: puck.position.y + 0.05 * forward)
        }
        var x = puck.position.x + puck.velocity.x * 0.3
        while x < puckRadius || x > 1 - puckRadius {
            x = x < puckRadius ? 2 * puckRadius - x : 2 * (1 - puckRadius) - x
        }
        let y = puck.position.y + puck.velocity.y * 0.3
        let intercept = (y - height / 2) * forward <= 0
        guard intercept || inHalf else { return .move(x: home.x, y: home.y) }
        let approachX = resting ? puck.position.x : x
        let approachY = resting ? puck.position.y : min(max(y, puckRadius), height - puckRadius)
        let aimOffset = (approachX - 0.5) * 0.14 + 0.028 * forward
        return .move(x: approachX + aimOffset, y: approachY + 0.05 * forward)
    }
}
