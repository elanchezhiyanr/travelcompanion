import Foundation

public enum SeaHunt: GameRules {
    public static let game = GameID.seaHunt

    public struct Ship: Codable, Hashable, Sendable {
        public var origin: Int
        public let length: Int
        public var horizontal: Bool

        public init(origin: Int, length: Int, horizontal: Bool) {
            self.origin = origin
            self.length = length
            self.horizontal = horizontal
        }

        public func cells(size: Int) -> [Int] {
            guard length > 0, (0..<(size * size)).contains(origin),
                  length <= size - (horizontal ? origin % size : origin / size)
            else { return [] }
            return (0..<length).map { origin + $0 * (horizontal ? 1 : size) }
        }
    }

    public enum Shot: Codable, Sendable, Equatable {
        case miss, hit, sunk(Int)
    }

    public struct Ping: Codable, Sendable, Equatable {
        public let center: Int
        public let count: Int
    }

    public struct State: Codable, Sendable, Equatable {
        public let variant: String
        public let size: Int
        public let lengths: [Int]
        public var toMove: Seat
        public var fleets: [[Ship]]
        public var placed = [false, false]
        public var shots: [[Shot?]]
        public var sunk: [[Ship]] = [[], []]
        public var pings: [Ping?] = [nil, nil]
        public var lastShot: Shot?
        public var outcome: GameOutcome?

        public var placing: Bool { placed.contains(false) }

        public func shotCount(for seat: Seat) -> Int {
            let target = seat.next(of: 2).index
            return min(lengths.count - sunk[seat.index].count, shots[target].filter { $0 == nil }.count)
        }

        public func area(around center: Int) -> [Int] {
            let row = center / size
            let col = center % size
            return (max(0, row - 1)...min(size - 1, row + 1)).flatMap { r in
                (max(0, col - 1)...min(size - 1, col + 1)).map { r * size + $0 }
            }
        }
    }

    public enum Intent: Codable, Sendable, Equatable {
        case placeFleet([Ship])
        case fire(Int)
        case salvo([Int])
        case sonar(Int)
    }

    public static func start(_ setup: GameSetup) -> State {
        let quick = setup.variant == "quick"
        let size = quick ? 8 : 10
        return State(variant: setup.variant, size: size, lengths: quick ? [4, 3, 3, 2] : [5, 4, 3, 3, 2],
                     toMove: setup.startingSeat, fleets: [[], []],
                     shots: Array(repeating: Array(repeating: nil, count: size * size), count: 2))
    }

    public static func status(of state: State) -> GameStatus {
        if let outcome = state.outcome { return .finished(outcome) }
        if state.placing { return .waiting(for: Set(state.placed.indices.filter { !state.placed[$0] }.map { Seat($0) })) }
        return .turn(state.toMove)
    }

    public static func validFleet(_ fleet: [Ship], size: Int, lengths: [Int]) -> Bool {
        guard fleet.map(\.length).sorted() == lengths.sorted() else { return false }
        let cells = fleet.flatMap { $0.cells(size: size) }
        return cells.count == lengths.reduce(0, +) && Set(cells).count == cells.count
    }

    private static func placements(size: Int, length: Int) -> [Ship] {
        (0..<(size * size)).flatMap { origin in
            [true, false].compactMap { horizontal in
                let ship = Ship(origin: origin, length: length, horizontal: horizontal)
                return ship.cells(size: size).isEmpty ? nil : ship
            }
        }
    }

    public static func randomFleet(size: Int, lengths: [Int], random: inout SeededRandom) -> [Ship] {
        let choices = lengths.map { random.shuffled(placements(size: size, length: $0)) }
        var fleet: [Ship] = []
        func place(_ index: Int, used: Set<Int>) -> Bool {
            if index == choices.count { return true }
            for ship in choices[index] {
                let cells = ship.cells(size: size)
                guard used.isDisjoint(with: cells) else { continue }
                fleet.append(ship)
                if place(index + 1, used: used.union(cells)) { return true }
                fleet.removeLast()
            }
            return false
        }
        return place(0, used: []) ? fleet : []
    }

    public static func apply(_ intent: Intent, by seat: Seat, to state: inout State) throws(RuleError) {
        guard status(of: state).canAct(seat) else { throw .notYourTurn }
        let index = seat.index
        if state.placing {
            guard case .placeFleet(let fleet) = intent, validFleet(fleet, size: state.size, lengths: state.lengths)
            else { throw .illegal("Place every ship without overlaps") }
            state.fleets[index] = fleet
            state.placed[index] = true
            return
        }

        let target = seat.next(of: 2)
        let cells: [Int]
        switch intent {
        case .sonar(let center):
            guard state.variant == "sonar", state.pings[index] == nil else { throw .illegal("Sonar is unavailable") }
            guard state.shots[target.index].indices.contains(center) else { throw .illegal("Choose a cell on the board") }
            let area = Set(state.area(around: center))
            let count = state.fleets[target.index].flatMap { $0.cells(size: state.size) }.filter { area.contains($0) }.count
            state.pings[index] = Ping(center: center, count: count)
            state.lastShot = nil
            state.toMove = target
            return
        case .fire(let cell) where state.variant != "salvo":
            cells = [cell]
        case .salvo(let salvo) where state.variant == "salvo":
            guard salvo.count == state.shotCount(for: seat) else { throw .illegal("Choose one shot per ship afloat") }
            cells = salvo
        default:
            throw .illegal("Choose a shot")
        }
        guard cells.allSatisfy({ state.shots[target.index].indices.contains($0) })
        else { throw .illegal("Choose a cell on the board") }
        guard Set(cells).count == cells.count, cells.allSatisfy({ state.shots[target.index][$0] == nil })
        else { throw .illegal("Already fired there") }

        var result: Shot = .miss
        for cell in cells {
            if let ship = state.fleets[target.index].first(where: { $0.cells(size: state.size).contains(cell) }) {
                state.shots[target.index][cell] = .hit
                if ship.cells(size: state.size).allSatisfy({ state.shots[target.index][$0] != nil }) {
                    state.sunk[target.index].append(ship)
                    state.shots[target.index][cell] = .sunk(ship.length)
                    result = .sunk(ship.length)
                } else if case .miss = result {
                    result = .hit
                }
            } else {
                state.shots[target.index][cell] = .miss
            }
        }
        state.lastShot = result
        if state.sunk[target.index].count == state.lengths.count {
            state.outcome = .winner(seat, of: 2, detail: "Fleet sunk")
        } else {
            state.toMove = target
        }
    }

    public static func redacted(_ state: State, for viewer: Seat?) -> State {
        var copy = state
        for index in state.fleets.indices where viewer?.index != index {
            copy.fleets[index] = state.sunk[index]
            copy.pings[index] = nil
        }
        return copy
    }

    public static func aiIntent(for seat: Seat, in state: State, level: AILevel, random: inout SeededRandom) -> Intent? {
        guard status(of: state).canAct(seat) else { return nil }
        if state.placing {
            return .placeFleet(randomFleet(size: state.size, lengths: state.lengths, random: &random))
        }
        let target = seat.next(of: 2).index
        let board = state.shots[target]
        let available = board.indices.filter { board[$0] == nil }
        let count = state.variant == "salvo" ? state.shotCount(for: seat) : 1
        guard !available.isEmpty else { return nil }
        var ranked = random.shuffled(available)
        if level != .easy {
            let sunk = Set(state.sunk[target].flatMap { $0.cells(size: state.size) })
            let hits = Set(board.indices.filter { board[$0] == .hit && !sunk.contains($0) })
            var scores = Array(repeating: 0, count: board.count)
            var lengths = state.lengths
            for ship in state.sunk[target] {
                if let index = lengths.firstIndex(of: ship.length) { lengths.remove(at: index) }
            }
            for length in lengths {
                for ship in placements(size: state.size, length: length) {
                    let cells = ship.cells(size: state.size)
                    guard cells.allSatisfy({ !sunk.contains($0) && board[$0] != .miss }) else { continue }
                    let knownHits = cells.filter { hits.contains($0) }.count
                    let weight = level == .hard ? 1 + knownHits * knownHits * 100 : knownHits
                    for cell in cells where board[cell] == nil {
                        if level == .hard {
                            scores[cell] += weight
                        } else if knownHits > 0 {
                            let step = ship.horizontal ? 1 : state.size
                            if cells.contains(where: { hits.contains($0) && abs($0 - cell) == step }) {
                                scores[cell] = max(scores[cell], 2 + knownHits)
                            }
                        }
                    }
                }
            }
            if level == .medium {
                for cell in available where scores[cell] == 0 {
                    scores[cell] = (cell / state.size + cell % state.size).isMultiple(of: 2) ? 1 : 0
                }
            }
            ranked.sort { scores[$0] > scores[$1] }
        }
        return state.variant == "salvo" ? .salvo(Array(ranked.prefix(count))) : .fire(ranked[0])
    }
}
