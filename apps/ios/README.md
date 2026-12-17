# Travel Companion — iOS

```sh
xcodegen generate            # creates TravelCompanion.xcodeproj from project.yml
open TravelCompanion.xcodeproj
swift test --package-path Packages/TravelCore
swift test --package-path Packages/PlayCore
```

- `TravelCompanion/Models` — SwiftData models (`Models.swift`, `BoardingPassRecord.swift`) and the mapping to TravelCore inputs (`TripLedger.swift`).
- `TravelCompanion/Features` — Trips, Expenses, Cash (top-ups), Balances (settle-up), Passes (scan, import, detail, show at gate), Settings.
- `TravelCompanion/Features/Play` — games: hub, `Session` (GameSession, NearbyLink), `Kit` (scaffold, theme), `Games` (one screen per game).
- `Packages/PlayCore` — game rules, computer players, progression and the nearby wire format.
- `Packages/TravelCore` — engine. `TripCalculator.report(_:)` for expenses; `BCBPParser.parse(_:)` for boarding passes; `PKPassReader` for Wallet passes.

## Run on your iPhone

1. `cp Config/Local.xcconfig.example Config/Local.xcconfig` and set `DEVELOPMENT_TEAM` to your team ID. It survives `xcodegen generate` and isn't committed.
2. `xcodegen generate`, open the project, connect the phone and pick it as the run destination.
3. First time only: turn on Developer Mode on the phone (Settings › Privacy & Security › Developer Mode) and restart it.
4. Run. The phone needs iOS 18 or later.

With a free Apple ID, trust your developer profile under Settings › General › VPN & Device Management, and reinstall every 7 days. If Xcode says the bundle ID isn't available to your team, set your own `PRODUCT_BUNDLE_IDENTIFIER` in `Local.xcconfig`. Camera scanning needs a physical device; the simulator can use the photo, file and paste imports.

## Typecheck without building

```sh
SDK=$(xcrun --sdk iphonesimulator --show-sdk-path); T=arm64-apple-ios18.0-simulator; OUT=$(mktemp -d)
xcrun swiftc -emit-module -emit-module-path $OUT/TravelCore.swiftmodule -module-name TravelCore -parse-as-library \
  -sdk $SDK -target $T -swift-version 6 $(find Packages/TravelCore/Sources -name '*.swift')
xcrun swiftc -emit-module -emit-module-path $OUT/PlayCore.swiftmodule -module-name PlayCore -parse-as-library \
  -sdk $SDK -target $T -swift-version 6 $(find Packages/PlayCore/Sources -name '*.swift')
xcrun swiftc -typecheck -sdk $SDK -target $T -swift-version 6 -I $OUT -module-name TravelCompanion \
  $(find TravelCompanion -name '*.swift')
```

Nearby games need two physical devices (the simulator can't use peer-to-peer Wi-Fi with a phone). iOS asks for Local Network access the first time a room is opened or joined.
