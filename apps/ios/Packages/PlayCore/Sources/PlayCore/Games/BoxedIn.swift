import Foundation

public enum BoxedIn: GameRules {
    public static let game = GameID.boxedIn

    public struct Line: Codable, Hashable, Sendable {
        public let horizontal: Bool
        public let row: Int
        public let col: Int

        public init(horizontal: Bool, row: Int, col: Int) {
            self.horizontal = horizontal
            self.row = row
            self.col = col
        }
    }

    public struct State: Codable, Sendable, Equatable {
        public let dots: Int
        public var horizontal: [Int?]
        public var vertical: [Int?]
        public var boxes: [Int?]
        public let golden: [Int]
        public var scores: [Int]
        public var toMove: Seat
        public var lastLine: Line?
        public var outcome: GameOutcome?
        var random: SeededRandom

        public func owner(of line: Line) -> Int? {
            line.horizontal ? horizontal[line.row * (dots - 1) + line.col] : vertical[line.row * dots + line.col]
        }

        public var lines: [Line] {
            horizontal.indices.map { Line(horizontal: true, row: $0 / (dots - 1), col: $0 % (dots - 1)) }
                + vertical.indices.map { Line(horizontal: false, row: $0 / dots, col: $0 % dots) }
        }

        func sides(of box: Int) -> [Line] {
            let row = box / (dots - 1)
            let col = box % (dots - 1)
            return [
                Line(horizontal: true, row: row, col: col),
                Line(horizontal: true, row: row + 1, col: col),
                Line(horizontal: false, row: row, col: col),
                Line(horizontal: false, row: row, col: col + 1)
            ]
        }
    }

    public enum Intent: Codable, Sendable, Equatable {
        case draw(Line)
    }

    public static func start(_ setup: GameSetup) -> State {
        let dots = setup.variant == "large" ? 7 : setup.variant == "golden" ? 6 : 5
        let count = (dots - 1) * (dots - 1)
        var random = SeededRandom(seed: setup.seed)
        let golden = setup.variant == "golden" ? random.shuffled(Array(0..<count)).prefix(4).sorted() : []
        let edges = Array<Int?>(repeating: nil, count: dots * (dots - 1))
        return State(dots: dots, horizontal: edges, vertical: edges, boxes: Array(repeating: nil, count: count),
                     golden: golden, scores: Array(repeating: 0, count: setup.seatCount),
                     toMove: setup.startingSeat, random: random)
    }

    public static func status(of state: State) -> GameStatus {
        state.outcome.map(GameStatus.finished) ?? .turn(state.toMove)
    }

    public static func apply(_ intent: Intent, by seat: Seat, to state: inout State) throws(RuleError) {
        guard status(of: state).canAct(seat) else { throw .notYourTurn }
        let line: Line
        switch intent { case .draw(let edge): line = edge }
        guard (0..<(line.horizontal ? state.dots : state.dots - 1)).contains(line.row),
              (0..<(line.horizontal ? state.dots - 1 : state.dots)).contains(line.col)
        else { throw .illegal("Choose a line on the board") }
        guard state.owner(of: line) == nil else { throw .illegal("That line is already drawn") }
        if line.horizontal {
            state.horizontal[line.row * (state.dots - 1) + line.col] = seat.index
        } else {
            state.vertical[line.row * state.dots + line.col] = seat.index
        }
        state.lastLine = line
        var claimed = false
        for box in state.boxes.indices where state.boxes[box] == nil {
            if state.sides(of: box).allSatisfy({ state.owner(of: $0) != nil }) {
                state.boxes[box] = seat.index
                state.scores[seat.index] += state.golden.contains(box) ? 3 : 1
                claimed = true
            }
        }
        if state.boxes.allSatisfy({ $0 != nil }) {
            state.outcome = .ranked(byScores: state.scores, detail: "Most boxes")
        } else if !claimed {
            state.toMove = seat.next(of: state.scores.count)
        }
    }

    public static func aiIntent(for seat: Seat, in state: State, level: AILevel, random: inout SeededRandom) -> Intent? {
        guard status(of: state).canAct(seat) else { return nil }
        let moves = state.lines.filter { state.owner(of: $0) == nil }
        let missing = state.boxes.indices.map { state.sides(of: $0).filter { state.owner(of: $0) == nil } }
        let captures = moves.filter { move in missing.contains([move]) }
        let safe = moves.filter { move in !missing.contains { $0.count == 2 && $0.contains(move) } }

        func forcedEdges(after move: Line, missing: [[Line]]) -> Set<Line> {
            var drawn: Set<Line> = [move]
            var changed = true
            while changed {
                changed = false
                for edges in missing where !edges.isEmpty {
                    let left = edges.filter { !drawn.contains($0) }
                    if left.count == 1 {
                        drawn.insert(left[0])
                        changed = true
                    }
                }
            }
            return drawn
        }

        func exposed(by move: Line, missing: [[Line]]) -> Int {
            let drawn = forcedEdges(after: move, missing: missing)
            return missing.indices.reduce(0) { score, box in
                let edges = missing[box]
                guard !edges.isEmpty, edges != [move], edges.allSatisfy(drawn.contains) else { return score }
                return score + (state.golden.contains(box) ? 3 : 1)
            }
        }

        if !captures.isEmpty {
            if level == .hard, state.scores.count == 2, safe.allSatisfy({ captures.contains($0) }) {
                for move in moves where !captures.contains(move) {
                    let drawn = forcedEdges(after: move, missing: missing)
                    let handout = missing.indices.filter { box in
                        !missing[box].isEmpty && missing[box].allSatisfy(drawn.contains)
                    }
                    guard handout.count == 2, handout.allSatisfy({ !state.golden.contains($0) }),
                          captures.allSatisfy(drawn.contains)
                    else { continue }

                    // Give up two boxes only when the opponent must then open a more valuable chain.
                    let remaining = missing.map { $0.filter { !drawn.contains($0) } }
                    let openings = moves.filter { !drawn.contains($0) }
                    if !openings.isEmpty, openings.allSatisfy({ exposed(by: $0, missing: remaining) > 2 }) {
                        return .draw(move)
                    }
                }
            }
            return random.pick(captures).map(Intent.draw)
        }
        if level == .easy { return random.pick(moves).map(Intent.draw) }
        if let move = random.pick(safe) { return .draw(move) }
        let ranked = moves.map { move in
            let cost = level == .hard
                ? exposed(by: move, missing: missing)
                : missing.filter { $0.count == 2 && $0.contains(move) }.count
            return (move, cost)
        }
        let lowest = ranked.map { $0.1 }.min()
        return random.pick(ranked.filter { $0.1 == lowest }.map { $0.0 }).map(Intent.draw)
    }
}
