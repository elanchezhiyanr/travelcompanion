import Foundation

/// Nine linked games of noughts and crosses. Each square points to the next board.
public enum GridOfGrids: GameRules {
    public static let game = GameID.gridOfGrids

    public struct State: Codable, Sendable, Equatable {
        public var variant: String
        public var cells: [Int?]
        /// Nil means open, 0 and 1 are seat indices, and 2 is a drawn board.
        public var boardWinner: [Int?]
        public var forcedBoard: Int?
        public var toMove: Seat
        public var lastMove: Int?
        public var winningBoards: [Int]
        public var outcome: GameOutcome?

        public func isPlayable(_ board: Int) -> Bool {
            outcome == nil && boardWinner.indices.contains(board) && boardWinner[board] == nil
                && (forcedBoard == nil || forcedBoard == board)
        }
    }

    public enum Intent: Codable, Sendable, Equatable {
        case mark(board: Int, cell: Int)
    }

    private static let lines = [
        (0, 1, 2), (3, 4, 5), (6, 7, 8),
        (0, 3, 6), (1, 4, 7), (2, 5, 8),
        (0, 4, 8), (2, 4, 6)
    ]
    private static let positionWeight = [2, 1, 2, 1, 3, 1, 2, 1, 2]

    public static func start(_ setup: GameSetup) -> State {
        State(
            variant: setup.variant, cells: Array(repeating: nil, count: 81),
            boardWinner: Array(repeating: nil, count: 9), forcedBoard: nil,
            toMove: setup.startingSeat, lastMove: nil, winningBoards: [], outcome: nil
        )
    }

    public static func status(of state: State) -> GameStatus {
        if let outcome = state.outcome { return .finished(outcome) }
        return .turn(state.toMove)
    }

    public static func apply(_ intent: Intent, by seat: Seat, to state: inout State) throws(RuleError) {
        guard case let .mark(board, cell) = intent, (0..<9).contains(board), (0..<9).contains(cell) else {
            throw .illegal("No such square")
        }
        guard state.isPlayable(board) else { throw .illegal("Play in the highlighted board") }
        let index = board * 9 + cell
        guard state.cells[index] == nil else { throw .illegal("That square is taken") }
        mark(index, by: seat, in: &state)
    }

    private static func mark(_ index: Int, by seat: Seat, in state: inout State) {
        let board = index / 9
        let offset = board * 9
        let target = index % 9
        state.cells[index] = seat.index
        state.lastMove = index

        if winningLine(in: state.cells, offset: offset, owner: seat.index) != nil {
            state.boardWinner[board] = seat.index
            if state.variant != "majority",
               let (a, b, c) = winningLine(in: state.boardWinner, offset: 0, owner: seat.index) {
                state.winningBoards = [a, b, c]
                let winner = state.variant == "reverse" ? seat.next(of: 2) : seat
                state.outcome = .winner(winner, of: 2, detail: "Three boards in a line")
            }
        } else if !state.cells[offset..<(offset + 9)].contains(nil) {
            state.boardWinner[board] = 2
        }

        if state.outcome == nil, !state.boardWinner.contains(nil) {
            let scores = [0, 1].map { owner in state.boardWinner.count { $0 == owner } }
            if state.variant == "reverse" || scores[0] == scores[1] {
                state.outcome = .draw(of: 2, scores: scores, detail: state.variant == "reverse" ? "Boards full" : "Most boards")
            } else {
                state.outcome = .winner(scores[0] > scores[1] ? 0 : 1, of: 2, scores: scores, detail: "Most boards")
            }
        }

        state.forcedBoard = state.outcome == nil && state.boardWinner[target] == nil ? target : nil
        if state.outcome == nil { state.toMove = seat.next(of: 2) }
    }

    private static func winningLine(in cells: [Int?], offset: Int, owner: Int) -> (Int, Int, Int)? {
        lines.first { a, b, c in
            cells[offset + a] == owner && cells[offset + b] == owner && cells[offset + c] == owner
        }
    }

    private static func legalCells(in state: State) -> [Int] {
        let boards = state.forcedBoard.map { [$0] } ?? Array(0..<9)
        return boards.filter { state.isPlayable($0) }.flatMap { board in
            let offset = board * 9
            return (offset..<(offset + 9)).filter { state.cells[$0] == nil }
        }
    }

    public static func aiIntent(for seat: Seat, in state: State, level: AILevel, random: inout SeededRandom) -> Intent? {
        guard canAct(seat, in: state) else { return nil }
        let moves = legalCells(in: state)
        if level == .easy { return random.pick(moves).map(intent) }

        let ranked = ordered(moves, in: state)
        guard let first = ranked.first else { return nil }
        if level == .medium {
            return random.pick(ranked.prefix { $0.score == first.score }.map(\.index)).map(intent)
        }

        // Bound the branching factor when either player can choose any small board.
        var best = first.index
        var alpha = -20_000
        for move in ranked.prefix(18) {
            let score = -search(move.state, for: seat.next(of: 2), depth: 3, alpha: -20_000, beta: -alpha)
            if score > alpha {
                alpha = score
                best = move.index
            }
        }
        return intent(best)
    }

    private static func intent(_ index: Int) -> Intent {
        .mark(board: index / 9, cell: index % 9)
    }

    private static func ordered(_ moves: [Int], in state: State) -> [(index: Int, state: State, score: Int)] {
        let seat = state.toMove
        let other = seat.next(of: 2)
        return moves.map { index in
            var next = state
            mark(index, by: seat, in: &next)
            if let outcome = next.outcome {
                let score = outcome.isDraw ? 0 : (outcome.winners.contains(seat) ? 10_000 : -10_000)
                return (index, next, score)
            }
            let board = index / 9
            var score = positionWeight[index % 9]
            if next.boardWinner[board] == seat.index { score += 100 }
            if canWinSquare(index, in: state, owner: other.index) { score += 40 }
            let targets = next.forcedBoard.map { [$0] } ?? Array(0..<9)
            if targets.contains(where: { target in
                next.boardWinner[target] == nil && (target * 9..<(target * 9 + 9)).contains {
                    next.cells[$0] == nil && canWinSquare($0, in: next, owner: other.index)
                }
            }) {
                score -= 12
            }
            return (index, next, score)
        }.sorted { $0.score == $1.score ? $0.index < $1.index : $0.score > $1.score }
    }

    private static func canWinSquare(_ index: Int, in state: State, owner: Int) -> Bool {
        let offset = index / 9 * 9
        let cell = index % 9
        return lines.contains { a, b, c in
            (cell == a && state.cells[offset + b] == owner && state.cells[offset + c] == owner)
                || (cell == b && state.cells[offset + a] == owner && state.cells[offset + c] == owner)
                || (cell == c && state.cells[offset + a] == owner && state.cells[offset + b] == owner)
        }
    }

    private static func search(_ state: State, for seat: Seat, depth: Int, alpha: Int, beta: Int) -> Int {
        if let outcome = state.outcome {
            if outcome.isDraw { return 0 }
            return outcome.winners.contains(seat) ? 10_000 + depth : -10_000 - depth
        }
        if depth == 0 { return evaluate(state, for: seat) }
        var best = -20_000
        var lowerBound = alpha
        for move in ordered(legalCells(in: state), in: state).prefix(8) {
            let score = -search(move.state, for: seat.next(of: 2), depth: depth - 1, alpha: -beta, beta: -lowerBound)
            best = max(best, score)
            lowerBound = max(lowerBound, score)
            if lowerBound >= beta { break }
        }
        return best
    }

    private static func evaluate(_ state: State, for seat: Seat) -> Int {
        let opponent = seat.next(of: 2).index
        var score = 0
        for board in 0..<9 {
            switch state.boardWinner[board] {
            case seat.index?: score += 32 + positionWeight[board]
            case opponent?: score -= 32 + positionWeight[board]
            case nil:
                score += lineScore(state.cells, offset: board * 9, owner: seat.index, twoWeight: 6)
            default: break
            }
        }
        if state.variant != "majority" {
            let lineValue = lineScore(state.boardWinner, offset: 0, owner: seat.index, twoWeight: 25)
            score += state.variant == "reverse" ? -lineValue * 2 : lineValue
        }
        return score
    }

    private static func lineScore(_ cells: [Int?], offset: Int, owner: Int, twoWeight: Int) -> Int {
        let other = 1 - owner
        var score = 0
        for (a, b, c) in lines {
            let first = cells[offset + a], second = cells[offset + b], third = cells[offset + c]
            let mine = (first == owner ? 1 : 0) + (second == owner ? 1 : 0) + (third == owner ? 1 : 0)
            let theirs = (first == other ? 1 : 0) + (second == other ? 1 : 0) + (third == other ? 1 : 0)
            if first == 2 || second == 2 || third == 2 { continue }
            if theirs == 0 { score += mine == 2 ? twoWeight : mine }
            if mine == 0 { score -= theirs == 2 ? twoWeight : theirs }
        }
        return score
    }
}
