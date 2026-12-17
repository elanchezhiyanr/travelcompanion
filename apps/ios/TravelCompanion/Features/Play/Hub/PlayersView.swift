import SwiftData
import SwiftUI

struct PlayersView: View {
    @Environment(\.modelContext) private var context
    @AppStorage(AppSettings.myNameKey) private var myName = "Me"
    @Query private var profiles: [PlayerProfile]
    @State private var editing: PlayerProfile?
    @State private var pendingDelete: PlayerProfile?
    @State private var showingEditor = false
    @State private var showingDelete = false
    @State private var name = ""

    private var trimmedName: String { name.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        List(PlayHubSupport.sortedProfiles(profiles)) { profile in
            Button {
                edit(profile)
            } label: {
                VStack(alignment: .leading, spacing: 2) {
                    Text(profile.name).foregroundStyle(.primary)
                    if profile.isMe { Text("You").font(.footnote).foregroundStyle(.secondary) }
                }
            }
            .swipeActions(allowsFullSwipe: false) {
                if !profile.isMe {
                    Button("Delete", role: .destructive) {
                        pendingDelete = profile
                        showingDelete = true
                    }
                }
            }
        }
        .navigationTitle("Players")
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button {
                    edit(nil)
                } label: {
                    Label("New player", systemImage: "plus")
                }
            }
        }
        .alert(editing == nil ? "New player" : "Rename player", isPresented: $showingEditor) {
            TextField("Name", text: $name)
            Button(editing == nil ? "Add" : "Save", action: saveName)
                .disabled(trimmedName.isEmpty)
            Button("Cancel", role: .cancel) {}
        }
        .alert("Delete \(pendingDelete?.name ?? "player")?", isPresented: $showingDelete) {
            Button("Delete", role: .destructive) {
                if let pendingDelete { context.delete(pendingDelete) }
                pendingDelete = nil
            }
            Button("Cancel", role: .cancel) { pendingDelete = nil }
        } message: {
            Text("Their match history stays.")
        }
    }

    private func edit(_ profile: PlayerProfile?) {
        editing = profile
        name = profile?.name ?? ""
        showingEditor = true
    }

    private func saveName() {
        guard !trimmedName.isEmpty else { return }
        if let editing {
            editing.name = trimmedName
            if editing.isMe { myName = trimmedName }
        } else {
            context.insert(PlayerProfile(name: trimmedName))
        }
    }
}
