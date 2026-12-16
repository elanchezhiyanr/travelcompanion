# Travel Companion — Product Requirements

Status: Draft v1 · Last updated 2026-12-16

## 1. Summary

Travel Companion is a native iOS app for people who travel abroad and want to know what a trip actually cost them in their own currency. The first feature is a **travel expense tracker** that understands the two ways people pay abroad:

- **Card** — the bank charges the home account directly, so the expense is recorded in the home currency (default **INR**).
- **Cash** — foreign cash comes from an ATM withdrawal (or a currency exchange). Cash expenses are converted to the home currency at the **effective rate of the withdrawal the cash came from**, fees included.

Expenses can be split among travel companions, and the app works out who owes whom.

A marketing landing page ships alongside the app.

## 2. Goals

1. Record an expense in under 10 seconds, one-handed.
2. Show the true home-currency cost of every expense, including ATM fees and markup baked into the withdrawal rate.
3. Split any expense among people and show a minimal set of payments to settle up.
4. Work fully offline. All data lives on the device.

### Non-goals (v1)

- Accounts, sign-in, sync, or sharing a trip between devices.
- Live market exchange rates. The app uses the rates the traveller actually paid.
- Receipt scanning, bank/card import, budgets, multi-home-currency reporting.
- Android, watchOS, or a web app.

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

## 6. Data and calculation rules

- All amounts use `Decimal`, never floating point.
- Home amounts round to 2 decimal places (half-up) at the expense level. Rates are displayed to 4 decimals but stored unrounded.
- Calculations are pure functions in the `TravelCore` Swift package and covered by unit tests. The app maps stored models to core inputs and never re-implements the maths in views.
- Persistence: SwiftData, on-device only.

## 7. UX principles

- Native iOS look: SwiftUI, system typography, SF Symbols for every icon, Dynamic Type, VoiceOver labels, dark mode.
- The add-expense flow opens with the amount field focused and remembers the last method and currency used in the trip.
- Payment method and category always show text or a symbol alongside colour.
- Respect Reduce Motion.

## 8. Landing page

- Single page plus privacy and contact, built with Astro in `apps/landing-page`.
- Explains the cash-vs-card idea, splitting, and offline privacy.
- Contact: support@niral.one.

## 9. Repository layout

```
apps/
  ios/                    Native SwiftUI app (XcodeGen project.yml)
    Packages/TravelCore/  Pure Swift calculation engine + tests
    TravelCompanion/      App sources
  landing-page/           Astro marketing site
docs/PRD.md
```

## 10. Milestones

1. **M1 — this release:** trips, participants, card and cash expenses, cash top-ups with FIFO conversion, splitting, balances and settle-up, landing page.
2. **M2:** CSV export, category totals and charts, trip archive.
3. **M3:** iCloud sync and shared trips.

## 11. Open questions

- Should cash paid by others ever consume a shared group cash pool? (v1: no.)
- Should leftover cash at trip end be convertible back to home currency as a "re-exchange" entry? (Proposed for M2.)
