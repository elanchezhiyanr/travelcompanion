# AGENTS.md - AI Agent Instructions for Travel Companion

## Quick Start

1. **Read [docs/PRD.md](docs/PRD.md) first** - product requirements, calculation rules and feature specs.
2. **Challenge bad approaches** - validate against the PRD and prevent tech debt.
3. **Follow existing patterns** - don't invent new conventions.

---

## Agent Orchestration (T3 Code)

Goal: conserve orchestrator tokens. **Claude Opus 5.5 (medium thinking) is the orchestrator.** Work is delegated to the cheapest model that can do it well, and the orchestrator reviews every result.

### Roles

Subagents run **only on Codex models, started directly on the Codex provider** (`providerInstanceId: "codex"`). Do not use OpenCode, Claude (Sonnet/Haiku), Muse or any other provider for children.

| Role | Model | Thinking | Use it for |
| --- | --- | --- | --- |
| Orchestrator | Claude Opus 5.5 | medium | Planning, PRD validation, architecture decisions, **all UI/UX design** (layout, visual design, component structure, copy), reading the code needed to write exact briefs, reviewing child output, final reports |
| Minor-task worker | GPT-6 Luna (Codex) | high | Minor, well-specified work: doc edits, small code changes from an exact brief, renames, file sweeps, tests from a written spec, browser QA with Ego Lite, screenshots |
| Harder-task worker | GPT-6.2 Sol (Codex) | low | Work that is a little more difficult: multi-file features from a design spec, iOS + landing page changes together, debugging with a clear symptom, reviewing another child's output |

Rules:

- Use Luna (high) for minor tasks and Sol (low) for anything a little more difficult. Move a Luna task to Sol only when Luna failed or the task clearly needs it. Nothing goes above Sol; the orchestrator handles what Sol cannot.
- The orchestrator does the thinking so children don't have to: it reads the relevant code first and writes a brief with exact file paths, type/function/view names, data shapes, patterns to copy, the UI spec and the copy text. A child should not need to make design or architecture decisions.
- UI rule: the orchestrator decides the design (structure, layout, spacing, states, copy; `Theme` in `apps/ios/TravelCompanion/Support/Formatting.swift` for iOS and the tokens in `apps/landing-page/src/styles/global.css` for the web; 10px radius default). Children only implement a design the orchestrator has already specified; they must not invent visual design or UX.
- Browser testing is never done by the orchestrator itself; it goes to Luna (high). If Luna cannot start Ego Lite, use Sol (low).

### How to delegate

1. Use T3 Code's orchestration. Call `orchestrator_capabilities` once per thread before the first delegation, then use these targets:

    | Model | How to start it |
    | --- | --- |
    | GPT-6 Luna | `delegate_task` with `target: { providerInstanceId: "codex", model: "gpt-6-luna", options: { reasoningEffort: "high" } }` |
    | GPT-6.2 Sol | `delegate_task` with `target: { providerInstanceId: "codex", model: "gpt-6.2-sol", options: { reasoningEffort: "low" } }` |

    - If a Codex model is unavailable, stop and tell the user; do not switch providers.
    - Use `isolation: "worktree"` only when a child needs its own checkout; otherwise the shared checkout.
    - Run independent subtasks in parallel; do not let two children edit the same files.
2. Do not poll. End the turn after delegating; completion wakes the orchestrator. Read the result with `task_status` / `t3_thread_read`.
3. Cancel children that are no longer needed with `task_cancel`. Delegated child threads are temporary: once the orchestrator has consumed the result, they may be cleaned up.
4. The orchestrator reviews every child result before reporting to the user. Small follow-up fixes it may do itself; larger rework goes to a new delegation with the findings.
5. Do the work directly (no delegation) only when writing the brief would cost more than the change itself (e.g. a one-line edit).

### Writing the brief (child starts with zero context)

Every `delegate_task` brief must be self-contained and include, step by step:

1. **Repo path and goal**: absolute path, one-sentence outcome.
2. **Exact scope**: files/dirs to touch, and files that must not be touched.
3. **Step-by-step instructions**: concrete actions in order, with expected type/function/view names, data shapes, and the existing file to copy patterns from.
4. **Hard rules copied from this file**: money is `Decimal`; maths only in `TravelCore`; SF Symbols on iOS, Morphicons + Hugeicons on the web; Bun only; no staging/committing/pushing; no builds, dev servers, `xcodebuild`, simulators or device runs; `support@niral.one` for public email; no generic agent-sounding UI copy.
5. **UI work**: paste the full Opus design spec (layout, components, states: loading/empty/error, responsive behaviour, copy).
6. **Verification allowed**: what the child may run (e.g. `swiftc -typecheck`, `bun run check-types`) — only when the user has authorized it.
7. **Output format**: summary of changes, list of files changed with purpose, anything skipped or uncertain, commands run and their results.

### End-to-end test scenarios

After every feature or fix, append end-to-end scenarios to [docs/test-scenarios.md](docs/test-scenarios.md) for the testing team to automate. Follow the existing format: a section per change, numbered `TS-NNN` IDs continuing from the last one, and for each scenario the setup (data, device state), numbered steps, and expected results covering UI and negative cases. Also list these scenarios in the final report to the user.

---

## Tech Stack

| Area | Technology |
| --- | --- |
| iOS app (`apps/ios`) | Swift 6, SwiftUI, SwiftData, VisionKit (live scanning), Vision (image barcode detection), PDFKit, Core Image (barcode rendering). iOS 18+. No third-party Swift dependencies without asking. |
| Calculation engine | `apps/ios/Packages/TravelCore` — pure Swift: FIFO cash conversion, splits, balances, IATA BCBP decoding, Wallet `.pkpass` reading, airline/airport lookups. |
| Xcode project | Generated by XcodeGen from `apps/ios/project.yml`. Never hand-edit or commit `*.xcodeproj`. |
| Wallet signing service (`apps/api`) | Bun, TypeScript, `node-forge` (PKCS #7 signing), `fflate` (zip). Stateless: signs Apple Wallet boarding passes and stores nothing. |
| Landing page (`apps/landing-page`) | Astro 6, Tailwind v4 (CSS config), icons through `morphicons/astro` with `@hugeicons/core-free-icons` data. |
| Monorepo | Turborepo, Bun workspaces (`bun@1.3.4`). |

---

## Monorepo Structure

```
apps/
  ios/                      # Native SwiftUI app
    Packages/TravelCore/    # Pure Swift engine + tests
    TravelCompanion/        # App sources (Models, Features, Support)
  landing-page/             # Astro marketing site
  api/                      # Apple Wallet pass signing service (Bun)
docs/
  PRD.md
  ROADMAP.md
  test-scenarios.md
  before-production.md
```

---

## Code Quality & Formatting

**Formatter:** Prettier (root `.prettierrc.mjs`) for the landing page; Xcode default style for Swift.

- **Indentation:** 4 spaces (this repo's Prettier and `.editorconfig` settings).
- **Quote style:** double quotes.
- **Trailing commas:** none (current Prettier setting).

Run `bun run format` to fix web formatting.

---

## Commands

```bash
bun install
bun run ios:open                    # generate the Xcode project and open it
bun run --cwd apps/ios test         # TravelCore unit tests (swift test)
bun run check-types                 # astro check for the landing page
bun run dev --filter=landing-page   # landing page dev server (user runs it)
bun run --cwd apps/api test         # signing service tests
bun run --cwd apps/api check-types  # signing service typecheck
```

---

## iOS Rules

- All money is `Decimal`. Never use `Double` for amounts or rates.
- Money and boarding-pass maths live in `TravelCore` as pure functions over value types. Views and SwiftData models must not re-implement conversion, splitting, balance or BCBP decoding logic. Add a TravelCore test for every rule change.
- Card expenses are in the trip's home currency. Cash expenses are in a local currency and priced FIFO against cash top-ups (PRD §5.4).
- A boarding pass's barcode text (`BoardingPassRecord.raw`) is the source of truth. Never modify it; re-encode it unchanged so gate readers accept it.
- Icons: SF Symbols only (Morphicons has no SwiftUI renderer). Every icon-only control needs an accessibility label.
- Use 10pt corner radius (`Theme.radius`) for custom surfaces. Support Dynamic Type, VoiceOver and dark mode.
- Do not run `xcodebuild`, simulator, or device builds unless the user asks in that turn. Typechecking with `swiftc -typecheck` is fine.

## Testing in Turborepo

- Each app manages its own tests; `bun run test` runs them through Turborepo.
- `apps/ios`: `swift test --package-path Packages/TravelCore` (Swift Testing). Only run it when the user has authorized it.
- `apps/landing-page`: `astro check` is the type check.

---

## Browser Testing

- Always use the ego-lite browser (`ego-browser` skill) for any manual or agent-driven browser testing, QA, screenshots, or bug investigation of the landing page. Do not use other built-in browsers, the T3 preview browser, or Claude in Chrome for this project.
- Agents must not start the landing page server themselves; the user runs it and tells the agent the URL.

---

## Critical Anti-Patterns

- ❌ Implementing features not in [docs/PRD.md](docs/PRD.md)
- ❌ `Double` for money or rates
- ❌ Calculation logic in SwiftUI views or SwiftData models
- ❌ Editing or committing the generated `.xcodeproj`
- ❌ Creating `tailwind.config.js` (Tailwind v4 uses CSS)
- ❌ Adding duplicate packages or a second icon library
- ❌ Uploading boarding pass data anywhere, with one exception: Add to Wallet sends the selected leg's details to `apps/api` to be signed, only when the user taps Add and the pass wasn't imported as a `.pkpass`. The service must never store or log request bodies.
- ❌ Shipping the Wallet signing certificate or private key in the app, or committing them (`apps/api/secrets` is ignored)

---

## Completion Workflow

[docs/ROADMAP.md](docs/ROADMAP.md) is the only tracker for what is built, what is left and what comes later. Do not create new status, plan or follow-up docs; add to the roadmap instead.

When finishing any feature, fix or batch:

1. **Verify against the roadmap.** Find the roadmap items the work covers and check each one in code (not just in the diff).
2. **Update the roadmap.** Set each item's status (Done, Partly, Not done, Owner, Decision, Later). Write what is left in the "Left to do" column. Add new gaps found during the work as new items with the next free ID in their section. Add a one-line entry to the Done log. Update "Last updated".
3. **Keep the PRD in sync.** If the work changes what the PRD says (scope, statuses, values), add the change to the roadmap's PRD sync section and ask the owner before editing `docs/PRD.md`.
4. **Pre-launch items** go in [docs/before-production.md](docs/before-production.md) as checklist lines that reference roadmap IDs.
5. **Test scenarios** go in [docs/test-scenarios.md](docs/test-scenarios.md) (see "End-to-end test scenarios" above).
6. **Verify type safety** (when authorized):

```bash
bun run check-types                                   # landing page
swiftc -typecheck …                                   # iOS app, see apps/ios/README.md
```

---

## Key Files

| Path | Purpose |
| --- | --- |
| `docs/PRD.md` | Product requirements, calculation rules, all features |
| `docs/ROADMAP.md` | Single tracker: done, open, later, owner decisions, PRD sync |
| `docs/before-production.md` | Pre-launch checklist |
| `docs/test-scenarios.md` | End-to-end scenarios for the testing team |
| `apps/ios/project.yml` | XcodeGen project spec (targets, Info.plist keys) |
| `apps/ios/Packages/TravelCore/Sources/TravelCore/TripCalculator.swift` | Single entry point for expense maths |
| `apps/ios/Packages/TravelCore/Sources/TravelCore/BoardingPass/BCBP.swift` | IATA BCBP decoder |
| `apps/ios/Packages/TravelCore/Sources/TravelCore/Wallet/WalletPass.swift` | Wallet request contract and error mapping (mirror of `apps/api/src/request.ts`) |
| `apps/ios/TravelCompanion/Features/Passes/Wallet/WalletService.swift` | Add to Wallet flow and its error states |
| `apps/api/README.md` | Signing certificate setup and deployment |
| `apps/landing-page/src/styles/global.css` | Web design tokens |
| `turbo.json` | Turborepo pipeline config |
