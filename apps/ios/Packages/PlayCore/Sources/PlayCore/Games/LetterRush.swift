import Foundation

public enum LetterRush: GameRules {
    public static let game = GameID.letterRush

    public struct State: Codable, Sendable, Equatable {
        public var size: Int
        public var seconds: Int
        public var tiles: [String]
        public var order: [Seat]
        public var words: [[String]]
        public var submissionCounts: [Int?]
        public var outcome: GameOutcome?
        var random: SeededRandom
    }

    public enum Intent: Codable, Sendable, Equatable {
        case submit(words: [String])
    }

    private static let dice = [
        "AAEIRT", "ACEMOR", "ADEINW", "AEIOST", "AFFKOU", "AHILNS", "ALMPRU", "BDELOY",
        "BCIOTU", "CEEHTV", "CDGIRE", "DEGNSY", "EEHLPS", "EINRTZ", "GIOUVW", "HJMNX?",
        "AABENT", "ADELLY", "AFINOS", "CEHOPT", "DEIRST", "EGILRU", "EIMNTW", "GINOTY", "AEOPSU"
    ]

    public static func start(_ setup: GameSetup) -> State {
        let size = setup.variant == "large" ? 5 : 4
        let seconds = switch setup.variant {
        case "large": 180
        case "blitz": 60
        default: 120
        }
        var random = SeededRandom(seed: setup.seed)
        let rolls = dice.prefix(size * size).map { die in
            let face = Array(die)[random.int(below: 6)]
            return face == "?" ? "Qu" : String(face)
        }
        let tiles = random.shuffled(rolls)
        let order = setup.seats.map { Seat(($0.index + setup.startingSeat.index) % setup.seatCount) }
        return State(
            size: size, seconds: seconds, tiles: tiles, order: order,
            words: Array(repeating: [], count: setup.seatCount),
            submissionCounts: Array(repeating: nil, count: setup.seatCount), random: random
        )
    }

    public static func status(of state: State) -> GameStatus {
        if let outcome = state.outcome { return .finished(outcome) }
        return .waiting(for: Set(state.order.filter { state.submissionCounts[$0.index] == nil }))
    }

    public static func apply(_ intent: Intent, by seat: Seat, to state: inout State) throws(RuleError) {
        guard status(of: state).canAct(seat) else { throw .notYourTurn }
        let accepted: [String]
        switch intent {
        case .submit(let words):
            accepted = Set(words.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).uppercased() })
                .filter { canTrace($0, on: state) }.sorted()
        }
        state.words[seat.index] = accepted
        state.submissionCounts[seat.index] = accepted.count
        guard state.submissionCounts.allSatisfy({ $0 != nil }) else { return }
        let shared = sharedWords(in: state)
        let scores = state.words.map { words in
            words.filter { !shared.contains($0) }.reduce(0) { $0 + points(for: $1) }
        }
        state.outcome = scores.count == 1
            ? GameOutcome(ranking: [[0]], scores: scores, detail: "\(accepted.count) words")
            : .ranked(byScores: scores, detail: "Most points")
    }

    public static func redacted(_ state: State, for viewer: Seat?) -> State {
        guard state.outcome == nil else { return state }
        var visible = state
        for index in state.words.indices where index != viewer?.index {
            visible.words[index] = []
        }
        return visible
    }

    public static func points(for word: String) -> Int {
        switch word.count {
        case 3...4: 1
        case 5: 2
        case 6: 3
        case 7: 5
        case 8...: 11
        default: 0
        }
    }

    public static func sharedWords(in state: State) -> Set<String> {
        var seen: Set<String> = []
        var shared: Set<String> = []
        for words in state.words {
            for word in words where !seen.insert(word).inserted { shared.insert(word) }
        }
        return shared
    }

    public static func touches(_ first: Int, _ second: Int, size: Int) -> Bool {
        first != second && abs(first / size - second / size) <= 1 && abs(first % size - second % size) <= 1
    }

    public static func canTrace(_ word: String, on state: State) -> Bool {
        guard word.count >= 3, word.count <= state.tiles.count + 1 else { return false }
        let letters = Array(word.uppercased().utf8)
        guard letters.allSatisfy({ (65...90).contains($0) }) else { return false }
        let faces = state.tiles.map { Array($0.uppercased().utf8) }

        func trace(_ cell: Int, offset: Int, visited: UInt32) -> Bool {
            let bit = UInt32(1) << cell
            guard visited & bit == 0, letters.dropFirst(offset).starts(with: faces[cell]) else { return false }
            let next = offset + faces[cell].count
            if next == letters.count { return true }
            return faces.indices.contains { neighbor in
                touches(cell, neighbor, size: state.size) && trace(neighbor, offset: next, visited: visited | bit)
            }
        }
        return faces.indices.contains { trace($0, offset: 0, visited: 0) }
    }

    public static func aiIntent(for seat: Seat, in state: State, level: AILevel, random: inout SeededRandom) -> Intent? {
        guard canAct(seat, in: state) else { return nil }
        let vocabulary = [
            "AIR", "ANT", "ART", "ATE", "BAG", "BAT", "BEAN", "BEAR", "BED", "BEE", "BEND", "BIRD", "BOAT",
            "BOOK", "BUN", "BUS", "CAKE", "CAR", "CARD", "CAT", "CHAT", "COAT", "COLD", "COW", "CUP", "DATE",
            "DEAR", "DOG", "DOOR", "DOT", "DUST", "EAR", "EAST", "EAT", "EGG", "END", "FAN", "FAR", "FEET",
            "FISH", "FOG", "FOOD", "FOX", "FROG", "FUN", "GAME", "GATE", "GOAT", "HAND", "HAT", "HAY", "HEAT",
            "HEN", "HILL", "HOME", "HORN", "HOT", "ICE", "INK", "JAM", "JAR", "JET", "KEY", "KITE", "LAKE",
            "LAND", "LATE", "LEAF", "LEG", "LID", "LION", "LOG", "LOST", "MAP", "MAT", "MEAL", "MOON", "MUD",
            "NET", "NEST", "NOSE", "NOTE", "OAR", "OAT", "OWL", "PAN", "PATH", "PEAR", "PEN", "PICK", "PIE",
            "PIG", "PIN", "PLANE", "PLAY", "POT", "RAIN", "RATE", "READ", "RED", "RICE", "RING", "ROAD", "ROPE",
            "ROSE", "ROW", "RUN", "SAIL", "SALT", "SAND", "SEA", "SEAT", "SEED", "SHIP", "SHOE", "SKY", "SOAP",
            "SOIL", "SONG", "STAR", "STEM", "STONE", "SUN", "TAIL", "TAPE", "TEA", "TENT", "TIDE", "TIME", "TOE",
            "TOP", "TOY", "TRAIN", "TREE", "TRIP", "VAN", "VASE", "WALL", "WARM", "WAVE", "WIND", "WING", "WOOD"
        ]
        let limit = switch level {
        case .easy: 35
        case .medium: 80
        case .hard: vocabulary.count
        }
        return .submit(words: random.shuffled(vocabulary).prefix(limit).filter { canTrace($0, on: state) })
    }
}
