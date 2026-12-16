# Travel Companion — iOS

```sh
xcodegen generate            # creates TravelCompanion.xcodeproj from project.yml
open TravelCompanion.xcodeproj
swift test --package-path Packages/TravelCore
```

- `TravelCompanion/Models` — SwiftData models and the mapping to TravelCore inputs (`TripLedger.swift`).
- `TravelCompanion/Features` — Trips, Expenses, Cash (top-ups), Balances (settle-up), Settings.
- `Packages/TravelCore` — calculation engine. `TripCalculator.report(_:)` is the single entry point the app uses.

Set your development team in Xcode (Signing & Capabilities) before running on a device.
