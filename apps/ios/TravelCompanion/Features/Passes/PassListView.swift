import SwiftData
import SwiftUI

struct PassListView: View {
    @Query(sort: \BoardingPassRecord.createdAt, order: .reverse) private var records: [BoardingPassRecord]
    @Environment(\.modelContext) private var context
    @State private var importMethod: PassImportMethod?
    @State private var path: [UUID] = []
    @State private var pendingDelete: BoardingPassRecord?

    private var upcoming: [BoardingPassRecord] {
        records.filter { $0.isUpcoming() }.sorted { $0.sortDate < $1.sortDate }
    }

    private var past: [BoardingPassRecord] {
        records.filter { !$0.isUpcoming() }.sorted { $0.sortDate > $1.sortDate }
    }

    var body: some View {
        NavigationStack(path: $path) {
            Group {
                if records.isEmpty {
                    ContentUnavailableView {
                        Label("No boarding passes", systemImage: "ticket")
                    } description: {
                        Text("Scan the barcode on a paper or phone boarding pass, or import a screenshot, PDF or Wallet pass. Everything is read on your iPhone.")
                    } actions: {
                        Button("Scan boarding pass") { importMethod = .camera }
                            .buttonStyle(.borderedProminent)
                        Menu("Import instead") {
                            PassImportMenuItems { importMethod = $0 }
                        }
                    }
                } else {
                    List {
                        if !upcoming.isEmpty {
                            Section("Upcoming") { rows(upcoming) }
                        }
                        if !past.isEmpty {
                            Section("Past") { rows(past) }
                        }
                    }
                    .listStyle(.plain)
                }
            }
            .navigationTitle("Boarding passes")
            .navigationDestination(for: UUID.self) { id in
                if let record = records.first(where: { $0.id == id }) {
                    PassDetailView(record: record)
                }
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        PassImportMenuItems { importMethod = $0 }
                    } label: {
                        Label("Add boarding pass", systemImage: "plus")
                    } primaryAction: {
                        importMethod = .camera
                    }
                }
            }
            .passImporter(method: $importMethod) { added in
                if added.count == 1, let first = added.first { path = [first.id] }
            }
            .confirmationDialog(
                "Delete this boarding pass?",
                isPresented: Binding(get: { pendingDelete != nil }, set: { if !$0 { pendingDelete = nil } }),
                titleVisibility: .visible
            ) {
                Button("Delete", role: .destructive) {
                    if let pendingDelete { context.delete(pendingDelete) }
                    pendingDelete = nil
                }
            }
        }
    }

    private func rows(_ items: [BoardingPassRecord]) -> some View {
        ForEach(items) { record in
            PassCardView(record: record)
                .overlay { NavigationLink(value: record.id) { EmptyView() }.opacity(0) }
                .listRowSeparator(.hidden)
                .listRowInsets(EdgeInsets(top: 6, leading: 16, bottom: 6, trailing: 16))
                .swipeActions {
                    Button("Delete", role: .destructive) { pendingDelete = record }
                }
        }
    }
}
