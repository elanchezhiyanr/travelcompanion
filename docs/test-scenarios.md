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

## Games (PRD §5.9)

### TS-034 Play tab and game catalog
- Setup: fresh install, name set to "Priya" in Settings.
- Steps: 1. Open Play. 2. Scroll the games. 3. Tap Players.
- Expected: 13 game cards with name, tagline and player count; no Continue section and no rivalry card yet; Players lists "Priya" marked You, which can't be deleted.

### TS-035 Pass-and-play setup and player limits
- Steps: 1. Open Boxed In. 2. Choose "One phone, pass it around". 3. Add players until the menu stops offering more. 4. Remove all but you.
- Expected: at most 4 players, each with a seat colour; with 1 player Start is disabled with a footer asking for 1 more; a new player created from "New player…" appears in Players.

### TS-036 Against the phone
- Steps: 1. Drop Four, "Against the phone", Hard. 2. Play until the end. 3. Tap Play again.
- Expected: the computer moves within about a second and blocks an open three; the result card shows the winner; Play again starts with the other player first; history records the match.

### TS-037 Handoff cover in hidden games
- Setup: Sea Hunt, one phone, Priya and Arjun.
- Steps: 1. Priya places her fleet and taps Ready.
- Expected: "Pass to Arjun" covers the screen; nothing of Priya's fleet is visible until Arjun taps "I'm Arjun"; during battle the cover appears before each turn change.

### TS-038 Tray table mode
- Steps: 1. Tray Hockey, "One phone on the tray table". 2. Both players drag their mallets at the same time.
- Expected: both mallets move together; the top player's score faces them; a goal adds a point with a haptic; first to 7 shows the result card.

### TS-039 Variant unlocks
- Setup: no Hex matches played.
- Steps: 1. Open Hex setup. 2. Play and finish 5 matches. 3. Reopen setup.
- Expected: 13 × 13 is locked with "Play 5 more to open", then the count goes down after each match; after 5 it can be chosen.

### TS-040 Continue a saved game
- Steps: 1. Start Ludo on one phone, make a few moves. 2. Leave game (confirm). 3. Force-quit and reopen the app. 4. Tap the game under Continue.
- Expected: the leave dialog says it's saved; Continue shows Ludo with the player names and time; it resumes at the same position; finishing it removes it from Continue. Starting a new Ludo first asks "Start a new game?".

### TS-041 Rivalry and flight series
- Setup: a trip whose dates include today; Priya and Arjun have finished 5 competitive matches (Priya won the last 3) and 2 Two Halves runs.
- Expected: the hub card reads "You vs Arjun" with the score, "You've won the last 3", team games line, and "This trip" counts; the rivalry screen shows per-game rows.

### TS-042 Nearby room and join
- Setup: two iPhones, both in airplane mode with Wi-Fi on.
- Steps: 1. Phone A: Drop Four, "Each on their own phone", Open room. 2. Phone B: Play, Join, pick Phone A, enter the code. 3. Phone A: Start. 4. Play a few moves on both.
- Expected: Local Network permission is asked once; B shows the lobby and "Waiting for … to start"; both open the game; moves appear on the other phone within a moment; a wrong code fails with "Couldn't join. Check the room code and try again."

### TS-043 Nearby secrets stay on the right phone
- Setup: as TS-042 with Sea Hunt, then Code Crack race, then Doodle Guess.
- Expected: neither phone can see the other's fleet until ships sink; the race code is hidden on both until the end; only the artist sees the word, the others see blanks with the letter count.

### TS-044 Nearby drop and rejoin
- Steps: 1. During a nearby Ludo game, turn off Wi-Fi and Bluetooth on the guest for 20 seconds. 2. Turn them back on and join the same room code.
- Expected: the guest sees the lost-connection message; after rejoining, the game continues at the current position. If the host leaves, guests see that the game ended.

### TS-045 Letter Rush words
- Steps: 1. Start Letter Rush solo. 2. Drag a real word, a non-word, a two-letter word and a word that isn't on the grid. 3. Let the timer run out.
- Expected: only the real word is added; the others shake; the game submits automatically at zero and shows the score.

### TS-046 Know Me with your own questions
- Setup: two players, variant "Our questions".
- Steps: 1. The spotlight writes a question with 3 options and answers. 2. The other guesses. 3. Next.
- Expected: empty options are refused; the reveal shows the pick and the guess; couples end with "N of M matched" as a team result.

### TS-047 Doodle Guess on one phone
- Setup: three players, one phone, Quick sketch.
- Steps: 1. The artist peeks the word, draws, undo once. 2. Tap who got it. 3. Finish all rounds.
- Expected: the word hides after 3 seconds and shows only while holding Hold to peek; the timer is 30 seconds; awarding scores both players; the match in history keeps the final drawing.

### TS-048 Carrom shot and fouls
- Steps: 1. Place the striker over a coin. 2. Shoot and pocket the striker. 3. Pocket the queen and then your own coin next shot.
- Expected: 1 is refused ("Striker overlaps a coin"); 2 shows the foul, a coin returns to the centre and the turn passes; 3 covers the queen. The shot animates the same on both phones in nearby play; with Reduce Motion it jumps to the end.

### TS-049 Two Halves co-op run
- Setup: two phones nearby, Guide.
- Steps: 1. The walker steps into a wall. 2. Reach the exit. 3. Make two more mistakes.
- Expected: the guide sees the maze, the walker only their path; the wall counts as 1 of 3 mistakes; clearing swaps roles; the third mistake ends the run with "Cleared N puzzles".

### TS-050 Accessibility
- Setup: VoiceOver on, largest Dynamic Type, dark mode.
- Steps: play one move each in Drop Four, Hex, Boxed In and Code Crack.
- Expected: every cell and icon button has a spoken label (for example "Row 3, column 5, empty"); Code Crack pegs are told apart by shape as well as colour; text doesn't clip.

## Device build and Wallet sheet fix

### TS-051 Install on a phone with a local team
- Setup: `apps/ios/Config/Local.xcconfig` with your team ID; iPhone on iOS 18+ with Developer Mode on.
- Steps: 1. `xcodegen generate`. 2. Run on the phone. 3. Run `xcodegen generate` again and run again.
- Expected: no signing error either time; Settings › General › About shows the app version 0.1.0 (1).

### TS-052 Add to Wallet sheet closes
- Setup: an imported `.pkpass` pass.
- Steps: 1. Tap Add to Apple Wallet. 2. Tap Cancel in Apple's sheet. 3. Repeat and tap Add.
- Expected: the sheet closes both times with no freeze or crash; after Add, the button changes to Open in Wallet.
