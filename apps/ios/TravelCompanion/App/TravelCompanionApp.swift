import SwiftData
import SwiftUI

@main
struct TravelCompanionApp: App {
    var body: some Scene {
        WindowGroup {
            TripListView()
        }
        .modelContainer(for: [Trip.self, Participant.self, Expense.self, CashTopUpRecord.self, Settlement.self])
    }
}

enum AppSettings {
    static let defaultHomeCurrencyKey = "defaultHomeCurrency"
    static let myNameKey = "myName"
    static let fallbackHomeCurrency = "INR"
}
