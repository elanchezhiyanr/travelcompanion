# Travel Companion

Native iOS travel app — an expense tracker that prices cash at your ATM rate, and a boarding pass scanner — plus its landing page. Turborepo + Bun workspaces.

| Path | What |
| --- | --- |
| `apps/ios` | SwiftUI app (iOS 18+, SwiftData). Xcode project is generated from `project.yml` with XcodeGen. |
| `apps/ios/Packages/TravelCore` | Pure Swift engine: FIFO cash conversion, splits, balances, settle-up, IATA boarding pass (BCBP) decoding, Wallet pass import. Unit tested. |
| `apps/landing-page` | Astro + Tailwind marketing site, with a page per feature under `/features/`. |
| `apps/api` | Bun service that signs Apple Wallet boarding passes. Stateless. See its README for certificates. |
| `docs/PRD.md` | Product requirements. |
| `docs/ROADMAP.md` | What's done, left and later. |
| `docs/test-scenarios.md` | End-to-end scenarios for testing. |

## Getting started

```sh
bun install
bun run ios:open          # generates TravelCompanion.xcodeproj and opens it in Xcode
bun run --cwd apps/ios test   # TravelCore unit tests (swift test)
bun run dev --filter=landing-page
```

Requires Xcode 16+ and `brew install xcodegen`. The `.xcodeproj` is generated and git-ignored; edit `apps/ios/project.yml` instead.
