# DEV_STATE.md: Glossit Living Technical State & Multi-Chat Handoff

> **Purpose:** Active technical state and cold-start handoff for **Glossit**. Read `AGENTS.md` and `docs/WORKSPACE_INDEX.md` alongside this file and update it alongside `PHASE_3_LAUNCH_PLAN.md` whenever a milestone finishes.

---

## 1. Current Overall Build Status
- **Active Phase:** Phase 3 Soft-Launch Readiness (`abe-beauty-sa-6cc5a`) -> **Wave 0, Phase A, and Phase B software, security rules, and Admin Overhaul complete; next is Milestone E / Phase C-D (`E1` to `E3`) in [`PHASE_3_LAUNCH_PLAN.md`](PHASE_3_LAUNCH_PLAN.md).**
- **Active Branch:** `dev` (mirrored with `main`; `feat/firebase-backend` was merged/retired).
- **Verified Automated Baseline (Exact Commands):**
  - `abe_app`: `flutter analyze` (`0` issues), `flutter test` (`194/194` passing)
  - `functions`: `npm test` (`11/11` passing)
  - `public-site`: `node --test test/public_site.test.mjs` (`2/2` passing)
- **Completed Foundation, UI Polish & Launch Hardening:**
  - Phase 1 Foundation (`Item 1` through `Item 18`, `18 / 18` completed on `dev`)
  - Phase 2 Page-by-Page UI Polish (`Page 1` through `Page 15`, merged into `dev`, archived in [`docs/archive/PHASE_2_UI_POLISH_PLAN.md`](docs/archive/PHASE_2_UI_POLISH_PLAN.md))
  - Phase 3 Milestones A (A1-A4), B (B1-B4), and C1 complete: Firebase Auth, Cloud Firestore `africa-south1`, rules/indexes, live hydration with demo fallback toggle, POPIA legal placeholders, real account deletion, live `geolocator` GPS distance sorting, FCM push token sync, Firebase Crashlytics, and live web preview deployed at `https://abe-beauty-sa-6cc5a.web.app`.
  - Wave 0, Phase A, and Phase B (D1-D3 & B1 Admin Overhaul) complete: Wave 1 Safe Deletions #1 to #16, doc archival & `.agents/skills/glossit-egm-gate/` auto-invocation, unified `abe-beauty-sa-6cc5a` project ID + iOS `FirebaseOptions` placeholders, Peach Payments Growth Plan refactor, hourly 30-min chair-fee + 35% cap + R250 floor + Founding 0% fee, 3-line ledger + `payout_batches`, server-authoritative Cloud Functions + `firestore.rules`/`storage.rules` audit, 6-workspace Responsive Admin Portal, `DiscoveryFeedSkeletonGrid`, hardware security adapters (`local_auth`, `image_picker` camera-only, `firebase_storage`, `cloud_functions`, `firebase_app_check`), `ALLOW_DEV_SWITCHER` gate, live `uid` hydration, and `@abe.co.za` / `"Visual Contract"` copy scrub.
  - **Remaining for Milestone E / Phase C-D:** Blaze upgrade + live Cloud Functions deploy, Java-backed Firebase Emulator integration run, live Peach merchant keys & written payout fee, `glossit.co.za` custom domain + Auth emails, Google & Apple SSO, lawyer-approved POPIA/Addendum copy, Founding CPT/JHB supply onboarding, and physical Android/iOS device QA.
- **Locked Launch Decisions (`ops/EGM_FINDINGS_LOG.md` & `ops/NOTEBOOKLM_RESEARCH_SYNTHESIS.md`):**
  - **Payments:** **Peach Payments (Growth Plan)** only (Card, Instant EFT, Apple/Google/Capitec Pay, Thursday `realtime-eft` batch payouts). Paystack, second gateways, and PayJustNow BNPL are deferred to post-launch v1.1+.
  - **Pricing & Chair Fee:** **R250** global catalogue floor; **hourly chair-use rate (pro-rated in 30-minute blocks)** with `Chair Fee <= 35% of Look Price`; Founding Artist **0%** fee on first 3 bookings (15% thereafter); 3-line Firestore ledger.
  - **Cancellations & Deferred Scope:** Phase 1 client cancellation credits **100%** to closed-loop Glossit Wallet before the 15-minute no-show cutoff. `StockUpStore`, full in-house `SalonPOS`, and Instant Cash-Out are deferred post-launch.

---

## 2. Installed Project Skills (`.agents/skills/`)
All agents working in this workspace have direct access to these installed local skills:
- **Engineering Minimalism & Quality Gates:**
  - `.agents/skills/ponytail/SKILL.md` & `.agents/skills/ponytail-review/SKILL.md` (Lean implementation and diff review)
  - `.agents/skills/glossit-egm-gate/SKILL.md` (Auto-invoked EGM drift/review/audit router spawning read-only Goldfish personas)
- **UI & Anti-AI Design:**
  - `.agents/skills/abe-anti-ai-design/SKILL.md` (Glossit Warm Luxury Design System + UK/SA English rules)
  - `.agents/skills/ui-ux-pro-max/SKILL.md`, `.agents/skills/design-system/SKILL.md`, `.agents/skills/ui-styling/SKILL.md`, `.agents/skills/brand/SKILL.md`, `.agents/skills/design/SKILL.md`, `.agents/skills/banner-design/SKILL.md`, `.agents/skills/slides/SKILL.md`
- **Security & Anti-Fraud:**
  - `.agents/skills/abe-security-auditor/SKILL.md` (Closed-Loop Wallet, Strict Venue-Only, 4-Digit PIN + Biometrics, Live Camera Lock, Peach webhooks)
  - Built-in `firestore-rules-author` subagent & `firebase-security-rules-auditor` skill
- **Multi-Task & State Sync:**
  - `.agents/skills/abe-state-handoff/SKILL.md`
  - `.agents/skills/abe-jules-delegation/SKILL.md` (Antigravity `invoke_subagent` delegation)

---

## 3. Repository & Directory Map
*(Canonical cold-start directory in [`docs/WORKSPACE_INDEX.md`](docs/WORKSPACE_INDEX.md).)*
- `PROJECT_CONTEXT.md` & `AGENTS.md`: Master business model, non-negotiable invariants, and pre-flight skill routing.
- `PHASE_3_LAUNCH_PLAN.md`: Active Wave 0 + Phases A to D launch checklist.
- `ROADMAP_AQEELAH.md` & `AQEELAH_GROWTH_GUIDE.md`: Aqeelah's CPT founder roadmap and growth playbook (keep all 18 of Aqeelah's `[ ]` checkboxes untouched).
- `ops/`: Ground ops playbooks, Certified Pro rubric, Empty Chair Salon Pitch, NotebookLM research, EGM findings log, Peach launch guide, and Rio's side-ops tracker.
- `brand/`: Locked **Glossit** identity (`BRAND_GUIDELINES.md`, Icon 01 & wordmark masters, prototypes, archived `explorations/`).
- `founder-hub/`: Standalone nested Git repo (`simmico/ABE`) for Rio & Aqeelah's hub (`index.html`, `concept.html`, `data/*.json`).
- `docs/archive/`: Read-only historical Stage 0-5 logs (`chats/`, `ROADMAP_TECH.md`, `PHASE_2_UI_POLISH_PLAN.md`, legacy Blueprint PDF).
- `abe_app/`, `functions/`, `public-site/`: Flutter app, Cloud Functions v2 (`africa-south1`), and Firebase Hosting static site.

---

## 4. Completed Architecture & Database Log
*(Updated as milestones are completed)*
- [x] **Founder Hub (`founder-hub/`):** Built for local and Firebase Hosting use (Cloudflare Pages config removed; Firebase Hosting is the sole web host).
- [x] **Brand & Launch Splash (`brand/`, `GlossitSplashScreen`):** Locked **Glossit** brand identity (Brush Cursive `Glossit` on Soft Blush Icon 01), bundled `AlexBrush-Regular.ttf`, exported Icon 01 PNGs (Web, Android, iOS), wired the right-handed 5-shade tonal manicure animated splash screen into `abe_app/lib/main.dart`, and deployed live on Firebase Hosting (`https://abe-beauty-sa-6cc5a.web.app`).
- [x] **Items 1-18 Foundation (Archived in `docs/archive/ROADMAP_TECH.md`):** Initialised `abe_app/`, `functions/`, `public-site/`, UAC matrix, venue-only booking flow, biometric + 4-digit PIN start lock, live camera completion lock, closed-loop wallet, Admin Command Centre, and E2E tests.
- [x] **Wave 0 (Hygiene, Docs Consolidation & Auto-Invocation):** Executed Wave 1 Safe Deletions #1 to #15 (removing stale `abe_app/firestore.rules`, Cloudflare configs, `admin-seeder.html`, dead widgets/routes/constants, `cupertino_icons`, duplicate brand asset), archived Stage 0-5 docs to `docs/archive/`, moved `RIO_PAYMENTS_AND_LAUNCH_GUIDE.md` to `ops/`, created `docs/WORKSPACE_INDEX.md` and `.agents/skills/glossit-egm-gate/SKILL.md`, and synced `AGENTS.md`, active docs, `ops/`, and `founder-hub/` (leaving Aqeelah's checkboxes untouched).
- [x] **Phase A (Architecture Lock, Peach Payments Growth Plan, 3-Line Ledger, Cloud Functions & Rules):** Unified Firebase project ID (`abe-beauty-sa-6cc5a`) across configs, added iOS `FirebaseOptions` placeholders, removed Paystack/PayJustNow active defaults in favour of `PeachPaymentsGatewayAdapter` + `peachWebhook`, implemented hourly chair-use fees (30-min blocks) + `Chair Fee <= 35%` guard + R250 floor + Founding Artist 0% fee + NotebookLM add-on defaults + 3-line ledger (`platformFee`, `salonChairFee`, `artistNet`) + `payout_batches`, implemented server-authoritative Cloud Functions (`createCheckoutSession`, `verifyAppointmentStartLock`, `completeAppointmentAndSettle`, `cancelBooking`, `resolveDispute`, `runWeeklyPayoutBatch`, scheduled FCM reminders, EGM-07 collusion checks, 15-min no-show cutoff), fixed `saveUserProfile` and `firestore.indexes.json`, and hardened `firestore.rules` + `storage.rules` via `firestore-rules-author` and `firebase-security-rules-auditor`. Verified via `flutter analyze` (`0` issues), `flutter test` (`194/194`), `functions` `npm test` (`11/11`), and `public-site` `node --test test/public_site.test.mjs` (`2/2`).
- [x] **Phase B (6-Workspace Admin Overhaul, Hardware Security Locks & Live `uid` Hydration):** Rebuilt `MasterAdminCommandCentreScreen` into 6 responsive workspaces (`Overview & Finance`, `Artists & Auditions`, `Salons & Chairs`, `Looks & Moderation`, `Disputes, Cancellations & Safety`, `Vouchers, Team & Access`), retired `DisputeSupportQueueScreen` (Wave 1 #16), wired `DiscoveryFeedSkeletonGrid`, integrated `local_auth`, `image_picker` (camera-only completion), `firebase_storage`, `cloud_functions`, and `firebase_app_check` (default `requireBiometric: true`, `MainActivity.kt` `FlutterFragmentActivity`), gated `ALLOW_DEV_SWITCHER`, replaced hardcoded demo IDs with live `uid` hydration + tech profile persistence, and scrubbed `@abe.co.za`, mojibake, and `"Visual Contract"` UI copy.
