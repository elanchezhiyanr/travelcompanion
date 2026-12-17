import SwiftUI

struct RootView: View {
    enum Tab: Hashable { case trips, passes, play }

    @SceneStorage("selectedTab") private var selection: Tab = .trips

    var body: some View {
        TabView(selection: $selection) {
            TripListView()
                .tabItem { Label("Trips", systemImage: "suitcase.fill") }
                .tag(Tab.trips)
            PassListView()
                .tabItem { Label("Passes", systemImage: "ticket.fill") }
                .tag(Tab.passes)
            PlayHubView()
                .tabItem { Label("Play", systemImage: "gamecontroller.fill") }
                .tag(Tab.play)
        }
    }
}

extension RootView.Tab: RawRepresentable {
    init?(rawValue: String) {
        switch rawValue {
        case "trips": self = .trips
        case "passes": self = .passes
        case "play": self = .play
        default: return nil
        }
    }

    var rawValue: String {
        switch self {
        case .trips: "trips"
        case .passes: "passes"
        case .play: "play"
        }
    }
}
