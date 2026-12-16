# Travel Companion

Native iOS travel expense tracker, plus its landing page. Turborepo + Bun workspaces.

| Path | What |
| --- | --- |
| `apps/ios` | SwiftUI app (iOS 18+, SwiftData). Xcode project is generated from `project.yml` with XcodeGen. |
| `apps/ios/Packages/TravelCore` | Pure Swift calculation engine: FIFO cash conversion, splits, balances, settle-up. Unit tested. |
| `apps/landing-page` | Astro + Tailwind marketing site. |
| `docs/PRD.md` | Product requirements. |

## Getting started

```sh
bun install
bun run ios:open          # generates TravelCompanion.xcodeproj and opens it in Xcode
bun run --cwd apps/ios test   # TravelCore unit tests (swift test)
bun run dev --filter=landing-page
```

Requires Xcode 16+ and `brew install xcodegen`. The `.xcodeproj` is generated and git-ignored; edit `apps/ios/project.yml` instead.
