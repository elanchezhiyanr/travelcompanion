import Foundation

/// Connect the opposite edges of a rhombus with an unbroken chain.
public enum Hex: GameRules {
    public static let game = GameID.hex

    public struct State: Codable, Sendable, Equatable {
        public var size: Int
        public var cells: [Int?]
        public var toMove: Seat
        public var moves: Int
        public var canSwap: Bool
        public var lastCell: Int?
        public var winningPath: [Int]
        public var outcome: GameOutcome?
    }

    public enum Intent: Codable, Sendable, Equatable {
        case place(cell: Int)
        case swap
    }

    private static let unreachable = 256

    private struct Board {
        let neighbours: [[Int]]
        let edges: [[[Int]]]

        init(size: Int) {
            let steps = [(-1, 0), (-1, 1), (0, -1), (0, 1), (1, -1), (1, 0)]
            neighbours = (0..<(size * size)).map { cell in
                steps.compactMap { dr, dc in
                    let row = cell / size + dr
                    let column = cell % size + dc
                    guard (0..<size).contains(row), (0..<size).contains(column) else { return nil }
                    return row * size + column
                }
            }
            edges = [
                [Array(0..<size), Array(((size - 1) * size)..<(size * size))],
                [(0..<size).map { $0 * size }, (0..<size).map { $0 * size + size - 1 }]
            ]
        }
    }

    public static func start(_ setup: GameSetup) -> State {
        let size = switch setup.variant {
        case "small": 7
        case "large": 13
        default: 11
        }
        return State(
            size: size, cells: Array(repeating: nil, count: size * size), toMove: setup.startingSeat,
            moves: 0, canSwap: false, lastCell: nil, winningPath: [], outcome: nil
        )
    }

    public static func status(of state: State) -> GameStatus {
        if let outcome = state.outcome { return .finished(outcome) }
        return .turn(state.toMove)
    }

    public static func apply(_ intent: Intent, by seat: Seat, to state: inout State) throws(RuleError) {
        let cell: Int
        switch intent {
        case .place(let index):
            guard state.cells.indices.contains(index) else { throw .illegal("No such cell") }
            guard state.cells[index] == nil else { throw .illegal("That cell is taken") }
            cell = index
        case .swap:
            guard state.canSwap, let first = state.lastCell else { throw .illegal("You can only swap on the second move") }
            cell = (first % state.size) * state.size + first / state.size
            state.cells[first] = nil
        }

        state.cells[cell] = seat.index
        state.lastCell = cell
        state.moves += 1
        state.canSwap = state.moves == 1

        if state.moves >= state.size * 2 - 1 {
            let board = Board(size: state.size)
            let search = distances(from: board.edges[seat.index][0], owner: seat.index, cells: state.cells, board: board)
            if let end = board.edges[seat.index][1].first(where: { search.cost[$0] == 0 }) {
                state.winningPath = path(to: end, parents: search.parent)
                state.outcome = .winner(seat, of: 2, detail: "Connected")
                return
            }
        }
        state.toMove = seat.next(of: 2)
    }

    public static func aiIntent(for seat: Seat, in state: State, level: AILevel, random: inout SeededRandom) -> Intent? {
        guard canAct(seat, in: state) else { return nil }
        if state.canSwap, let first = state.lastCell {
            let row = first / state.size - state.size / 2
            let column = first % state.size - state.size / 2
            if max(abs(row), abs(column), abs(row + column)) <= 2 { return .swap }
        }
        let board = Board(size: state.size)
        let empty = state.cells.indices.filter { state.cells[$0] == nil }
        if level == .easy {
            let adjacent = empty.filter { board.neighbours[$0].contains { state.cells[$0] != nil } }
            return random.pick(adjacent.isEmpty ? empty : adjacent).map { .place(cell: $0) }
        }
        guard !empty.isEmpty else { return nil }

        let ranked = candidates(for: seat.index, cells: state.cells, board: board, bridges: level == .hard)
        if level == .medium || ranked[0].score >= 10_000 {
            let best = ranked.prefix { $0.score == ranked[0].score }
            return random.pick(Array(best)).map { .place(cell: $0.cell) }
        }

        var bestScore = Int.min
        var bestCells: [Int] = []
        var cells = state.cells
        for move in ranked.prefix(12) {
            cells[move.cell] = seat.index
            let replies = candidates(for: 1 - seat.index, cells: cells, board: board, bridges: true)
            cells[move.cell] = nil
            let score = move.score - (replies.first?.score ?? 0)
            if score > bestScore {
                bestScore = score
                bestCells = [move.cell]
            } else if score == bestScore {
                bestCells.append(move.cell)
            }
        }
        return random.pick(bestCells).map { .place(cell: $0) }
    }

    private static func candidates(
        for owner: Int, cells: [Int?], board: Board, bridges: Bool
    ) -> [(cell: Int, score: Int)] {
        let opponent = 1 - owner
        let start = board.edges[owner][0], end = board.edges[owner][1]
        let forward = distances(from: start, owner: owner, cells: cells, board: board).cost
        let backward = distances(from: end, owner: owner, cells: cells, board: board).cost
        let ownCost = end.map { forward[$0] }.min() ?? unreachable
        let opponentStart = board.edges[opponent][0], opponentEnd = board.edges[opponent][1]
        let other = distances(from: opponentStart, owner: opponent, cells: cells, board: board)
        let otherEnd = opponentEnd.min { other.cost[$0] < other.cost[$1] }!
        let otherCost = other.cost[otherEnd]
        let otherPath = otherCost < unreachable ? Set(path(to: otherEnd, parents: other.parent)) : []

        return cells.indices.compactMap { cell in
            guard cells[cell] == nil else { return nil }
            // An empty cell on a shortest route saves exactly one stone when filled.
            let improvesOwnPath = forward[cell] + backward[cell] - 1 == ownCost && ownCost < unreachable
            if improvesOwnPath && ownCost == 1 { return (cell, 10_000) }
            var score = improvesOwnPath ? 16 : 0

            // Outside this particular shortest route, blocking a cell cannot raise its cost.
            if otherPath.contains(cell) {
                let blocked = distances(from: opponentStart, owner: opponent, cells: cells, board: board, excluding: cell)
                let blockedCost = opponentEnd.map { blocked.cost[$0] }.min() ?? unreachable
                score += (blockedCost - otherCost) * 16
            }
            if bridges { score += min(bridgeCount(from: cell, owner: owner, cells: cells, board: board), 3) }
            return (cell, score)
        }.sorted { $0.score == $1.score ? $0.cell < $1.cell : $0.score > $1.score }
    }

    private static func bridgeCount(from cell: Int, owner: Int, cells: [Int?], board: Board) -> Int {
        let adjacent = board.neighbours[cell]
        var shared: [Int: Int] = [:]
        for gap in adjacent where cells[gap] == nil {
            for stone in board.neighbours[gap] where cells[stone] == owner && !adjacent.contains(stone) {
                shared[stone, default: 0] += 1
            }
        }
        return shared.values.count { $0 >= 2 }
    }

    /// 0–1 BFS. A stack handles zero-cost edges and a FIFO handles one-cost edges.
    private static func distances(
        from edge: [Int], owner: Int, cells: [Int?], board: Board, excluding blocked: Int? = nil
    ) -> (cost: [Int], parent: [Int]) {
        var cost = Array(repeating: unreachable, count: cells.count)
        var parent = Array(repeating: -1, count: cells.count)
        var free: [Int] = []
        var paid: [Int] = []
        var head = 0
        for cell in edge where cell != blocked {
            switch cells[cell] {
            case owner?: cost[cell] = 0; free.append(cell)
            case nil: cost[cell] = 1; paid.append(cell)
            default: break
            }
        }

        while !free.isEmpty || head < paid.count {
            let cell: Int
            if let next = free.popLast() {
                cell = next
            } else {
                cell = paid[head]
                head += 1
            }
            for neighbour in board.neighbours[cell] where neighbour != blocked {
                let nextCost: Int
                switch cells[neighbour] {
                case owner?: nextCost = cost[cell]
                case nil: nextCost = cost[cell] + 1
                default: continue
                }
                guard nextCost < cost[neighbour] else { continue }
                cost[neighbour] = nextCost
                parent[neighbour] = cell
                if nextCost == cost[cell] {
                    free.append(neighbour)
                } else {
                    paid.append(neighbour)
                }
            }
        }
        return (cost, parent)
    }

    private static func path(to cell: Int, parents: [Int]) -> [Int] {
        var chain = [cell]
        var previous = parents[cell]
        while previous >= 0 {
            chain.append(previous)
            previous = parents[previous]
        }
        return chain.reversed()
    }
}
