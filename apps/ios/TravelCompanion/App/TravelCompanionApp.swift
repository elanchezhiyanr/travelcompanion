import SwiftData
import SwiftUI

@main
struct TravelCompanionApp: App {
    var body: some Scene {
        WindowGroup {
            RootView()
        }
        .modelContainer(for: [
            Trip.self, Participant.self, Expense.self, CashTopUpRecord.self, Settlement.self, BoardingPassRecord.self,
            PlayerProfile.self, MatchRecord.self, SavedGame.self
        ])
    }
}

enum AppSettings {
    static let defaultHomeCurrencyKey = "defaultHomeCurrency"
    static let myNameKey = "myName"
    static let fallbackHomeCurrency = "INR"
}
