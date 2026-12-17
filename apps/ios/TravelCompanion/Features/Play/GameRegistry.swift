import PlayCore
import SwiftUI

/// Maps a game to its screen. Each screen owns its `GameSession`.
enum GameRegistry {
    @MainActor @ViewBuilder
    static func screen(for launch: GameLaunch) -> some View {
        switch launch.setup.game {
        case .dropFour: DropFourScreen(launch: launch)
        case .gridOfGrids: GridOfGridsScreen(launch: launch)
        case .hex: HexScreen(launch: launch)
        case .boxedIn: BoxedInScreen(launch: launch)
        case .codeCrack: CodeCrackScreen(launch: launch)
        case .seaHunt: SeaHuntScreen(launch: launch)
        case .ludo: LudoScreen(launch: launch)
        case .carrom: CarromScreen(launch: launch)
        case .letterRush: LetterRushScreen(launch: launch)
        case .knowMe: KnowMeScreen(launch: launch)
        case .doodleGuess: DoodleGuessScreen(launch: launch)
        case .trayHockey: TrayHockeyScreen(launch: launch)
        case .twoHalves: TwoHalvesScreen(launch: launch)
        }
    }
}

/// Shown by a game screen that is not built yet.
struct NotBuiltYetView: View {
    let game: GameID
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ContentUnavailableView(game.info.name, systemImage: game.info.symbol, description: Text("This game is on its way."))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Close") { dismiss() }
                    }
                }
        }
    }
}
