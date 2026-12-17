import Foundation

public enum GameID: String, Codable, Sendable, CaseIterable, Identifiable {
    case dropFour, gridOfGrids, hex, boxedIn, codeCrack, seaHunt, ludo, carrom, letterRush, knowMe, doodleGuess, trayHockey, twoHalves

    public var id: String { rawValue }
}

/// How a match is played.
public enum PlayMode: String, Codable, Sendable, CaseIterable {
    /// One phone handed between players. Hidden-information games cover the screen between turns.
    case passAndPlay
    /// One phone flat on the tray table, each player on their own side.
    case table
    /// Each player on their own phone, linked over Wi-Fi or Bluetooth without internet.
    case nearby
    /// Against the computer.
    case solo
}

public struct GameVariant: Codable, Sendable, Hashable, Identifiable {
    public var id: String
    public var name: String
    public var detail: String
    /// Matches of this game needed on this phone before the variant opens. 0 means always open.
    public var unlockAfter: Int

    public init(_ id: String, _ name: String, _ detail: String, unlockAfter: Int = 0) {
        self.id = id
        self.name = name
        self.detail = detail
        self.unlockAfter = unlockAfter
    }
}

public struct GameInfo: Sendable {
    public var id: GameID
    public var name: String
    public var tagline: String
    /// SF Symbol name for the game card.
    public var symbol: String
    public var players: ClosedRange<Int>
    public var modes: [PlayMode]
    /// Players hold information the others must not see (fleets, secret answers, codes, prompts).
    public var hasHiddenInfo: Bool
    public var isRealtime: Bool
    /// The whole table plays as one team.
    public var isCooperative: Bool
    public var variants: [GameVariant]
    /// How to play, one short line per rule.
    public var howTo: [String]

    public var defaultVariant: String { variants.first?.id ?? "classic" }
    public var supportsSolo: Bool { modes.contains(.solo) }

    public func variant(_ id: String) -> GameVariant? { variants.first { $0.id == id } }
}

public extension GameID {
    var info: GameInfo { GameCatalog.info(self) }
}

public enum GameCatalog {
    public static var all: [GameInfo] { GameID.allCases.map(info) }

    public static func info(_ id: GameID) -> GameInfo {
        switch id {
        case .dropFour:
            GameInfo(
                id: id, name: "Drop Four", tagline: "Line up four before they do", symbol: "circle.grid.3x3.fill",
                players: 2...2, modes: [.passAndPlay, .table, .nearby, .solo], hasHiddenInfo: false, isRealtime: false,
                isCooperative: false,
                variants: [
                    GameVariant("classic", "Classic", "Seven columns, six rows"),
                    GameVariant("popOut", "Pop out", "On your turn, drop a disc or pull one of yours from the bottom", unlockAfter: 3),
                    GameVariant("wide", "Wide board", "Nine columns, seven rows", unlockAfter: 6)
                ],
                howTo: [
                    "Take turns dropping a disc into a column.",
                    "Four of your discs in a row, column or diagonal wins.",
                    "A full board with no line is a draw."
                ]
            )
        case .gridOfGrids:
            GameInfo(
                id: id, name: "Grid of Grids", tagline: "Noughts and crosses, nine boards deep", symbol: "square.grid.3x3.square",
                players: 2...2, modes: [.passAndPlay, .table, .nearby, .solo], hasHiddenInfo: false, isRealtime: false,
                isCooperative: false,
                variants: [
                    GameVariant("classic", "Classic", "Win three small boards in a line"),
                    GameVariant("majority", "Most boards", "No lines: whoever wins the most small boards takes it", unlockAfter: 3),
                    GameVariant("reverse", "Reverse", "Three small boards in a line loses", unlockAfter: 6)
                ],
                howTo: [
                    "The square you play in picks the small board your opponent must play next.",
                    "Win a small board with three in a row.",
                    "Sent to a finished board? Play anywhere.",
                    "Three small boards in a line wins the game."
                ]
            )
        case .hex:
            GameInfo(
                id: id, name: "Hex", tagline: "Connect your two sides of the board", symbol: "hexagon.fill",
                players: 2...2, modes: [.passAndPlay, .table, .nearby, .solo], hasHiddenInfo: false, isRealtime: false,
                isCooperative: false,
                variants: [
                    GameVariant("small", "7 × 7", "A quick game"),
                    GameVariant("classic", "11 × 11", "The standard board"),
                    GameVariant("large", "13 × 13", "Long, strategic games", unlockAfter: 5)
                ],
                howTo: [
                    "Take turns placing a stone on any empty cell.",
                    "Join your two coloured edges with an unbroken chain to win.",
                    "Someone always wins: there are no draws.",
                    "After the first stone, the second player may swap colours instead of moving."
                ]
            )
        case .boxedIn:
            GameInfo(
                id: id, name: "Boxed In", tagline: "Close the box, take another turn", symbol: "square.dashed",
                players: 2...4, modes: [.passAndPlay, .nearby, .solo], hasHiddenInfo: false, isRealtime: false,
                isCooperative: false,
                variants: [
                    GameVariant("classic", "5 × 5", "Sixteen boxes"),
                    GameVariant("large", "7 × 7", "Thirty-six boxes", unlockAfter: 3),
                    GameVariant("golden", "Golden boxes", "A few boxes are worth three points", unlockAfter: 6)
                ],
                howTo: [
                    "Take turns drawing a line between two neighbouring dots.",
                    "Close the fourth side of a box to claim it and draw again.",
                    "When every box is closed, most boxes wins."
                ]
            )
        case .codeCrack:
            GameInfo(
                id: id, name: "Code Crack", tagline: "Guess the hidden colour code", symbol: "lock.circle",
                players: 1...4, modes: [.passAndPlay, .nearby, .solo], hasHiddenInfo: true, isRealtime: false,
                isCooperative: false,
                variants: [
                    GameVariant("classic", "Classic", "Four pegs, six colours, ten guesses"),
                    GameVariant("race", "Race", "Everyone cracks the same code; fewest guesses wins", unlockAfter: 2),
                    GameVariant("hard", "Hard", "Five pegs, eight colours, repeats allowed", unlockAfter: 5)
                ],
                howTo: [
                    "One player sets a secret code. The other has ten guesses to crack it.",
                    "A filled dot means right colour, right place. An open dot means right colour, wrong place.",
                    "Swap roles each round. Fewer guesses scores more."
                ]
            )
        case .seaHunt:
            GameInfo(
                id: id, name: "Sea Hunt", tagline: "Find their hidden fleet first", symbol: "scope",
                players: 2...2, modes: [.passAndPlay, .nearby, .solo], hasHiddenInfo: true, isRealtime: false,
                isCooperative: false,
                variants: [
                    GameVariant("classic", "Classic", "10 × 10 sea, five ships"),
                    GameVariant("quick", "Quick", "8 × 8 sea, four ships"),
                    GameVariant("salvo", "Salvo", "One shot for every ship you still have afloat", unlockAfter: 3),
                    GameVariant("sonar", "Sonar", "Once per game, ping a 3 × 3 area to count ship parts", unlockAfter: 6)
                ],
                howTo: [
                    "Place your ships where your opponent can't see them.",
                    "Take turns calling a square. You hear hit, miss or sunk.",
                    "Sink every ship to win."
                ]
            )
        case .ludo:
            GameInfo(
                id: id, name: "Ludo", tagline: "Race your four tokens home", symbol: "dice.fill",
                players: 2...4, modes: [.passAndPlay, .table, .nearby, .solo], hasHiddenInfo: false, isRealtime: false,
                isCooperative: false,
                variants: [
                    GameVariant("classic", "Classic", "Four tokens each, roll a six to leave the yard"),
                    GameVariant("quick", "Quick", "Two tokens each, a 1 or a 6 leaves the yard"),
                    GameVariant("teams", "Teams", "Four players, opposite colours share a win", unlockAfter: 4)
                ],
                howTo: [
                    "Roll a six to move a token out of your yard.",
                    "Land on an opponent to send them home. Star squares are safe.",
                    "A six gives another roll. Three sixes in a row ends your turn.",
                    "Get every token to the centre to win."
                ]
            )
        case .carrom:
            GameInfo(
                id: id, name: "Carrom", tagline: "Flick the striker, pocket your coins", symbol: "circle.circle",
                players: 2...4, modes: [.passAndPlay, .table, .nearby, .solo], hasHiddenInfo: false, isRealtime: false,
                isCooperative: false,
                variants: [
                    GameVariant("classic", "Classic", "Pocket your nine coins and cover the queen"),
                    GameVariant("points", "Points", "Every coin scores: black 5, white 10, queen 25", unlockAfter: 3)
                ],
                howTo: [
                    "Place the striker on your baseline, aim, and pull back to shoot.",
                    "Pocket one of your coins to shoot again.",
                    "Pocket the striker and you lose a coin back to the centre.",
                    "The queen counts only if you pocket one of your coins right after it."
                ]
            )
        case .letterRush:
            GameInfo(
                id: id, name: "Letter Rush", tagline: "Find more words before time runs out", symbol: "textformat.abc",
                players: 1...8, modes: [.passAndPlay, .nearby, .solo], hasHiddenInfo: true, isRealtime: false,
                isCooperative: false,
                variants: [
                    GameVariant("classic", "Classic", "4 × 4 letters, two minutes"),
                    GameVariant("blitz", "Blitz", "4 × 4 letters, one minute"),
                    GameVariant("large", "Large", "5 × 5 letters, three minutes", unlockAfter: 3)
                ],
                howTo: [
                    "Everyone gets the same letters.",
                    "Drag through touching letters to make words of three letters or more.",
                    "Longer words score more. Words someone else also found score nothing."
                ]
            )
        case .knowMe:
            GameInfo(
                id: id, name: "Know Me", tagline: "How well do you really know each other", symbol: "heart.text.square",
                players: 2...8, modes: [.passAndPlay, .nearby], hasHiddenInfo: true, isRealtime: false,
                isCooperative: false,
                variants: [
                    GameVariant("thisOrThat", "This or that", "Quick picks between two options"),
                    GameVariant("habits", "Habits", "Travel, food and everyday quirks"),
                    GameVariant("deep", "Deeper", "Memories, dreams and opinions", unlockAfter: 4),
                    GameVariant("ours", "Our questions", "Questions you wrote yourselves")
                ],
                howTo: [
                    "Each round one player is in the spotlight and answers privately.",
                    "Everyone else guesses what they picked.",
                    "Each right guess scores a point for the guesser and the spotlight player."
                ]
            )
        case .doodleGuess:
            GameInfo(
                id: id, name: "Doodle Guess", tagline: "Draw it, then guess it", symbol: "scribble.variable",
                players: 2...8, modes: [.passAndPlay, .nearby], hasHiddenInfo: true, isRealtime: false,
                isCooperative: false,
                variants: [
                    GameVariant("classic", "Classic", "Sixty seconds to draw"),
                    GameVariant("quick", "Quick sketch", "Thirty seconds to draw", unlockAfter: 3),
                    GameVariant("oneLine", "One line", "Draw without lifting your finger", unlockAfter: 6)
                ],
                howTo: [
                    "The artist sees a secret word and draws it. No letters or numbers.",
                    "Everyone else guesses. Faster guesses score more, for the guesser and the artist.",
                    "Everyone takes a turn drawing."
                ]
            )
        case .trayHockey:
            GameInfo(
                id: id, name: "Tray Hockey", tagline: "Fast table hockey on a tray table", symbol: "hockey.puck.fill",
                players: 2...2, modes: [.table, .nearby, .solo], hasHiddenInfo: false, isRealtime: true,
                isCooperative: false,
                variants: [
                    GameVariant("classic", "Classic", "First to seven goals"),
                    GameVariant("twoPucks", "Two pucks", "Two pucks at once", unlockAfter: 3),
                    GameVariant("narrow", "Narrow goals", "Smaller goals, longer rallies", unlockAfter: 6)
                ],
                howTo: [
                    "Drag your mallet on your half of the rink.",
                    "Hit the puck into the other goal.",
                    "First to seven wins."
                ]
            )
        case .twoHalves:
            GameInfo(
                id: id, name: "Two Halves", tagline: "Each of you sees half. Talk it through.", symbol: "person.2.circle",
                players: 2...2, modes: [.nearby, .table], hasHiddenInfo: true, isRealtime: false,
                isCooperative: true,
                variants: [
                    GameVariant("maze", "Guide", "One sees the maze, the other walks it"),
                    GameVariant("panel", "Panel", "One reads the manual, the other works the panel", unlockAfter: 2),
                    GameVariant("spot", "Spot it", "Find the one tile your boards don't share", unlockAfter: 4)
                ],
                howTo: [
                    "You are one team. Each of you sees something the other can't.",
                    "Describe what you see out loud. Don't show your screen.",
                    "Clear a puzzle to reach the next, harder one. Three mistakes ends the run."
                ]
            )
        }
    }
}
