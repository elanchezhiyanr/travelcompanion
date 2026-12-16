import SwiftData
import SwiftUI

struct TripListView: View {
    @Query(sort: \Trip.startDate, order: .reverse) private var trips: [Trip]
    @Environment(\.modelContext) private var context
    @State private var isCreating = false
    @State private var isShowingSettings = false
    @State private var pendingDelete: Trip?

    var body: some View {
        NavigationStack {
            Group {
                if trips.isEmpty {
                    ContentUnavailableView {
                        Label("No trips yet", systemImage: "airplane.departure")
                    } description: {
                        Text("Start a trip to track card and cash spending in one place.")
                    } actions: {
                        Button("New trip") { isCreating = true }
                            .buttonStyle(.borderedProminent)
                    }
                } else {
                    List {
                        ForEach(trips) { trip in
                            NavigationLink(value: trip.id) {
                                TripRow(trip: trip)
                            }
                            .swipeActions {
                                Button("Delete", role: .destructive) { pendingDelete = trip }
                            }
                        }
                    }
                }
            }
            .navigationTitle("Trips")
            .navigationDestination(for: UUID.self) { id in
                if let trip = trips.first(where: { $0.id == id }) {
                    TripDetailView(trip: trip)
                }
            }
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        isShowingSettings = true
                    } label: {
                        Label("Settings", systemImage: "gearshape")
                    }
                }
                ToolbarItem(placement: .primaryAction) {
                    Button {
                        isCreating = true
                    } label: {
                        Label("New trip", systemImage: "plus")
                    }
                }
            }
            .sheet(isPresented: $isCreating) { TripEditorView(trip: nil) }
            .sheet(isPresented: $isShowingSettings) { SettingsView() }
            .confirmationDialog(
                "Delete \(pendingDelete?.name ?? "trip")?",
                isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                titleVisibility: .visible
            ) {
                Button("Delete trip", role: .destructive) {
                    if let pendingDelete { context.delete(pendingDelete) }
                    pendingDelete = nil
                }
            } message: {
                Text("All expenses, cash top-ups and settlements in this trip will be deleted.")
            }
        }
    }
}

private struct TripRow: View {
    let trip: Trip

    var body: some View {
        let report = trip.report()
        VStack(alignment: .leading, spacing: 4) {
            Text(trip.name).font(.headline)
            HStack {
                Text(Format.dateRange(trip.startDate, trip.endDate))
                Spacer()
                Text(Format.money(report.totalSpend, trip.homeCurrency))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
            }
            .font(.subheadline)
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
        .accessibilityElement(children: .combine)
    }
}
