import PlayCore
import SwiftData
import SwiftUI

@MainActor
enum PlayHubSupport {
    static func currentTripID(in trips: [Trip], now: Date = .now) -> UUID? {
        trips.filter {
            guard $0.startDate <= now,
                  let end = Calendar.current.date(byAdding: .day, value: 1, to: $0.endDate ?? $0.startDate)
            else { return false }
            return now <= end
        }
        .max { $0.startDate < $1.startDate }?.id
    }

    static func sortedProfiles(_ profiles: [PlayerProfile]) -> [PlayerProfile] {
        profiles.sorted {
            if $0.isMe != $1.isMe { return $0.isMe }
            let left = $0.lastPlayedAt ?? .distantPast
            let right = $1.lastPlayedAt ?? .distantPast
            if left != right { return left > right }
            return $0.createdAt < $1.createdAt
        }
    }

    static func slot(for profile: PlayerProfile) -> PlayerSlot {
        PlayerSlot(name: profile.name, profileID: profile.id, deviceID: DeviceIdentity.id)
    }

    static func setup(game: GameID, variant: String, players: [PlayerSlot]) -> GameSetup {
        GameSetup(game: game, variant: variant, players: players, seed: UInt64.random(in: .min ... .max),
                  startingSeat: 0, hostDeviceID: DeviceIdentity.id)
    }

    static func upsertGuests(_ slots: [PlayerSlot], in context: ModelContext) {
        guard let profiles = try? context.fetch(FetchDescriptor<PlayerProfile>()) else { return }
        var byID = Dictionary(uniqueKeysWithValues: profiles.map { ($0.id, $0) })
        for slot in slots where slot.deviceID != DeviceIdentity.id {
            guard let id = slot.profileID, !slot.name.isEmpty else { continue }
            if let existing = byID[id] {
                if !existing.isMe { existing.name = slot.name }
            } else {
                let profile = PlayerProfile(id: id, name: slot.name)
                context.insert(profile)
                byID[id] = profile
            }
        }
    }

    static func streakText(_ streak: Int, opponent: String) -> String {
        switch streak {
        case 2...: "You've won the last \(streak)"
        case ..<(-1): "\(opponent) has won the last \(-streak)"
        case 1: "You won the last match"
        case -1: "\(opponent) won the last match"
        default: "No current streak"
        }
    }

    static func tripScore(_ tripID: UUID?, me: UUID, opponent: PlayerProfile, matches: [MatchSummary]) -> String? {
        guard let tripID, matches.contains(where: { $0.tripID == tripID }) else { return nil }
        let standings = Progression.seriesStandings(tripID: tripID, in: matches)
        return "You \(standings[me, default: 0]) · \(opponent.name) \(standings[opponent.id, default: 0])"
    }
}

struct PlaySeatRow: View {
    let index: Int
    let name: String
    var detail: String? = nil

    var body: some View {
        HStack {
            Circle()
                .fill(PlayTheme.color(Seat(index)))
                .frame(width: 10, height: 10)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                Text(name)
                if let detail {
                    Text(detail).font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

struct PlayStartButton: View {
    let title: String
    let enabled: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title).frame(maxWidth: .infinity)
        }
        .buttonStyle(.borderedProminent)
        .controlSize(.large)
        .disabled(!enabled)
        .padding()
        .background(.bar)
    }
}

struct NearbyFailureView: View {
    let message: String
    let retry: () -> Void

    var body: some View {
        ContentUnavailableView {
            Label("Couldn't connect", systemImage: "antenna.radiowaves.left.and.right.slash")
        } description: {
            Text(message)
        } actions: {
            Button("Try again", action: retry)
                .buttonStyle(.borderedProminent)
        }
    }
}
