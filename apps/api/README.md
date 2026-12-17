# Wallet signing service

Signs Apple Wallet boarding passes for the iOS app. Wallet only accepts passes signed with a Pass Type ID certificate, and that key must not ship inside the app, so the app sends a pass's display details here and gets back a signed `.pkpass`.

It is stateless: nothing is stored, and request bodies are never logged.

Passes the user imported as `.pkpass` files never come here; the app adds them to Wallet unchanged.

## API

`POST /v1/wallet/boarding-pass` with `Content-Type: application/json`. The body is `WalletPassRequest` (`apps/ios/Packages/TravelCore/Sources/TravelCore/Wallet/WalletPass.swift`), validated by `src/request.ts`. Keep the two in sync.

| Status | `error` | When |
| --- | --- | --- |
| 200 | — | `application/vnd.apple.pkpass` body |
| 400 | `invalid_json` | Body isn't JSON |
| 401 | `unauthorized` | `CLIENT_KEY` is set and `X-Client-Key` doesn't match |
| 413 | `payload_too_large` | Body over 16 KB |
| 415 | `unsupported_media_type` | Not `application/json` |
| 422 | `invalid_request` | A field is invalid; `field` names it |
| 429 | `rate_limited` | Too many requests; `Retry-After` header and `retryAfter` field |
| 503 | `not_configured` / `signing_failed` | Credentials missing, unreadable or expired |

`GET /health` returns `{ ok, signing: "configured" | "not_configured" }`.

## Certificates

1. In the Apple Developer account, go to Certificates, Identifiers & Profiles → Identifiers → **Pass Type IDs**, and register one, for example `pass.one.niral.travelcompanion`.
2. Create a **Pass Type ID Certificate** for it. Upload a certificate signing request made with Keychain Access, then download the `.cer` file.
3. Export the certificate and its private key from Keychain Access as a `.p12`, then convert both to PEM:

    ```sh
    openssl pkcs12 -in pass.p12 -clcerts -nokeys -out secrets/pass-certificate.pem -legacy
    openssl pkcs12 -in pass.p12 -nocerts -out secrets/pass-private-key.pem -legacy   # set a passphrase
    ```

4. Download the **Apple WWDR CA G4** certificate from Apple PKI and convert it:

    ```sh
    openssl x509 -inform der -in AppleWWDRCAG4.cer -out secrets/AppleWWDRCAG4.pem
    ```

5. Copy `.env.example` to `.env` and fill in the team ID, the pass type ID and the passphrase. `secrets/` and `.env` are git-ignored. In hosting, set the PEM values as secret environment variables (PEM text with `\n` escapes works).

The pass certificate expires after a year; the service answers `503 signing_failed` once it has, so renew it before then.

## Running

```sh
bun run dev     # watch mode
bun run start
bun run test
bun run check-types
```

Then set `WALLET_SIGNING_URL` in `apps/ios/project.yml` (for example `https://wallet.example.com`) and run `bun run ios:generate`. HTTPS is required, except `localhost` or `*.local` hosts for development.

## Notes

- The rate limiter is in memory. Use a shared store if you run more than one instance.
- `CLIENT_KEY` only keeps out casual callers, since anyone can read it from the app. App Attest is the planned replacement.
- `assets/` holds placeholder icon and logo images. Replace them with final artwork at the same sizes.
