# Travel Companion — Product Requirements

Status: Draft v4 · Last updated 2026-12-17

## 1. Summary

Travel Companion is a native iOS app with small, focused tools for travelling abroad. It ships with three:

1. **Expense tracker** — what a trip actually cost in your own currency.
2. **Boarding passes** — scan or import any airline boarding pass, see everything encoded in its barcode, and show it at the airport at full brightness.
3. **Games** — thirteen offline games for families and couples on a flight, on one phone or across phones linked without internet.

The expense tracker understands the two ways people pay abroad:

- **Card** — the bank charges the home account directly, so the expense is recorded in the home currency (default **INR**).
- **Cash** — foreign cash comes from an ATM withdrawal (or a currency exchange). Cash expenses are converted to the home currency at the **effective rate of the withdrawal the cash came from**, fees included.

Expenses can be split among travel companions, and the app works out who owes whom.

A marketing landing page ships alongside the app.

## 2. Goals

1. Record an expense in under 10 seconds, one-handed.
2. Show the true home-currency cost of every expense, including ATM fees and markup baked into the withdrawal rate.
3. Split any expense among people and show a minimal set of payments to settle up.
4. Work fully offline. All data lives on the device.
5. Add a boarding pass in one scan and show it to airport staff in one tap.
6. Give a family or couple hours of play on a flight with no internet, and a reason to come back on every trip.
7. Keep the app download small: no third-party libraries, no bundled media; content is generated or written as compact data.

### Non-goals (v1)

- Accounts, sign-in, sync, or sharing a trip between devices.
- Live market exchange rates. The app uses the rates the traveller actually paid.
- Receipt scanning, bank/card import, budgets, multi-home-currency reporting.
- Android, watchOS, or a web app.
- Live flight status, gate changes or delay alerts (needs a flight-data provider; see §11).
- Online multiplayer, matchmaking, chat, leaderboards or in-app purchases in games.

## 3. Users

- **Solo traveller** who wants an honest total for the trip in INR.
- **Group traveller** (friends, family, colleagues) where one person often pays and the group settles later.

The device owner is always a participant called "Me" (renameable). Other participants are names only — they do not need the app.

## 4. Core concepts

| Concept | Description |
| --- | --- |
| Trip | A container with a name, dates, a home currency (default INR, set per trip) and one or more local currencies (e.g. THB, JPY). |
| Participant | A person on the trip. Exactly one is "me". |
| Expense | Title, amount, payment method (card or cash), category, date, payer, and split. |
| Cash top-up | An ATM withdrawal or currency exchange: foreign amount received and total home-currency amount debited (including fees). Defines an effective rate. |
| Settlement | A recorded payment from one participant to another in the home currency. |

## 5. Functional requirements

### 5.1 Trips

- FR-1 Create, edit and delete a trip: name, start date, optional end date, home currency, local currencies.
- FR-2 Home currency defaults to the app-wide default (INR). The default is changeable in Settings.
- FR-3 Trips list shows each trip's dates and total spend in its home currency.
- FR-4 Add, rename and remove participants. A participant who is the payer or part of a split of any expense, or appears in a settlement, cannot be removed.

### 5.2 Card expenses

- FR-5 A card expense is entered in the trip's home currency. That amount is final.
- FR-6 Optionally record the foreign amount shown on the bill (for reference only; it does not affect totals).

### 5.3 Cash top-ups (ATM withdrawals and exchanges)

- FR-7 Record a top-up with date, local currency, foreign amount received, and total home-currency amount debited (withdrawal + ATM fee + bank markup).
- FR-8 Effective rate = home amount debited ÷ foreign amount received. Shown as "1 THB = ₹2.4310".
- FR-9 Cash on hand per currency = total withdrawn − cash spent by me.

### 5.4 Cash expenses

- FR-10 A cash expense is entered in a local currency.
- FR-11 **Cash expenses paid by me draw from my top-ups first-in, first-out.** The expense's home cost is the sum of each consumed slice × that top-up's rate. A single expense can span two top-ups.
- FR-12 When a top-up is used up completely, its remaining home value is assigned exactly, so the home total of all cash spent never drifts from the amount debited by rounding.
- FR-13 If cash spent exceeds cash withdrawn in that currency, the uncovered part is priced at the most recent top-up rate and the expense is marked "estimated rate".
- FR-14 If there is no top-up in that currency at all, the user must enter a manual rate for that expense. Without a rate it is shown as "needs rate" and excluded from totals and balances.
- FR-15 Cash expenses paid by someone else do not consume my cash. They are priced at the weighted-average rate of my top-ups in that currency, or a manual rate if entered.
- FR-16 FIFO order is by date, then creation time. Editing or deleting any cash expense or top-up recomputes all conversions for that currency.
- FR-17 While entering a cash expense, the form previews its home cost before saving.

### 5.5 Splitting

- FR-18 Each expense has a payer (default: me) and a split. Default split: just the payer (a personal expense).
- FR-19 Split methods:
  - **Equal** among selected participants.
  - **Exact amounts** in the expense's currency; must sum to the expense amount.
  - **Shares** (e.g. 2 : 1 : 1); any positive numbers.
  - **Percent**; must sum to 100.
- FR-20 Splits are computed on the home-currency cost. Rounding uses the largest-remainder method to 2 decimals so the shares always add up to the expense total exactly.
- FR-21 The form blocks saving with a clear message when an exact or percent split does not add up.

### 5.6 Balances and settling up

- FR-22 For each participant: paid, share of costs, settlements in/out, net balance (positive = is owed).
- FR-23 Suggest the smallest practical set of transfers to settle (greedy: largest debtor pays largest creditor).
- FR-24 Recording a suggested transfer creates a settlement. Settlements can be added manually and deleted.

### 5.7 Summary

- FR-25 Trip header shows total trip spend, my share, and cash on hand per currency.
- FR-26 Expenses are grouped by day, newest first, each showing category, payment method, home cost and original amount.

### 5.8 Boarding passes

Boarding passes use the IATA Bar Coded Boarding Pass standard (BCBP, Resolution 792). Its barcode holds the passenger, booking and per-flight data; it does **not** hold departure times, gate or terminal.

**Adding passes**

- BP-1 Scan with the camera (PDF417, Aztec, QR, Data Matrix, Code 128). The scanner stays open so several passes — a family, or a connection — can be added in one go, with a haptic and a short confirmation per pass.
- BP-2 Import from a screenshot or photo (Photos picker).
- BP-3 Import from Files: PDF (first 10 pages scanned), image, or an Apple Wallet `.pkpass`. From a Wallet pass, also read the relevant date as the departure time and any gate, terminal and boarding group fields.
- BP-4 Paste the barcode text or an image from the clipboard.
- BP-5 Add passes from the Passes tab, or from a trip so they are linked to it.
- BP-6 Reject codes that are not BCBP with a clear message. Skip passes already saved (same barcode text) and say so.

**Decoding (TravelCore)**

- BP-7 Decode every BCBP field, mandatory and conditional, for up to 4 legs, tolerating truncated conditional sections:
  - Passenger: name (last/first/title), passenger type, frequent flyer airline and number, ID/AD indicator.
  - Booking: PNR, ticket number (airline numeric code + serial), e-ticket flag, issue date, issuing airline, check-in and issuance source, document type.
  - Flight (per leg): operating and marketing carrier, flight number, from/to airports, date, compartment/class, seat, check-in sequence, passenger status, fast track, international document verification, free baggage allowance.
  - Baggage tag licence plate numbers; airline private data; security signature presence; BCBP version.
- BP-8 Resolve the flight date: BCBP stores only the day of the year. Use the issue date when present, else the year that puts the flight closest to when the pass was added.
- BP-9 Look up airline and airport names offline from a bundled table of major carriers and airports. Unknown codes are shown as codes.
- BP-10 Flag passes marked for secondary screening (selectee indicator "1", "SSSS") with a badge and an explanation.

**Viewing and presenting**

- BP-11 Passes tab lists Upcoming (soonest first) and Past (latest first) passes as cards: airline and flight, large route codes with city names, date, seat, class, and gate or booking reference.
- BP-12 Pass detail shows a ticket-style header with the regenerated barcode, a **Show at gate** button, and grouped sections: Security, Flight, Passenger, Booking, Baggage, Your details, Barcode data (including the raw text). Multi-leg passes switch legs with a segmented control.
- BP-13 Show at gate: full-screen white view with the largest possible barcode, passenger name, flight, date, from/to, seat and booking reference. Screen brightness goes to maximum and auto-lock is paused; both are restored on close or when the app leaves the foreground.
- BP-14 The barcode is regenerated from the exact original text in its original symbology (Data Matrix is shown as PDF417, which Core Image can generate and gate readers accept).
- BP-15 Users can add details the barcode does not carry: departure time, boarding time, terminal, gate, boarding group, trip, note. A countdown shows time to departure when a departure time is set.
- BP-16 Copy PNR, ticket number, frequent flyer number, bag tags and raw data. Share a text summary or the barcode image.
- BP-17 Delete a pass. Deleting a trip unlinks its passes but keeps them.
- BP-18 Passes are decoded and stored on the device only. The single exception is Add to Wallet for a scanned pass (WL-1).

**Add to Apple Wallet**

- WL-1 Pass detail shows Apple's **Add to Apple Wallet** button under Show at gate.
  - A pass imported from a `.pkpass` file is added unchanged, with no network request.
  - Any other pass is signed by the Wallet signing service (`apps/api`): the app sends the selected leg's details and the barcode text, and receives a signed `.pkpass`. The service stores nothing and never logs request bodies. The signing key never ships in the app.
  - Re-importing the `.pkpass` of a pass that was scanned earlier attaches the Wallet file to the saved pass.
- WL-2 The Wallet pass shows the airline, route, passenger, flight, date, seat, class, gate, terminal, boarding time, group, sequence, booking reference, ticket number and frequent flyer number, plus an SSSS note when selected. Its barcode is the original barcode text in the original format (Data Matrix becomes PDF417, which Wallet supports). Wallet shows it on the Lock Screen near departure when a departure time is set, and greys it out a day after departure.
- WL-3 Each leg of a multi-leg pass is a separate Wallet pass with a stable serial number, so adding it again replaces the copy in Wallet instead of duplicating it.
- WL-4 States and edge cases:
  - Wallet unavailable on the device, or adding passes blocked (Screen Time or device management): the button is hidden, or an alert explains why.
  - Already in Wallet: **Open in Wallet** replaces the add button. If the gate, times, terminal or group changed since it was added: **Update in Wallet** re-signs it and Wallet replaces it.
  - Pass removed from Wallet while the app was in the background: the add button returns when the app is next active.
  - Past flight: confirm before adding.
  - The user cancels Apple's add sheet: nothing changes, no error.
  - The barcode text isn't plain ASCII, or there's no flight date: explain and suggest Show at gate.
  - The build has no signing service configured: only `.pkpass` imports can be added; others explain why.
  - Offline, timeout, service unreachable: explain, with Try again. Show at gate still works offline.
  - Rate limited: say when to try again. App version rejected: ask to update. Invalid details: name the field. Service down or misconfigured: try later.
  - The service returns something that isn't a valid signed pass, or Wallet rejects it: explain, suggest Show at gate.
  - A tap while a pass is being prepared is ignored; leaving the screen cancels the request.
  - Deleting a pass in the app leaves its Wallet copy; the delete dialog says so.

**Signing service (`apps/api`)**

- WL-5 `POST /v1/wallet/boarding-pass` validates every field (lengths, printable-ASCII barcode, Wallet barcode formats, 3-letter airport codes, ISO dates), then returns `application/vnd.apple.pkpass`. Errors are JSON `{ error, message }`: 400 invalid JSON, 401 unknown app, 413 too large, 415 not JSON, 422 invalid field (with `field`), 429 rate limited (with `Retry-After`), 503 not configured or signing failed. `GET /health` reports whether signing is configured.
- WL-6 Requests are rate limited per IP. An optional client key header blocks other callers. Credentials are checked for expiry before signing.

### 5.9 Games

Offline games to play together on a flight. Everything runs on the phone; phones link directly without internet.

**Games** (original names and artwork; rules of classic public-domain games)

| Game | Players | What it is |
| --- | --- | --- |
| Drop Four | 2 | Four in a row. Variants: classic, pop out, wide board. |
| Grid of Grids | 2 | Nine noughts-and-crosses boards in one; your square picks their board. Variants: classic, most boards, reverse. |
| Hex | 2 | Connect your two sides; no draws; swap rule. Boards 7, 11, 13. |
| Boxed In | 2–4 | Dots and boxes. Variants: 5×5, 7×7, golden boxes. |
| Code Crack | 1–4 | Guess the hidden colour code. Variants: classic (players set codes for each other), race, hard. |
| Sea Hunt | 2 | Hidden fleets. Variants: classic, quick, salvo, sonar. |
| Ludo | 2–4 | Race tokens home. Variants: classic, quick, teams. |
| Carrom | 2–4 | Flick the striker with physics; singles or doubles. Variants: classic, points. |
| Letter Rush | 1–8 | Same letter grid for everyone, find words against the clock. Variants: classic, blitz, large. |
| Know Me | 2–8 | One player answers about themselves, the others guess. Built-in question decks and your own questions. Couples play as a team. |
| Doodle Guess | 2–8 | One draws a secret word, the others guess. Variants: classic, quick sketch, one line. |
| Tray Hockey | 2 | Realtime table hockey, both on one phone or one phone each. |
| Two Halves | 2 | Co-operative: each player sees half the puzzle and they talk it through. Endless, harder puzzles: maze, panel, spot it. |

**How you play**

- GM-1 Modes, per game: one phone passed around (a cover hides the screen between players in games with secrets), one phone flat on the tray table, each on their own phone nearby, or against the phone (easy, medium, hard).
- GM-2 Nearby play links up to 8 phones over peer-to-peer Wi-Fi and Bluetooth (Apple MultipeerConnectivity). It works in airplane mode with Wi-Fi or Bluetooth on. One phone opens a room with a four-digit code; others join with it. Traffic is encrypted. The host runs the rules and sends each phone only what its player may see (hidden ships, codes, answers and prompts never leave the host). A phone that drops can rejoin the running game.
- GM-3 Phones with a different game protocol version refuse to link and ask to update.

**Keeps going**

- GM-4 Matches never need to end: Play again starts the next round at once with the next player first and a new board.
- GM-5 Players are saved as profiles, including people whose phones joined. Every finished match is kept.
- GM-6 Rivalry: head-to-head wins, losses and draws overall and per game, current streak, and team games cleared together.
- GM-7 Flight series: matches played during a trip count towards that trip's series.
- GM-8 Variants open after a number of matches of that game.
- GM-9 An unfinished game on one phone is saved and offered under Continue.
- GM-10 Doodle Guess keeps the last drawing with the match.

**Size**

- GM-11 No third-party libraries or bundled media. Word checking uses the iOS dictionary; boards, puzzles and decks are generated from a seed or stored as short text. Release builds are optimised for size and stripped.

Game rules, scoring, computer players and progression live in the `PlayCore` Swift package with tests.

## 6. Data and calculation rules

- All amounts use `Decimal`, never floating point.
- Home amounts round to 2 decimal places (half-up) at the expense level. Rates are displayed to 4 decimals but stored unrounded.
- Calculations are pure functions in the `TravelCore` Swift package and covered by unit tests. The app maps stored models to core inputs and never re-implements the maths in views.
- Game rules are pure functions in the `PlayCore` Swift package: deterministic from a seed, covered by unit tests.
- Persistence: SwiftData, on-device only.

## 7. UX principles

- Native iOS look: SwiftUI, system typography, SF Symbols for every icon, Dynamic Type, VoiceOver labels, dark mode.
- The add-expense flow opens with the amount field focused and remembers the last method and currency used in the trip.
- Payment method and category always show text or a symbol alongside colour.
- Respect Reduce Motion.

## 8. Landing page

- Built with Astro in `apps/landing-page`.
- Home page introduces the app and its tools, with a **Features** section and a Features item in the navigation.
- Each tool has its own page, presented as a mini app: `/features/expense-tracker/`, `/features/boarding-passes/` and `/features/games/`. Each shows what the tool does, how it works step by step, and an example of its screen.
- `/features/` lists all tools.
- Privacy and contact pages. Contact: support@niral.one.

## 9. Repository layout

```
apps/
  ios/                    Native SwiftUI app (XcodeGen project.yml)
    Packages/TravelCore/  Pure Swift engine (expenses, BCBP decoding, Wallet import) + tests
    Packages/PlayCore/    Game rules, computer players, progression, nearby message format + tests
    TravelCompanion/      App sources
  landing-page/           Astro marketing site
  api/                    Apple Wallet pass signing service (Bun)
docs/PRD.md
```

## 10. Milestones

1. **M1:** trips, participants, card and cash expenses, cash top-ups with FIFO conversion, splitting, balances and settle-up, landing page.
2. **M1.1 — this release:** boarding passes (§5.8), landing page features section and per-feature pages.
3. **M1.2:** games (§5.9), Games landing page.
4. **M2:** CSV export, category totals and charts, trip archive; boarding pass Home Screen widget and Live Activity, boarding reminders.
5. **M3:** iCloud sync and shared trips; live flight status.

Add to Apple Wallet (WL-1 to WL-6) moved into M1.1 on 2026-12-17.

## 11. Open questions

- Should cash paid by others ever consume a shared group cash pool? (v1: no.)
- Should leftover cash at trip end be convertible back to home currency as a "re-exchange" entry? (Proposed for M2.)
- Live flight status needs a paid flight-data API and a server to hold its key. Which provider, and is a backend acceptable?
- Where will the Wallet signing service be hosted? It needs HTTPS and the Pass Type ID certificate (see `apps/api/README.md`).
- Should the signing service move from a client key to App Attest so only genuine copies of the app can sign passes?
- Games: should a QR code link two phones when Wi-Fi and Bluetooth are both off? (Proposed for later.)
