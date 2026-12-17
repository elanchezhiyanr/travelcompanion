import Foundation

extension TwoHalves {
    static func makePuzzle(_ state: inout State) {
        guard var random = state.random else { return }
        switch state.variant {
        case .maze:
            let size = 5 + min(state.cleared / 2, 4)
            state.size = size
            state.position = 0
            state.exit = size * size - 1
            state.visited = [0]
            state.walls = maze(size: size, random: &random)
            state.bumped = Array(repeating: 0, count: size * size)
        case .panel:
            let count = 3 + min(state.cleared, 3)
            state.wires = (0..<count).map { _ in tile(random: &random) }
            let letters = Array("ABCDEFGHIJKLMNOPQRSTUVWXYZ")
            let prefix = String((0..<2).map { _ in letters[random.int(below: letters.count)] })
            let serial = prefix + String(random.int(below: 10)) + String(random.int(below: 10))
            state.serial = serial
            state.cutWires = []
            let templates: [PanelRule] = [
                .oddSerialSecond,
                .repeatedColorLast(random.pick(TileColor.allCases)!),
                .symbolFirst(random.pick(Symbol.allCases)!),
                .colorFirst(random.pick(TileColor.allCases)!)
            ]
            state.manual = Array(random.shuffled(templates).prefix(2 + min(state.cleared, 2))) + [.fallbackFirst]
            state.answer = state.manual.compactMap { $0.wire(in: state.wires, serial: serial) }.first
        case .spot:
            state.size = 4 + min(state.cleared / 3, 2)
            let grid = (0..<(state.size * state.size)).map { _ in tile(random: &random) }
            let index = random.int(below: grid.count)
            var other = grid
            if random.chance(0.5) {
                other[index].color = random.pick(TileColor.allCases.filter { $0 != grid[index].color })!
            } else {
                other[index].symbol = random.pick(Symbol.allCases.filter { $0 != grid[index].symbol })!
            }
            state.grids = [grid, other]
            state.answer = index
        }
        state.random = random
    }

    private static func tile(random: inout SeededRandom) -> Tile {
        Tile(color: random.pick(TileColor.allCases)!, symbol: random.pick(Symbol.allCases)!)
    }

    private static func maze(size: Int, random: inout SeededRandom) -> [UInt8] {
        var walls = Array(repeating: UInt8(15), count: size * size)
        var seen = Set([0])
        var stack = [0]
        while let cell = stack.last {
            let options = Direction.allCases.compactMap { direction -> (Direction, Int)? in
                guard let next = direction.neighbor(of: cell, size: size), !seen.contains(next) else { return nil }
                return (direction, next)
            }
            if let (direction, next) = random.pick(options) {
                walls[cell] &= ~direction.wall
                walls[next] &= ~direction.opposite.wall
                seen.insert(next)
                stack.append(next)
            } else {
                stack.removeLast()
            }
        }
        return walls
    }
}
