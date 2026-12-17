import SwiftUI

struct RootView: View {
    enum Tab: Hashable { case trips, passes }

    @SceneStorage("selectedTab") private var selection: Tab = .trips

    var body: some View {
        TabView(selection: $selection) {
            TripListView()
                .tabItem { Label("Trips", systemImage: "suitcase.fill") }
                .tag(Tab.trips)
            PassListView()
                .tabItem { Label("Passes", systemImage: "ticket.fill") }
                .tag(Tab.passes)
        }
    }
}

extension RootView.Tab: RawRepresentable {
    init?(rawValue: String) {
        switch rawValue {
        case "trips": self = .trips
        case "passes": self = .passes
        default: return nil
        }
    }

    var rawValue: String { self == .trips ? "trips" : "passes" }
}
