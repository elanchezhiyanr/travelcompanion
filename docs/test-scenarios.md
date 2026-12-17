# End-to-end test scenarios

## Boarding passes (2026-12-17)

### TS-001 Scan a single paper pass
- Setup: no saved passes; camera permission not yet asked; a printed boarding pass with a PDF417 barcode.
- Steps: 1. Open Passes. 2. Tap Scan boarding pass. 3. Allow camera. 4. Point at the barcode. 5. Tap Add 1 pass.
- Expected: a haptic and the passenger name with route appear while scanning; the app opens the pass detail; the card shows airline, route codes and cities, date, seat and class.

### TS-002 Batch scan two passes
- Setup: two different passes.
- Steps: 1. Start the scanner. 2. Scan pass A, then pass B. 3. Scan pass A again. 4. Tap Add 2 passes.
- Expected: the button counts 1 then 2 and does not increase on the repeat; both passes appear under Upcoming.

### TS-003 Reject a non-boarding-pass code
- Setup: a QR code containing a URL.
- Steps: 1. Scan it. 2. Import a screenshot of it from Photos.
- Expected: the scanner says "That barcode isn't a boarding pass" and the add button stays disabled; the photo import shows an alert saying the barcode isn't an airline boarding pass; nothing is saved.

### TS-004 Duplicate import
- Setup: pass A already saved.
- Steps: 1. Import a screenshot of pass A.
- Expected: alert "1 already saved"; no second card.

### TS-005 Import a screenshot, PDF and Wallet pass
- Setup: a mobile boarding pass screenshot (Aztec), an airline PDF, and a `.pkpass` file with gate and relevant date.
- Steps: 1. Choose screenshot or photo → pick the screenshot. 2. Import PDF or Wallet pass → pick the PDF. 3. Repeat with the `.pkpass`.
- Expected: each pass is added; the Wallet pass has its departure time and gate filled in; Barcode data shows "Added from" Photo, File and Wallet pass respectively.

### TS-006 Paste
- Setup: copy a BCBP string (e.g. `M1DESMARAIS/LUC       EABC123 YULFRAAC 0834 326J001A0025 100`).
- Steps: 1. Add boarding pass → Paste.
- Expected: pass added for Luc Desmarais, AC 834, YUL → FRA, seat 1A.

### TS-007 Show at gate
- Setup: a saved pass; screen brightness at 30%.
- Steps: 1. Open the pass. 2. Tap Show at gate. 3. Wait 2 minutes. 4. Close.
- Expected: white full-screen barcode with name, flight, date, from/to, seat, booking reference; brightness goes to maximum; the screen does not lock; on close brightness returns to 30%.

### TS-008 Show at gate, leaving the app
- Steps: 1. Open Show at gate. 2. Go to the Home Screen. 3. Return.
- Expected: brightness is restored while away and raised again on return.

### TS-009 SSSS pass
- Setup: a pass whose selectee indicator is "1".
- Expected: SSSS badge on the card and in the detail header; Security section explains additional screening; Show at gate shows the badge.

### TS-010 Multi-leg pass
- Setup: a two-leg BCBP pass (e.g. MAA–DXB, DXB–LHR).
- Steps: 1. Open the pass. 2. Switch legs with the segmented control. 3. Show at gate on leg 2.
- Expected: flight, seat and date change per leg; the barcode stays the same; the gate view shows leg 2's details.

### TS-011 Your details and countdown
- Steps: 1. Edit details. 2. Set departure time 3 hours from now, boarding time, terminal, gate, group. 3. Save.
- Expected: header shows Departs and Boards times, gate, and "Departs in 3 hours"; the card shows the gate instead of the booking reference.

### TS-012 Link to a trip
- Setup: a trip "Bangkok".
- Steps: 1. Open the trip → Flights → Scan boarding pass, add a pass. 2. Open another pass from the Passes tab → Edit details → Trip: Bangkok.
- Expected: both passes appear under the trip's Flights tab in departure order. Deleting the trip keeps both passes in the Passes tab with no trip.

### TS-013 Copy and share
- Steps: 1. Copy booking reference, ticket number and raw data. 2. Share details. 3. Share barcode image.
- Expected: each copy places the exact value on the clipboard with a haptic; the shared text lists passenger, flights, dates, seats and booking; the shared image is a scannable barcode.

### TS-014 Past passes
- Setup: a pass whose flight date is a week ago.
- Expected: listed under Past, after all upcoming passes.

### TS-015 Camera denied
- Setup: camera permission denied in Settings.
- Steps: 1. Tap Scan boarding pass.
- Expected: "Camera unavailable" with guidance to allow access or import instead; Cancel closes it.

## Landing page (2026-12-17)

### TS-016 Features navigation
- Steps: 1. Open the home page. 2. Click Features in the header. 3. Open each feature card.
- Expected: `/features/` lists Expense tracker and Boarding passes; each card opens its page; each page links to the other tool and back to all features.

### TS-017 Mobile layout
- Steps: 1. Open every page at 375px width.
- Expected: no horizontal scrolling; the header navigation stays usable; mock screens fit the width.

## Add to Apple Wallet (2026-12-17)

### TS-018 Add a scanned pass
- Setup: signing service configured; online; an upcoming scanned pass with gate 42B and a departure time.
- Steps: 1. Open the pass. 2. Tap Add to Apple Wallet. 3. Tap Add in Apple's sheet.
- Expected: "Preparing your Wallet pass…" with Cancel, then Apple's sheet shows the pass with route, passenger, flight, date, seat, gate and boarding time; after adding, the button becomes Open in Wallet; the Wallet barcode scans to the same text as the app's barcode.

### TS-019 Add an imported Wallet file offline
- Setup: airplane mode; a pass imported from a `.pkpass` file.
- Steps: 1. Open the pass. 2. Tap Add to Apple Wallet.
- Expected: Apple's sheet appears immediately with the airline's original pass; no network request; Barcode data shows "Wallet file: Original from airline".

### TS-020 Re-import attaches the Wallet file
- Setup: pass A scanned from paper; the same pass as a `.pkpass` file.
- Steps: 1. Import the `.pkpass`.
- Expected: alert "1 saved pass can now go straight to Wallet"; no duplicate card; adding to Wallet now works offline.

### TS-021 Already in Wallet
- Setup: pass added in TS-018.
- Steps: 1. Leave and reopen the pass. 2. Tap Open in Wallet.
- Expected: Open in Wallet is shown instead of the add button; Wallet opens on that pass.

### TS-022 Update after a gate change
- Setup: pass added in TS-018.
- Steps: 1. Edit details, change gate to 17. 2. Save. 3. Tap Update in Wallet. 4. Confirm in Apple's sheet.
- Expected: after saving, Update in Wallet and "Gate, times or seat changed…" appear; after updating, Wallet shows gate 17 and there is still only one copy in Wallet.

### TS-023 Removed from Wallet
- Steps: 1. Delete the pass in the Wallet app. 2. Return to Travel Companion.
- Expected: Add to Apple Wallet is shown again.

### TS-024 Cancel Apple's sheet
- Steps: 1. Tap Add to Apple Wallet. 2. Tap Cancel in Apple's sheet.
- Expected: back to the add button; no alert.

### TS-025 Offline, timeout and unreachable
- Setup: a scanned pass never added. Run three times: airplane mode; a service that never answers; `WALLET_SIGNING_URL` pointing to a host that doesn't exist.
- Expected: "You're offline" (mentions Show at gate works offline), "took too long" and "Couldn't reach" alerts respectively, each with Try again; Try again retries.

### TS-026 Service errors
- Setup: signing service returning, in turn: 401, 422 with field `gate`, 429 with `Retry-After: 42`, 503, 500, 200 with an HTML body.
- Expected alerts: update the app (no Try again); names `gate` (no Try again); "Try again in 42 seconds"; not available right now; "error 500"; "sent something unexpected". Try again only where retrying can help.

### TS-027 Signing not configured
- Setup: build with empty `WALLET_SIGNING_URL`.
- Steps: 1. Tap Add on a scanned pass. 2. Tap Add on an imported `.pkpass` pass.
- Expected: 1 explains this version can only add passes imported from a Wallet file; 2 works.

### TS-028 Past flight
- Setup: a pass whose flight was yesterday.
- Expected: tapping Add asks "This flight has already departed"; Add anyway continues; Wallet shows it as expired.

### TS-029 Multi-leg pass
- Setup: a two-leg pass.
- Steps: 1. Add leg 1. 2. Switch to leg 2. 3. Add leg 2.
- Expected: the caption reads "Adds MAA–DXB" then "Adds DXB–LHR"; Wallet has two passes, one per flight; adding leg 1 again does not duplicate it.

### TS-030 Device can't add passes
- Setup: Screen Time restriction or a device profile that blocks Wallet.
- Expected: no add button; no crash.

### TS-031 Double tap and leaving the screen
- Steps: 1. Tap Add twice quickly. 2. Tap Add, then go back before it finishes.
- Expected: one request only; leaving cancels it, and no sheet or alert appears later.

### TS-032 Delete keeps the Wallet copy
- Steps: 1. Delete a pass that's in Wallet.
- Expected: the dialog says the Wallet copy stays; the pass remains in Wallet.

### TS-033 Signing service contract
- Setup: `apps/api` running without credentials, then with them.
- Steps: `GET /health`; `POST /v1/wallet/boarding-pass` with valid JSON, invalid JSON, wrong content type, 17 KB body, bad airport code, and 21 requests in 10 minutes from one IP.
- Expected: health shows `not_configured` then `configured`; 503 `not_configured` without credentials; with them 200 `application/vnd.apple.pkpass`, 400, 415, 413, 422 with `field: "origin.code"`, and 429 with `Retry-After`; server logs show method, path, status and time only.
