# Roadmap

Last updated: 2026-12-17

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
| BP-22 | Add to Apple Wallet | Decision | Needs Pass Type ID certificate and signing server (PRD §11) |
| BP-23 | Open `.pkpass` / PDF shared from Mail or Files into the app | Later | Document types + share extension |

## 3. Landing page (PRD §8)

| ID | Item | Status | Left to do |
| --- | --- | --- | --- |
| LP-1 | Home, privacy, contact | Done | — |
| LP-2 | Features section and navigation item | Done | — |
| LP-3 | Features index page | Done | — |
| LP-4 | Expense tracker feature page | Done | — |
| LP-5 | Boarding passes feature page | Done | — |
| LP-6 | Real app screenshots and App Store link | Not done | After first TestFlight build |

## 4. Platform

| ID | Item | Status | Left to do |
| --- | --- | --- | --- |
| PL-1 | App icon artwork | Not done | Owner to provide |
| PL-2 | Final app name and bundle ID | Owner | Working name "Travel Companion", `one.niral.travelcompanion` |
| PL-3 | iCloud sync and shared trips | Later | M3 |

## 5. PRD sync

| Date | Change |
| --- | --- |
| 2026-12-17 | Added §5.8 Boarding passes, landing page features pages (§8), milestones M1.1–M3, open questions on flight status and Wallet. Approved by owner request. |

## Done log

- 2026-12-16 — Expense tracker M1, landing page, TravelCore tests.
- 2026-12-17 — Boarding passes (scan, import, decode, present at gate), landing page features pages, AGENTS.md workflow.
