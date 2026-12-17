# Before production

- [ ] App icon artwork (PL-1)
- [ ] Confirm app name and bundle ID (PL-2)
- [ ] Set the development team and signing in Xcode
- [ ] Test camera scanning on a physical iPhone with paper, phone-screen and PDF passes (BP-1)
- [ ] Confirm a regenerated barcode is accepted by a real gate or kiosk reader, for PDF417 and Aztec passes (BP-13, BP-14)
- [ ] Confirm brightness and auto-lock are restored after Show at gate (BP-13)
- [ ] App Store privacy label: nothing collected except as noted for Wallet signing (BP-18)
- [ ] Landing page: real screenshots and App Store link (LP-6)
- [ ] Create the Pass Type ID, its certificate and key, and download the WWDR G4 certificate (BP-24)
- [ ] Deploy `apps/api` over HTTPS with credentials as secrets; confirm `GET /health` reports `configured` (BP-25)
- [ ] Set `WALLET_SIGNING_URL` (and `WALLET_CLIENT_KEY` if used) in `apps/ios/project.yml` for release builds (BP-25)
- [ ] Replace placeholder Wallet icon and logo in `apps/api/assets` (BP-28)
- [ ] On a device: add a scanned pass, an imported `.pkpass`, update after a gate change, and check the Lock Screen suggestion near departure (BP-22)
- [ ] Confirm the host does not log request bodies (PRD WL-5)
- [ ] App Store privacy label: declare that boarding pass details are sent to sign Wallet passes, not stored or linked to the user (PRD WL-1)
