import SwiftUI

/// Boarding passes linked to a trip, in departure order.
struct TripFlightsSection: View {
    let trip: Trip
    let onImport: (PassImportMethod) -> Void

    private var passes: [BoardingPassRecord] {
        trip.boardingPasses.sorted { $0.sortDate < $1.sortDate }
    }

    var body: some View {
        if passes.isEmpty {
            ContentUnavailableView {
                Label("No flights yet", systemImage: "airplane")
            } description: {
                Text("Scan a boarding pass to keep it with this trip, ready to show at the gate.")
            } actions: {
                Button("Scan boarding pass") { onImport(.camera) }
                    .buttonStyle(.borderedProminent)
            }
            .listRowBackground(Color.clear)
        } else {
            Section {
                ForEach(passes) { record in
                    PassCardView(record: record)
                        .overlay {
                            NavigationLink { PassDetailView(record: record) } label: { EmptyView() }
                                .opacity(0)
                        }
                        .listRowInsets(EdgeInsets(top: 6, leading: 0, bottom: 6, trailing: 0))
                        .listRowBackground(Color.clear)
                }
            }
        }
    }
}
