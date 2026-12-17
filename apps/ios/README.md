# Travel Companion — iOS

```sh
xcodegen generate            # creates TravelCompanion.xcodeproj from project.yml
open TravelCompanion.xcodeproj
swift test --package-path Packages/TravelCore
```

- `TravelCompanion/Models` — SwiftData models (`Models.swift`, `BoardingPassRecord.swift`) and the mapping to TravelCore inputs (`TripLedger.swift`).
- `TravelCompanion/Features` — Trips, Expenses, Cash (top-ups), Balances (settle-up), Passes (scan, import, detail, show at gate), Settings.
- `Packages/TravelCore` — engine. `TripCalculator.report(_:)` for expenses; `BCBPParser.parse(_:)` for boarding passes; `PKPassReader` for Wallet passes.

Set your development team in Xcode (Signing & Capabilities) before running on a device. Camera scanning needs a physical device; the simulator can use the photo, file and paste imports.

## Typecheck without building

```sh
SDK=$(xcrun --sdk iphonesimulator --show-sdk-path); T=arm64-apple-ios18.0-simulator; OUT=$(mktemp -d)
xcrun swiftc -emit-module -emit-module-path $OUT/TravelCore.swiftmodule -module-name TravelCore -parse-as-library \
  -sdk $SDK -target $T -swift-version 6 $(find Packages/TravelCore/Sources -name '*.swift')
xcrun swiftc -typecheck -sdk $SDK -target $T -swift-version 6 -I $OUT -module-name TravelCompanion \
  $(find TravelCompanion -name '*.swift')
```
