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
