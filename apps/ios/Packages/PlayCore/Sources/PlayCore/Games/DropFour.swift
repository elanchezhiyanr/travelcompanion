import Foundation

/// Four in a row. Reference implementation of `GameRules`: copy its shape for new games.
public enum DropFour: GameRules {
    public static let game = GameID.dropFour

    public struct State: Codable, Sendable, Equatable {
        public var columns: Int
        public var rows: Int
        public var popOut: Bool
        /// `cells[column][row]`, row 0 at the bottom. Holds the seat index or nil.
        public var cells: [[Int?]]
        public var toMove: Seat
        public var moves: Int
        /// Cells of the winning line, as (column, row) pairs flattened `column * rows + row`.
        public var winningCells: [Int]
        public var outcome: GameOutcome?
        /// Last move for highlighting.
        public var lastColumn: Int?

        public func disc(_ column: Int, _ row: Int) -> Int? {
            guard cells.indices.contains(column), cells[column].indices.contains(row) else { return nil }
            return cells[column][row]
        }

        public func height(of column: Int) -> Int { cells[column].prefix { $0 != nil }.count }
    }

    public enum Intent: Codable, Sendable, Equatable {
        case drop(column: Int)
        /// Pop-out variant: remove your own disc from the bottom of a column.
        case pop(column: Int)
    }

    public static func start(_ setup: GameSetup) -> State {
        let wide = setup.variant == "wide"
        let columns = wide ? 9 : 7
        let rows = wide ? 7 : 6
        return State(
            columns: columns, rows: rows, popOut: setup.variant == "popOut",
            cells: Array(repeating: Array(repeating: nil, count: rows), count: columns),
            toMove: Seat(setup.startingSeat.index % 2), moves: 0, winningCells: [], outcome: nil, lastColumn: nil
        )
    }

    public static func status(of state: State) -> GameStatus {
        if let outcome = state.outcome { return .finished(outcome) }
        return .turn(state.toMove)
    }

    public static func apply(_ intent: Intent, by seat: Seat, to state: inout State) throws(RuleError) {
        switch intent {
        case .drop(let column):
            guard state.cells.indices.contains(column) else { throw .illegal("No such column") }
            let row = state.height(of: column)
            guard row < state.rows else { throw .illegal("That column is full") }
            state.cells[column][row] = seat.index
        case .pop(let column):
            guard state.popOut else { throw .illegal("Popping is off in this game") }
            guard state.cells.indices.contains(column), state.cells[column][0] == seat.index else {
                throw .illegal("You can only pop your own disc")
            }
            state.cells[column].removeFirst()
            state.cells[column].append(nil)
        }
        state.moves += 1
        state.lastColumn = column(of: intent)
        settle(&state, mover: seat)
    }

    public static func aiIntent(for seat: Seat, in state: State, level: AILevel, random: inout SeededRandom) -> Intent? {
        let moves = legalMoves(in: state, for: seat)
        guard !moves.isEmpty else { return nil }
        if level == .easy, random.chance(0.5) { return random.pick(moves) }
        let depth = level == .hard ? 5 : 3
        var best: [Intent] = []
        var bestScore = Int.min
        for move in moves {
            var next = state
            guard (try? apply(move, by: seat, to: &next)) != nil else { continue }
            let score = childScore(next, mover: seat, depth: depth, alpha: -Int.max, beta: Int.max)
            if score > bestScore {
                bestScore = score
                best = [move]
            } else if score == bestScore {
                best.append(move)
            }
        }
        return random.pick(best) ?? moves.first
    }

    // MARK: - Helpers

    public static func legalMoves(in state: State, for seat: Seat) -> [Intent] {
        var moves = (0..<state.columns).filter { state.height(of: $0) < state.rows }.map { Intent.drop(column: $0) }
        if state.popOut {
            moves += (0..<state.columns).filter { state.cells[$0][0] == seat.index }.map { Intent.pop(column: $0) }
        }
        // Centre columns first helps the search cut off early.
        let centre = Double(state.columns - 1) / 2
        return moves.sorted { abs(Double(column(of: $0)) - centre) < abs(Double(column(of: $1)) - centre) }
    }

    private static func column(of intent: Intent) -> Int {
        switch intent {
        case .drop(let column), .pop(let column): column
        }
    }

    private static func settle(_ state: inout State, mover: Seat) {
        let lines = winningLines(in: state)
        let moverWins = lines[mover.index] ?? []
        let other = 1 - mover.index
        let otherWins = lines[other] ?? []
        if !moverWins.isEmpty {
            // In pop-out, a pop that completes lines for both players goes to the mover.
            state.winningCells = moverWins
            state.outcome = .winner(mover, of: 2, detail: "Four in a row")
        } else if !otherWins.isEmpty {
            state.winningCells = otherWins
            state.outcome = .winner(Seat(other), of: 2, detail: "Four in a row")
        } else if !state.popOut, state.cells.allSatisfy({ $0.allSatisfy { $0 != nil } }) {
            state.outcome = .draw(of: 2, detail: "Board full")
        } else if state.popOut, state.moves >= state.columns * state.rows * 4 {
            state.outcome = .draw(of: 2, detail: "No winner after a long game")
        } else {
            state.toMove = Seat(other)
        }
    }

    /// Cells of any four-in-a-row per seat index.
    static func winningLines(in state: State) -> [Int: [Int]] {
        var found: [Int: [Int]] = [:]
        let directions = [(1, 0), (0, 1), (1, 1), (1, -1)]
        for column in 0..<state.columns {
            for row in 0..<state.rows {
                guard let owner = state.disc(column, row) else { continue }
                for (dc, dr) in directions {
                    let cells = (0..<4).map { (column + dc * $0, row + dr * $0) }
                    if cells.allSatisfy({ state.disc($0.0, $0.1) == owner }) {
                        found[owner, default: []].append(contentsOf: cells.map { $0.0 * state.rows + $0.1 })
                    }
                }
            }
        }
        return found.mapValues { Array(Set($0)).sorted() }
    }

    /// Best score for the player to move in `state`.
    private static func search(_ state: State, depth: Int, alpha: Int, beta: Int) -> Int {
        let mover = state.toMove
        var alpha = alpha
        var best = -Int.max
        for move in legalMoves(in: state, for: mover) {
            var next = state
            guard (try? apply(move, by: mover, to: &next)) != nil else { continue }
            let score = childScore(next, mover: mover, depth: depth, alpha: alpha, beta: beta)
            best = max(best, score)
            alpha = max(alpha, score)
            if alpha >= beta { break }
        }
        return best == -Int.max ? 0 : best
    }

    /// Score of the position after `mover` moved, from `mover`'s side. Quicker wins score higher.
    private static func childScore(_ next: State, mover: Seat, depth: Int, alpha: Int, beta: Int) -> Int {
        if let outcome = next.outcome {
            if outcome.isDraw { return 0 }
            return outcome.winners.contains(mover) ? 10_000 + depth : -10_000 - depth
        }
        if depth <= 1 { return evaluate(next, for: mover) }
        return -search(next, depth: depth - 1, alpha: -beta, beta: -alpha)
    }

    /// Counts open windows of four: more of your discs with none of theirs scores higher.
    private static func evaluate(_ state: State, for seat: Seat) -> Int {
        var score = 0
        let directions = [(1, 0), (0, 1), (1, 1), (1, -1)]
        for column in 0..<state.columns {
            for row in 0..<state.rows {
                for (dc, dr) in directions {
                    let endC = column + dc * 3, endR = row + dr * 3
                    guard (0..<state.columns).contains(endC), (0..<state.rows).contains(endR) else { continue }
                    var mine = 0, theirs = 0
                    for step in 0..<4 {
                        switch state.cells[column + dc * step][row + dr * step] {
                        case seat.index?: mine += 1
                        case nil: break
                        default: theirs += 1
                        }
                    }
                    if theirs == 0 { score += [0, 1, 4, 16, 0][mine] }
                    if mine == 0 { score -= [0, 1, 4, 18, 0][theirs] }
                }
            }
        }
        return score
    }
}
