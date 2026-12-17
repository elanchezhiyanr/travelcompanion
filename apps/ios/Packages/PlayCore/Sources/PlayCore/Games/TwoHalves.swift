import Foundation

public enum TwoHalves: GameRules {
    public static let game = GameID.twoHalves

    public enum Variant: String, Codable, Sendable, Equatable {
        case maze, panel, spot
    }

    public enum Direction: Int, Codable, Sendable, Equatable, CaseIterable {
        case up, right, down, left

        public var wall: UInt8 { 1 << rawValue }
        var opposite: Direction { Direction(rawValue: (rawValue + 2) % 4)! }

        func neighbor(of cell: Int, size: Int) -> Int? {
            switch self {
            case .up: cell >= size ? cell - size : nil
            case .right: cell % size < size - 1 ? cell + 1 : nil
            case .down: cell / size < size - 1 ? cell + size : nil
            case .left: cell % size > 0 ? cell - 1 : nil
            }
        }
    }

    public enum TileColor: String, Codable, Sendable, Equatable, CaseIterable {
        case red, blue, yellow, white, black
    }

    public enum Symbol: String, Codable, Sendable, Equatable, CaseIterable {
        case moon, leaf, drop, flame, bolt, star, heart, cloud, snowflake, sun, music, key

        public var image: String {
            switch self {
            case .snowflake: "snowflake"
            case .sun: "sun.max.fill"
            case .music: "music.note"
            default: rawValue + ".fill"
            }
        }
    }

    public struct Tile: Codable, Sendable, Equatable {
        public var color: TileColor
        public var symbol: Symbol
    }

    public enum PanelRule: Codable, Sendable, Equatable {
        case oddSerialSecond
        case repeatedColorLast(TileColor)
        case symbolFirst(Symbol)
        case colorFirst(TileColor)
        case fallbackFirst

        public var text: String {
            switch self {
            case .oddSerialSecond: "If the serial ends in an odd digit, cut the second wire."
            case .repeatedColorLast(let color): "If more than one wire is \(color.rawValue), cut the last \(color.rawValue) wire."
            case .symbolFirst(let symbol): "If a wire shows a \(symbol.rawValue), cut the first wire with that symbol."
            case .colorFirst(let color): "If there is a \(color.rawValue) wire, cut the first \(color.rawValue) wire."
            case .fallbackFirst: "Otherwise cut the first wire."
            }
        }

        func wire(in wires: [Tile], serial: String) -> Int? {
            switch self {
            case .oddSerialSecond: (serial.last?.wholeNumberValue ?? 0).isMultiple(of: 2) ? nil : 1
            case .repeatedColorLast(let color):
                wires.filter { $0.color == color }.count > 1 ? wires.lastIndex { $0.color == color } : nil
            case .symbolFirst(let symbol): wires.firstIndex { $0.symbol == symbol }
            case .colorFirst(let color): wires.firstIndex { $0.color == color }
            case .fallbackFirst: 0
            }
        }
    }

    public struct State: Codable, Sendable, Equatable {
        public var variant: Variant
        public var guide: Seat
        public var doer: Seat { guide.next(of: 2) }
        public var cleared = 0
        public var mistakes = 0
        public var outcome: GameOutcome?
        public var size = 0

        public var position = 0
        public var exit: Int?
        public var walls: [UInt8] = []
        public var bumped: [UInt8] = []
        public var visited: [Int] = []

        public var wires: [Tile] = []
        public var serial: String?
        public var manual: [PanelRule] = []
        public var cutWires: [Int] = []

        /// Slot 0 and slot 1 stay in seat order, even when a snapshot removes one slot's tiles.
        public var grids: [[Tile]] = [[], []]
        var answer: Int?
        var random: SeededRandom?
    }

    public enum Intent: Codable, Sendable, Equatable {
        case step(Direction)
        case cut(Int)
        case pick(Int)
    }

    public static func start(_ setup: GameSetup) -> State {
        var state = State(
            variant: Variant(rawValue: setup.variant) ?? .maze,
            guide: setup.startingSeat.next(of: 2), random: SeededRandom(seed: setup.seed)
        )
        makePuzzle(&state)
        return state
    }

    public static func status(of state: State) -> GameStatus {
        if let outcome = state.outcome { return .finished(outcome) }
        return state.variant == .spot ? .waiting(for: [0, 1]) : .turn(state.doer)
    }

    public static func canAct(_ seat: Seat, in state: State) -> Bool {
        status(of: state).canAct(seat)
    }

    public static func redacted(_ state: State, for viewer: Seat?) -> State {
        // A local table renders the two roles from the full state.
        guard let viewer else { return state }
        var view = state
        view.random = nil
        view.answer = nil
        if viewer != state.guide {
            view.walls = []
            view.exit = nil
            view.manual = []
        }
        if viewer != state.doer {
            view.wires = []
            view.serial = nil
            view.cutWires = []
        }
        for index in view.grids.indices where index != viewer.index {
            view.grids[index] = []
        }
        return view
    }

    public static func apply(_ intent: Intent, by seat: Seat, to state: inout State) throws(RuleError) {
        guard state.outcome == nil else { throw .finished }
        guard canAct(seat, in: state) else { throw .notYourTurn }
        guard state.random != nil else { throw .illegal("Waiting for the host") }
        switch (state.variant, intent) {
        case (.maze, .step(let direction)):
            if state.walls[state.position] & direction.wall != 0 {
                state.bumped[state.position] |= direction.wall
                if let neighbor = direction.neighbor(of: state.position, size: state.size) {
                    state.bumped[neighbor] |= direction.opposite.wall
                }
                mistake(&state)
            } else if let next = direction.neighbor(of: state.position, size: state.size) {
                state.position = next
                if !state.visited.contains(next) { state.visited.append(next) }
                if next == state.exit { clear(&state) }
            }
        case (.panel, .cut(let index)):
            guard state.wires.indices.contains(index) else { throw .illegal("No such wire") }
            guard !state.cutWires.contains(index) else { throw .illegal("That wire is already cut") }
            if index == state.answer {
                clear(&state)
            } else {
                state.cutWires.append(index)
                mistake(&state)
            }
        case (.spot, .pick(let index)):
            guard (0..<(state.size * state.size)).contains(index) else { throw .illegal("No such tile") }
            if index == state.answer { clear(&state) } else { mistake(&state) }
        default:
            throw .illegal("That move is unavailable")
        }
    }

    private static func clear(_ state: inout State) {
        state.cleared += 1
        state.guide = state.guide.next(of: 2)
        makePuzzle(&state)
    }

    private static func mistake(_ state: inout State) {
        state.mistakes += 1
        if state.mistakes == 3 {
            state.outcome = .team(
                succeeded: state.cleared > 0, score: state.cleared, of: 2,
                detail: "Cleared \(state.cleared) puzzles"
            )
        }
    }

    public static func aiIntent(for seat: Seat, in state: State, level: AILevel, random: inout SeededRandom) -> Intent? {
        guard canAct(seat, in: state), state.random != nil else { return nil }
        let mistakeChance: Double
        switch level {
        case .easy: mistakeChance = 0.30
        case .medium: mistakeChance = 0.14
        case .hard: mistakeChance = 0.05
        }
        let miss = random.chance(mistakeChance)
        switch state.variant {
        case .maze:
            if miss, let wall = random.pick(Direction.allCases.filter({ state.walls[state.position] & $0.wall != 0 })) {
                return .step(wall)
            }
            return routeToExit(in: state).map(Intent.step)
        case .panel:
            let alternatives = state.wires.indices.filter { $0 != state.answer && !state.cutWires.contains($0) }
            if miss, let wire = random.pick(alternatives) { return .cut(wire) }
            return state.answer.map(Intent.cut)
        case .spot:
            if miss, let tile = random.pick(state.grids[seat.index].indices.filter({ $0 != state.answer })) {
                return .pick(tile)
            }
            return state.answer.map(Intent.pick)
        }
    }

    private static func routeToExit(in state: State) -> Direction? {
        guard let exit = state.exit else { return nil }
        var queue = [state.position]
        var seen: Set<Int> = [state.position]
        var firstStep: [Int: Direction] = [:]
        var cursor = 0
        while cursor < queue.count {
            let cell = queue[cursor]
            cursor += 1
            for direction in Direction.allCases where state.walls[cell] & direction.wall == 0 {
                guard let next = direction.neighbor(of: cell, size: state.size), seen.insert(next).inserted else { continue }
                firstStep[next] = firstStep[cell] ?? direction
                if next == exit { return firstStep[next] }
                queue.append(next)
            }
        }
        return nil
    }
}
