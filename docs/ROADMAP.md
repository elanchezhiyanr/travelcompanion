# Roadmap

Last updated: 2026-12-17 (Games)

The single tracker for what is built, what is left and what comes later. Statuses: Done, Partly, Not done, Owner, Decision, Later.

## 1. Expense tracker (PRD §5.1–5.7)

| ID | Item | Status | Left to do |
| --- | --- | --- | --- |
| EX-1 | Trips, participants, home and local currencies | Done | — |
| EX-2 | Card expenses in home currency | Done | — |
| EX-3 | Cash top-ups with effective rate | Done | — |
| EX-4 | FIFO cash conversion, drift-free rounding, estimated/manual rates | Done | — |
| EX-5 | Splits: equal, exact, shares, percent | Done | — |
| EX-6 | Balances, settle-up suggestions, settlements | Done | — |
| EX-7 | CSV export | Later | M2 |
| EX-8 | Category totals and charts | Later | M2 |

## 2. Boarding passes (PRD §5.8)

| ID | Item | Status | Left to do |
| --- | --- | --- | --- |
| BP-1 | Camera scanning, batch mode | Done | Physical-device check (owner) |
| BP-2 | Import from Photos | Done | — |
| BP-3 | Import PDF, image, Wallet `.pkpass` | Done | — |
| BP-4 | Paste text or image | Done | — |
| BP-5 | Add from Passes tab or from a trip | Done | — |
| BP-6 | Reject non-BCBP, skip duplicates | Done | — |
| BP-7 | Full BCBP decoding, up to 4 legs | Done | — |
| BP-8 | Flight year inference | Done | — |
| BP-9 | Offline airline and airport names | Partly | Bundled table covers major carriers and airports only; consider a full IATA dataset |
| BP-10 | SSSS selectee badge | Done | — |
| BP-11 | Passes list, upcoming and past | Done | — |
| BP-12 | Pass detail with all sections | Done | — |
| BP-13 | Show at gate, max brightness, no auto-lock | Done | Gate-reader check with a real scanner (owner) |
| BP-14 | Barcode regenerated from original text | Done | Data Matrix shown as PDF417 |
| BP-15 | User-entered times, gate, terminal, group, countdown | Done | — |
| BP-16 | Copy and share | Done | — |
| BP-17 | Delete; trip delete unlinks passes | Done | — |
| BP-18 | On-device only | Done | — |
| BP-19 | Home Screen widget and Live Activity for the next flight | Later | M2; needs a widget extension target |
| BP-20 | Boarding reminder notifications | Later | M2 |
| BP-21 | Live flight status and gate changes | Decision | Needs flight-data provider and backend (PRD §11) |
| BP-22 | Add to Apple Wallet (PRD WL-1 to WL-6): `.pkpass` passthrough, signing for scanned passes, all error states | Done | Needs certificate and hosting (BP-24, BP-25) before it works for scanned passes |
| BP-24 | Pass Type ID certificate and WWDR certificate for the signing service | Owner | Create in Apple Developer account; see `apps/api/README.md` |
| BP-25 | Host the signing service over HTTPS and set `WALLET_SIGNING_URL` | Owner | Pick a host (PRD §11) |
| BP-26 | App Attest instead of a shared client key | Later | Stops other apps calling the signing service |
| BP-27 | Remove the Wallet copy when a pass is deleted | Later | Needs the pass-type-identifiers entitlement |
| BP-28 | Final Wallet pass icon and logo artwork | Not done | `apps/api/assets` has placeholders |
| BP-29 | Shared rate-limit store if the service runs on more than one instance | Later | In-memory today |
| BP-23 | Open `.pkpass` / PDF shared from Mail or Files into the app | Later | Document types + share extension |

## 3. Games (PRD §5.9)

| ID | Item | Status | Left to do |
| --- | --- | --- | --- |
| PG-1 | PlayCore engine: rules contract, seeded randomness, catalog, wire format | Done | — |
| PG-2 | Drop Four, Grid of Grids, Hex (with computer players) | Done | Device play check |
| PG-3 | Boxed In, Code Crack, Sea Hunt | Done | Device play check |
| PG-4 | Ludo, Carrom (physics, shot replay) | Done | Device play check; Carrom computer shot time on an older iPhone |
| PG-5 | Letter Rush, Know Me (300 questions, own questions), Doodle Guess (510 prompts, keepsake) | Done | Device play check |
| PG-6 | Tray Hockey (realtime), Two Halves (endless co-op puzzles) | Done | Two-finger table play and frame rate on device |
| PG-7 | Modes: one phone with handoff cover, tray table, against the phone | Done | — |
| PG-8 | Nearby play: rooms with code, encrypted, host-authoritative, redacted snapshots, rejoin; seed kept on the host | Partly | Two-device and airplane-mode test (owner) |
| PG-9 | Profiles, match history, rivalry, flight series, variant unlocks, Continue | Done | — |
| PG-10 | Release size settings (`-Osize`, strip, dead code, thin LTO) | Done | Release build is 3.6 MB uncompressed; check App Store size after the first archive |
| PG-11 | Know Me computer player is random; Doodle Guess has no computer artist | Later | Both games need people (no solo mode), so not user-visible |
| PG-12 | QR link when Wi-Fi and Bluetooth are both off | Later | PRD §11 open question |
| PG-13 | Games landing page | Done | — |

## 4. Landing page (PRD §8)

| ID | Item | Status | Left to do |
| --- | --- | --- | --- |
| LP-1 | Home, privacy, contact | Done | — |
| LP-2 | Features section and navigation item | Done | — |
| LP-3 | Features index page | Done | — |
| LP-4 | Expense tracker feature page | Done | — |
| LP-5 | Boarding passes feature page | Done | — |
| LP-6 | Real app screenshots and App Store link | Not done | After first TestFlight build |
| LP-7 | Games feature page and home copy | Done | — |

## 5. Platform

| ID | Item | Status | Left to do |
| --- | --- | --- | --- |
| PL-1 | App icon artwork | Not done | Owner to provide |
| PL-2 | Final app name and bundle ID | Owner | Working name "Travel Companion", `one.niral.travelcompanion` |
| PL-3 | iCloud sync and shared trips | Later | M3 |

## 6. PRD sync

| Date | Change |
| --- | --- |
| 2026-12-17 | Added §5.9 Games (GM-1 to GM-11), goal 6–7, online multiplayer as a non-goal, PlayCore in §6 and §9, `/features/games/` in §8, milestone M1.2, open question on QR linking. Approved by owner request. |
| 2026-12-17 | Added Add to Apple Wallet (WL-1 to WL-6) and the `apps/api` signing service; removed Wallet from non-goals; new open questions on hosting and App Attest. Approved by owner request. |
| 2026-12-17 | Added §5.8 Boarding passes, landing page features pages (§8), milestones M1.1–M3, open questions on flight status and Wallet. Approved by owner request. |

## Done log

- 2026-12-17 — Device build fixed (Wallet sheet concurrency error), signing via `Config/Local.xcconfig`, version from project.yml; Release app 3.6 MB.
- 2026-12-17 — Games: 13 offline games, PlayCore engine (86 tests), nearby play, rivalry and history, Games landing page.
- 2026-12-16 — Expense tracker M1, landing page, TravelCore tests.
- 2026-12-17 — Add to Apple Wallet with `apps/api` signing service; TravelCore and service tests.
- 2026-12-17 — Boarding passes (scan, import, decode, present at gate), landing page features pages, AGENTS.md workflow.
