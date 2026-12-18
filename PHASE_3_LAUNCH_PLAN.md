# PHASE_3_LAUNCH_PLAN.md: Glossit Firebase Backend, Admin Console & Soft Launch Roadmap

> **Active Working Document (Single Source of Truth for Soft Launch):**
> All Phase 1 foundation items (`Item 1` to `Item 18`), Phase 2 UI Polish (`Page 1` to `Page 15`), **Wave 0 (Hygiene, Docs & Auto-Invocation)**, **Phase A (Architecture Lock, Peach Payments Growth Plan, 3-Line Ledger, Cloud Functions & Rules Hardening)**, and **Phase B (6-Workspace Admin Overhaul, Hardware Security Locks & Live `uid` Hydration)** are **completed on `dev`** (software, rules audit, and unit/widget/contract suites).
> Current working branch: **`dev`** (`0` analyser issues, `258/258` Flutter tests, `14/14` Cloud Functions unit/contract tests + live emulator integration suite, `6/6` Public Site tests; Prompt 2 Blaze deploy 100% live for `firestore:rules`, `firestore:indexes`, `storage.rules` on `gs://abe-beauty-sa-6cc5a.firebasestorage.app` in `US-EAST1`, all `13` Cloud Functions v2 on `nodejs22`, and 1-day `gcf-artifacts` cleanup policies in `africa-south1` + `europe-west1`; Prompt 3 repo deliverables complete; Prompt 4 `founder-hub/` sync + `public-site/` live Hosting deploy complete; Prompt 5 offline Peach Checkout V2 / webhook / `realtime-eft` API alignment complete, with live Peach secrets & dry run paused pending Peach Payments account onboarding; Prompt 6 release prep complete: `app-prod-release.apk` built cleanly with `ALLOW_DEV_SWITCHER=false`, iOS bundle ID aligned to `co.za.abe.abe_app`, `ops/GLOSSIT_IOS_AND_STORE_RELEASE_GUIDE.md` added, and `LegalDocumentType.partnerSalonAddendum` wired pending lawyer POPIA sign-off). Target soft launch: **late February to March 2027**.

---

## 1. Quick Context Handoff (Read First in New Chat)
- **Founders:** **Aqeelah** (Brand, Quality, CPT Ops) and **Rio** (Engineering, Architecture, JHB Ops).
- **Hosting Platform:** **Firebase Hosting only** (`https://abe-beauty-sa-6cc5a.web.app`, target `hosting:web-dashboards`). Cloudflare Pages is not used.
- **Locked Brand Name & Rollout:** **Glossit** (formerly working title ABE). Full codebase (`abe_app/`, `public-site/`, `founder-hub/`, `functions/`, docs), bundled `AlexBrush-Regular.ttf`, Icon 01 PNGs (Web, Android, iOS), `GlossitSplashScreen`, and Brush Cursive logo spots (Splash, Welcome/Sign-In, Explore AppBar) are live on Firebase Hosting. See `brand/BRAND_GUIDELINES.md` for the visual spec and `abe_app/lib/core/config/brand_config.dart` for app tokens.
- **Firebase Project (Blaze Plan Active, $300 Google Cloud Credit):**
  - Account: `riolyng@gmail.com`
  - Project ID: **`abe-beauty-sa-6cc5a`** (Project Number: `168662738371`)
  - Web App ID: `1:168662738371:web:fa630c2f563d991b948976`
  - Android App ID: `1:168662738371:android:df4793894d49f01d948976` (package `co.za.abe.abe_app`)
  - Regions & Runtime: Firestore + HTTP/Callable Cloud Functions v2 in **`africa-south1`** (Johannesburg); Cloud Scheduler (`onSchedule`) Cloud Functions v2 in **`europe-west1`** (Cloud Scheduler is unsupported in `africa-south1`); runtime **`nodejs22`** (`256 MB`).
  - Secret Manager (Sandbox Placeholders Preserved): `PEACH_WEBHOOK_SECRET`, `PEACH_ACCESS_TOKEN`, `PEACH_PAYOUT_API_KEY` (v1 sandbox placeholders; live Peach keys happen in Milestone E / Prompt 5).
  - CLI rule: Always use `npx -y firebase-tools@latest` (never naked `firebase`).
- **Locked-In Rules (`AGENTS.md`):**
  - UK / South African English only, **zero em-dashes**, zero AI cliches, zero `"Visual Contract"` in user-facing UI strings.
  - **Ponytail Mode (`full`):** Smallest complete change, reuse existing code, zero unneeded abstractions/dependencies.
  - **Firestore Rules:** Always delegate any edits to `firestore.rules` to the `firestore-rules-author` subagent.
  - **Phase 1 Cancellation & Anti-Gaming (EGM-07):** 100% credited to Client Wallet before the 15-minute no-show cutoff (0% client fee; serial cancellations and repeat client-artist loops tracked quietly for Admin). Past 15 minutes, self-service refund is blocked and routed to Admin review. Nail artists get 3 free cancellations per 90 days before review. Enforce unique verified client cards/devices on first-booking promos and Founding 0% bookings.
  - **Pricing & Chair-Fee Guards:** R250 global catalogue floor; Partner Salon chair-use rate priced per 30 minutes (recommended R30 to R48 per 30 min, stored as `hourlyChairRateCents = halfHourRate * 200`) with `Chair Fee <= 35% of Look Price`; Founding Artist 0% fee on first 3 bookings (15% thereafter); 3-line Firestore ledger + Thursday `realtime-eft` batch payouts via **Peach Payments (Growth Plan)**. Sample venue seeds include 5 CPT and 5 JHB commercial venues.
  - **Temporary Dev Switch:** Top-right `Switch` icon (`Key('dev_switch_view_button')`) must be gated behind `--dart-define=ALLOW_DEV_SWITCHER=true` (disabled in production release builds).

---

## 2. Phase 3 Checklist (Ordered by Execution)

### Milestone A: Core Firebase Backend (Free Spark Plan, R0)
- [x] **A1. Firebase Auth & SDK Setup:** Enabled Email/Password Auth on `abe-beauty-sa-6cc5a`, generated `abe_app/lib/firebase_options.dart` and `abe_app/android/app/google-services.json`, wired `FirebaseBackendService` into `main.dart` and `WelcomeAuthScreen`.
- [x] **A2. Provision Cloud Firestore & Deploy Security Rules:**
  - Created `(default)` Cloud Firestore database in **`africa-south1` (Johannesburg)** on `abe-beauty-sa-6cc5a`.
  - Deployed `firestore.rules` and `firestore.indexes.json` successfully.
  - Aligned `FirebaseBackendService` `users/{uid}` and `visual_contract_items/{id}` payloads with strict `firestore.rules` schema.
- [x] **A3. Live Firestore Read/Write Hydration:**
  - Load published nail looks (`visual_contract_items`), commercial studios/partner salons (`commercial_venues`), and user bookings (`bookings`) from Firestore on login/startup, with a toggleable fallback to demo seed data until real artists are onboarded.
  - Aligned booking creates and cancellation status updates to `firestore.rules` (`ValidatedBookingPayload` + `updateBookingStatus`) and wired a `Demo Seed Fallback` switch into the testing view switcher.
- [x] **A4. POPIA Legal Placeholders & Real Account Deletion:**
  - Added draft **POPIA Privacy Policy** and **Terms of Service** screen (`LegalDocumentScreen`, marked clearly as pending legal review) linked from `WelcomeAuthScreen` and `AccountProfileScreen`.
  - Wired **Delete Account** in `AccountProfileScreen` -> Personal Details to delete `users/{uid}` and Firebase Auth account (with password re-authentication prompt when Firebase requires a recent login), and deployed `allow delete: if isOwner(userId) && isActiveUser();` in `firestore.rules`.

### Milestone B: Live Device Features & Founder Preview (Free Spark Plan, R0)
- [x] **B1. Live GPS Distance Sorting (`geolocator`):**
  - Added `geolocator`, Android/iOS location permissions, and `DeviceLocationService` (`resolveCurrentLocation`, `detectLaunchCity`, `haversineKm`).
  - Wired `DiscoveryFeedScreen` and `AbeApp` to compute real `~X km` venue distances and auto-detect CPT vs JHB on startup, with a clean fallback to the user's Preferred City if GPS is denied or unavailable.
- [x] **B2. Push Notifications (Firebase Cloud Messaging):**
  - Added `firebase_messaging`, Android `POST_NOTIFICATIONS` permission, `PushNotificationService` (`register()` / `onRegistered` / `onMessage`), and `saveFcmToken` on `users/{uid}` synced with the Profile **Booking Reminders** toggle and cleared on sign-out.
  - Updated `firestore.rules` `isValidUser` to allow optional `fcmToken` (0..512 clean chars) and `bookingRemindersEnabled` (bool). *(WhatsApp and transactional Email APIs deferred to post-launch).*
- [x] **B3. Crash Reporting (Firebase Crashlytics):**
  - Added `firebase_crashlytics` (`^6.1.0`), wired `com.google.gms.google-services` + `com.google.firebase.crashlytics` Gradle plugins for Android, and built `CrashReportingService` (`!kIsWeb` and offline-test safe) hooked into `FlutterError.onError` and `PlatformDispatcher.instance.onError` with anonymous UID tagging.
- [x] **B4. Shareable Web Preview Deploy (for Aqeelah & Rio):**
  - Built release Flutter web bundle (`flutter build web --release`) and deployed via `npx -y firebase-tools@latest deploy --only firestore:rules,hosting:web-dashboards --project abe-beauty-sa-6cc5a`.
  - Bound `.firebaserc` hosting target `web-dashboards`, updated `web/index.html` CSP for `https:` and `blob:` images, and verified the live preview at `https://abe-beauty-sa-6cc5a.web.app` (HTTP 200).
  - Completed live Firestore verification against seeded `commercial_venues/venue_cpt_seapoint_01` (valid `bookings` write returned HTTP 200, invalid/unverified venue was rejected with `403 PERMISSION_DENIED`, and the temporary test booking and auth user were cleaned up).

### Milestone C: Founder Admin Console Overhaul & Real Artist/Studio Management
- [x] **C1. Rebuild Admin Screens (Backed by Live Firestore):**
  - Rebuilt the Founder Admin Console (`MasterAdminCommandCentreScreen`) as a clean 6-tab console backed directly by Cloud Firestore (`abe-beauty-sa-6cc5a`) via `FirebaseBackendService` and `AdminCommandService`:
    - **Overview & Global Demo Mode Switch:** Live platform summary and global `app_config/runtime_flags` toggle to hide demo seed data once real CPT and JHB artists and studios are live.
    - **Artists:** Add, approve, edit, suspend, apply tier fast-track overrides, and review location move requests (paired with `AccountProfileScreen` location move request picker).
    - **Studios & Partner Salons:** Add, verify, and edit `commercial_venues` records (name, city, suburb, address, GPS `latitude`/`longitude`, operating hours, chair count, and Glossit chair allocation).
    - **Promo Vouchers:** Create and revoke single-use-per-account, non-stackable promo codes.
    - **Disputes:** Resolve 3-photo disputes on the Spark plan without client-side wallet writes.
    - **Team & Access:** Staff UAC permission matrix and audit log aligned with signed-in staff UIDs in `main.dart`.
  - Wired custom Firestore `commercial_venues` `latitude` and `longitude` into `DiscoveryFeedScreen` `_venueCoords` (via `verifiedVenues` and `didUpdateWidget`) for live Haversine distance sorting.
  - Updated `firestore.rules` (following `firestore_rules_creation` and `firebase_security_rules_auditor` governance) for `commercial_venues`, `tech_profiles`, `location_move_requests`, and `app_config/runtime_flags`.

### Wave 0 & Phase A-D Soft-Launch Execution (Dec 2026 to Feb/March 2027)
*(Audit findings `EGM-15` to `EGM-27` in `ops/EGM_FINDINGS_LOG.md` sequenced into the final soft-launch phases below.)*

- [x] **Wave 0 (Hygiene, Docs Consolidation & Auto-Invocation):**
  - Executed Wave 1 Safe Deletions #1 to #15 (`abe_app/firestore.rules`, Cloudflare `wrangler`/`_headers`/`_worker` files, `public-site/admin-seeder.html`, dead Dart widgets/routes/constants, `cupertino_icons`, duplicate brand image) and updated coupled tests.
  - Archived historical docs (`PHASE_2_UI_POLISH_PLAN.md`, `ROADMAP_TECH.md`, `chats/`, legacy PDF) into `docs/archive/`, moved `RIO_PAYMENTS_AND_LAUNCH_GUIDE.md` into `ops/`, created `docs/WORKSPACE_INDEX.md` + `.agents/skills/glossit-egm-gate/SKILL.md`, and synced active `.md` docs, `founder-hub/`, and `ops/` git tracking.

### Milestone D / Phase A-B: Architecture Lock, Peach Payments, 6-Workspace Admin & Hardware Locks
- [x] **D1 / Phase B2. Hardware Security Locks & Firebase Storage (Real Nail Photography):**
  - Added `local_auth`, `image_picker` (`ImageSource.camera` only on completion), `firebase_storage`, `cloud_functions`, and `firebase_app_check` to `abe_app/pubspec.yaml` (`MainActivity.kt` updated to `FlutterFragmentActivity`); removed `requireBiometric: false` in `main.dart` (default `true`) and wired `LocalAuthBiometricAdapter`, `ImagePickerCameraAdapter`, `FirebaseStorageCompletionPhotoUploadGateway`, and `AppCheckAndRemoteConfigService`.
  - Wired Cloud Storage uploads for portfolio looks, live completion camera photos, and dispute photos; updated `storage.rules` to use Firestore cross-service staff UAC lookup (`users/{uid}.uacGroupId`) instead of custom token claims. *(Physical Android/iOS camera and biometric QA remains in Section 3).*
- [x] **D2 / Phase A. Architecture Lock, 3-Line Ledger, Cloud Functions & Rules Hardening:**
  - Unified Firebase project ID (`abe-beauty-sa-6cc5a`) across `.firebaserc`, `firebase.json`, `app_environment.dart`, `public-site/js/app.js`, `abe_app/web/index.html`, and iOS `firebase_options.dart` (using documented `GoogleService-Info.plist` placeholders until macOS download).
  - Implemented hourly chair-use rate (30-min pro-rated blocks), `Chair Fee <= 35% of Look Price` guard, R250 catalogue floor, Founding Artist 0% fee (first 3 bookings), NotebookLM-verified add-on defaults (`booking_modifier.dart`), and 3-line ledger + `payout_batches`.
  - Implemented server-authoritative Cloud Functions (`createCheckoutSession`, `verifyAppointmentStartLock`, `completeAppointmentAndSettle`, `cancelBooking`, `resolveDispute`, `runWeeklyPayoutBatch`, scheduled FCM reminder dispatcher, EGM-07 anti-collusion device/card checks, 15-min no-show cutoff) verified by `14/14` unit/contract tests and `14/14` live Java-backed emulator integration tests (`functions/test/emulator.integration.test.js`), fixed `saveUserProfile` create-vs-update merge and `firestore.indexes.json`, and hardened `firestore.rules` + `storage.rules` via `firestore-rules-author` and `firebase-security-rules-auditor`. *(All 13 Cloud Functions v2 on `nodejs22`, `firestore.rules`, `firestore.indexes.json`, and `storage.rules` are deployed live to Blaze on `abe-beauty-sa-6cc5a`).*
- [x] **D3 / Phase A2. Peach Payments (Growth Plan) & Weekly Thursday EFT Payouts:**
  - Refactored client and server payment pipeline strictly to **Peach Payments (Growth Plan)** (Card, Instant EFT, Apple/Google/Capitec Pay) + closed-loop Glossit Wallet (`payJustNowBnpl: false`, `stockUpSupplyStore: false`; removed Paystack/PayJustNow active defaults and webhooks) and implemented Thursday `realtime-eft` batch payout service (skipping `53*` Capitec Live Better / GoTyme SME BANV accounts into Admin retry queue). *(Sandbox Peach placeholders v1 are stored in Secret Manager; live Peach merchant credentials `PEACH_ENTITY_ID`/`PEACH_ACCESS_TOKEN`/`PEACH_WEBHOOK_SECRET`/`PEACH_PAYOUT_API_KEY` and written per-payout ZAR fee remain for Phase C/D / Prompt 5).*
- [x] **B1 (Admin Overhaul). 6-Workspace Responsive Admin Portal & Live `uid` Hydration:**
  - Rebuilt `MasterAdminCommandCentreScreen` into the 6-workspace shell (`Overview & Finance`, `Artists & Auditions`, `Salons & Chairs`, `Looks & Moderation`, `Disputes, Cancellations & Safety`, `Vouchers, Team & Access`), retired duplicate `DisputeSupportQueueScreen` (Wave 1 #16), wired `DiscoveryFeedSkeletonGrid`, 12-point Certified Pro rubric, 1-page addendum & reception check-in badges, 3-photo lightbox, live `uid` hydration (replacing hardcoded demo IDs and `TechDashboardSnapshot.demo()`), `AccountProfileScreen` tech profile/extras persistence, and scrubbed `@abe.co.za`, mojibake, and `"Visual Contract"` UI copy.
- [x] **B2 (Client UX & Full-Project Audit Waves A, B & C). All-Role UX Polish, Partner Salon Alignment, Admin Safety Guards & Public Site Hardening:**
  - Redesigned `DiscoveryFeedScreen` and `VisualContractDetailScreen` with artist-grouped swipeable look carousels (real `Image.network` rendering with fallback, right-edge peek, direct-to-tapped-look deep open, price filter chips, clearable filter banner, and fixed Price Breakdown on swipe).
  - Upgraded Client flows (`CheckoutPaymentScreen` confirmation CTA + date/time + disabled Back, `ClientBookingsScreen` 2-step Finished Set + `share_plus` + `url_launcher` directions + Upcoming/Past grouping, `ClientWalletScreen` voucher entry + timestamps + closed-loop note, `AccountProfileScreen` stub removal, `WelcomeAuthScreen`, `RoleCityOnboardingScreen`, `ClientSlotPickerSheet`).
  - Upgraded Nail Artist & Partner Salon flows (`TechPortfolioUploadScreen` My Looks management + Camera/Gallery upload + 35% cap preview, `TechJobsScreen` future bookings + persisted blockouts + 3-line ledger, `NailTechDashboardScreen` tappable cards + Founding 0% progress, `TechStartAppointmentScreen` Gloves Mode selfie fallback + lockout countdown, `TechCompleteAppointmentScreen` zoom + Done CTA, `TechEarningsScreen` 3-line ledger + bank/FICA/Thursday payout, `SalonPartnerPortalScreen` hourly 30-min chair-use rate + 35% cap + `portalService` persistence + walk-in/hours workflows).
  - Hardened all 6 Admin Portal workspaces (tablet search bar, confirmation dialogs & Firestore rollbacks, persisted `Resolve No-Show`, CPT/JHB staff invite, unselected Certified Pro rubric, Looks photo lightbox, SARS CSV copy, keyboard-safe inspector drawer, consistent `cityFilter`) and `public-site/` validation, submit states, anchors, Peach/chair-fee copy, and mobile nav/a11y (`242/242` Flutter tests, `6/6` Public Site tests, `0` analyser issues).

### Milestone E / Phase C-D: Final Branding, SSO, Founding Supply & Soft Launch
- [ ] **E1. Custom Domain & Branded Auth Emails:**
  - Connect the production **Glossit** custom domain (`glossit.co.za`) and configure Firebase Auth email templates with the locked Glossit branding (`brand/BRAND_GUIDELINES.md`).
  - *Prompt 3 repo deliverables complete:* Created `ops/GLOSSIT_AUTH_EMAIL_TEMPLATES.md` (Email Verification, Password Reset, Email Address Change) and `ops/GLOSSIT_CUSTOM_DOMAIN_CHECKLIST.md`; live `glossit.co.za` DNS/SSL setup and Firebase Console template paste remain manual.
- [ ] **E2. Google & Apple SSO:**
  - Enable **Google Sign-In** and **Sign in with Apple** once the Apple Developer account is active (mandatory App Store parity alongside Google SSO).
  - *Prompt 3 repo deliverables complete:* Wired Google Sign-In and feature-flagged Sign in with Apple (`FeatureFlagsService.appleSso` / `ENABLE_APPLE_SSO` defaulting `false`) into `WelcomeAuthScreen` and `FirebaseBackendService` with `abe_app/test/sso_auth_test.dart`; external Firebase Console OAuth and Apple Developer account activation remain manual.
- [ ] **E3. Pre-Launch Cleanup, Founding Supply & Physical Device QA:**
  - Gate `Key('dev_switch_view_button')` behind `--dart-define=ALLOW_DEV_SWITCHER=true` (off in prod).
  - Replace POPIA legal placeholders with lawyer-reviewed Privacy Policy, Terms of Service, and Partner Salon 1-page Addendum.
  - Onboard Founding CPT and JHB artists & Partner Salons via Admin Console, then run end-to-end physical device QA on Android and iOS (live camera completion lock, GPS, push delivery, real R250 Peach test booking, biometric/selfie + 4-digit PIN, 3-line ledger + Thursday batch dry run) -> Google Play & Apple App Store submission -> Phase D hyper-care launch.
  - *Prompt 3 & 6 repo deliverables complete:* Hardened `ALLOW_DEV_SWITCHER` prod guard in `AbeEnvironmentConfig` and `AbeApp` (strictly `false` and `StateError` in `prod`, verified in `abe_app/test/production_release_config_test.dart`), isolated draft POPIA Privacy Policy, Terms of Service, and Partner Salon Addendum sections in `abe_app/lib/features/legal/data/legal_documents_copy.dart` (`isDraftPendingLegalReview = true`) with `LegalDocumentType.partnerSalonAddendum` wired into `LegalDocumentScreen`, `AccountProfileScreen`, and `SalonSettingsScreen` (`abe_app/test/legal_and_account_deletion_test.dart`), aligned iOS `PRODUCT_BUNDLE_IDENTIFIER` to `co.za.abe.abe_app` in `abe_app/ios/Runner.xcodeproj/project.pbxproj`, authored `ops/GLOSSIT_IOS_AND_STORE_RELEASE_GUIDE.md`, and built `abe_app/build/app/outputs/flutter-apk/app-prod-release.apk` (`ALLOW_DEV_SWITCHER=false`); lawyer POPIA sign-off, founding supply onboarding, and physical device QA remain open.

---

## 3. Deferred & Physical QA Verification Checklist (Consolidated A3-B3 & Pre-Launch)

### Completed in This Batch (Software & Live Spark-Plan Checks)
- [x] Custom Firestore `commercial_venues` `latitude` and `longitude` hydration into `_venueCoords` Haversine distance sorting (verified by unit/widget tests and live `commercial_venues/venue_cpt_seapoint_01` read).
- [x] Live Firestore `bookings` write passing `firestore.rules` once a verified commercial venue (`venue_cpt_seapoint_01`) is seeded (and invalid/unverified venue booking rejected with `PERMISSION_DENIED`).
- [x] **Sample Portfolio Photography, 20 Sample Techs, 10 Sample Venues & Per-30-Min Chair Pricing Preview:** Bundled 6 editorial sample nail studio JPGs under `abe_app/assets/sample_looks/` (mapped cleanly via `BrandConfig.localSampleAssetForUrl`), populated **20 sample nail techs (10 CPT + 10 JHB)** with **41 multi-venue looks** spread across **10 commercial venues (5 CPT + 5 JHB)** with real GPS coordinates, switched all user-facing chair-rate UI/copy to **ZAR per 30 minutes** (`R30 to R48/30 min`), and redeployed the refreshed web preview at `https://abe-beauty-sa-6cc5a.web.app`.
- [x] **Local Firebase Emulator Sandbox & Integration Tests (Prompt 1):** Configured `firebase.json` with deterministic `"emulators"` ports (`auth`: 9099, `functions`: 5001, `firestore`: 8080, `storage`: 9199, `ui`: 4000, `singleProjectMode`: true); wired `--dart-define=USE_FIREBASE_EMULATORS=true` in `abe_app` (`10.0.2.2` on Android, `localhost` on Web/Desktop/iOS, rejected in `prod`) connecting Auth, Firestore, Storage, and Functions emulators with unit tests in `abe_app/test/firebase_emulator_config_test.dart`; and ran `14/14` passing live Java-backed emulator integration tests (`functions/test/emulator.integration.test.js` via `npx -y firebase-tools@latest emulators:exec --project abe-beauty-sa-6cc5a --only auth,firestore,storage,functions "npm --prefix functions test"` using OpenJDK 25.0.4.1 at `C:\Program Files\Android\Android Studio\jbr\bin`) verifying venue-only booking enforcement, closed-loop wallet protection + `cancelBooking` refund, 3-line ledger settlement (`peachWebhook` + `verifyAppointmentStartLock` + live camera Storage upload + `completeAppointmentAndSettle`), and staff UAC Storage access.
- [x] **Live Blaze Backend Deploy: Firestore Rules/Indexes & 13 Cloud Functions v2 (Prompt 2):** Upgraded `abe-beauty-sa-6cc5a` to the **Blaze plan** (with **$300 Google Cloud credit**), updated `firebase.json` (`"runtime": "nodejs22"`) and `functions/package.json` (`"engines": { "node": ">=22.0.0" }`), set `SCHEDULER_REGION = 'europe-west1'` in `functions/src/index.js` for Cloud Scheduler triggers, created Secret Manager sandbox placeholders (`PEACH_WEBHOOK_SECRET`, `PEACH_ACCESS_TOKEN`, `PEACH_PAYOUT_API_KEY` v1), and deployed `firestore:rules`, `firestore:indexes`, and all **13 Cloud Functions v2** (`256 MB`, `ACTIVE`) cleanly:
  - `peachWebhook` (`https`, `africa-south1`): `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/peachWebhook`
  - `submitTechApplication` (`https`, `africa-south1`): `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/submitTechApplication`
  - `submitSalonApplication` (`https`, `africa-south1`): `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/submitSalonApplication`
  - `submitWaitlistClaim` (`https`, `africa-south1`): `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/submitWaitlistClaim`
  - `adminSeedFoundingProfile` (`callable`, `africa-south1`): `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/adminSeedFoundingProfile`
  - `createCheckoutSession` (`callable`, `africa-south1`): `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/createCheckoutSession`
  - `verifyAppointmentStartLock` (`callable`, `africa-south1`): `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/verifyAppointmentStartLock`
  - `completeAppointmentAndSettle` (`callable`, `africa-south1`): `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/completeAppointmentAndSettle`
  - `cancelBooking` (`callable`, `africa-south1`): `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/cancelBooking`
  - `resolveDispute` (`callable`, `africa-south1`): `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/resolveDispute`
  - `triggerWeeklyPayoutBatch` (`callable`, `africa-south1`): `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/triggerWeeklyPayoutBatch`
  - `runWeeklyPayoutBatch` (`scheduled`, `0 8 * * 4` `Africa/Johannesburg`, `europe-west1`): `https://europe-west1-abe-beauty-sa-6cc5a.cloudfunctions.net/runWeeklyPayoutBatch`
  - `dispatchScheduledReminders` (`scheduled`, `every 15 minutes`, `europe-west1`): `https://europe-west1-abe-beauty-sa-6cc5a.cloudfunctions.net/dispatchScheduledReminders`
  - **1-Minute Cost Guard Steps (Run by Rio in Cloud Shell or Local CLI to Protect $300 Credit):**
    1. **Artifact Registry 1-Day Auto-Cleanup Policy (`gcf-artifacts` in `africa-south1` and `europe-west1`):**
       - *Option A (Firebase CLI from PowerShell, fastest):*
         - `npx -y firebase-tools@latest functions:artifacts:setpolicy --project abe-beauty-sa-6cc5a --location africa-south1 --days 1 --force`
         - `npx -y firebase-tools@latest functions:artifacts:setpolicy --project abe-beauty-sa-6cc5a --location europe-west1 --days 1 --force`
       - *Option B (`gcloud` CLI in Google Cloud Shell `https://shell.cloud.google.com`):*
         ```bash
         cat <<'EOF' > cleanup-policy.json
         [
           {
             "name": "delete-gcf-images-after-1-day",
             "action": { "type": "Delete" },
             "condition": { "tagState": "ANY", "olderThan": "86400s" }
           }
         ]
         EOF
         gcloud artifacts repositories set-cleanup-policies gcf-artifacts --project=abe-beauty-sa-6cc5a --location=africa-south1 --policy=cleanup-policy.json --no-dry-run
         gcloud artifacts repositories set-cleanup-policies gcf-artifacts --project=abe-beauty-sa-6cc5a --location=europe-west1 --policy=cleanup-policy.json --no-dry-run
         gcloud artifacts repositories list-cleanup-policies gcf-artifacts --project=abe-beauty-sa-6cc5a --location=africa-south1
         gcloud artifacts repositories list-cleanup-policies gcf-artifacts --project=abe-beauty-sa-6cc5a --location=europe-west1
         ```
    2. **Verify $5 Billing Budget Alert:**
       - Run in Cloud Shell (`gcloud` CLI):
         ```bash
         gcloud billing projects describe abe-beauty-sa-6cc5a
         gcloud billing accounts list
         gcloud billing budgets list --billing-account=YOUR_BILLING_ACCOUNT_ID
         ```
       - Confirm in Google Cloud Console (`Billing` -> `Budgets & alerts`) that a **$5** budget alert (50% / 90% / 100% threshold rules) targets `abe-beauty-sa-6cc5a` and notifies `riolyng@gmail.com`.

- [x] **Prompt 3: SSO Wiring, Release Guards, POPIA Isolation, Auth Email Templates & Custom Domain Checklist (`dev`):**
  - Wired Google Sign-In (`GoogleAuthProvider`) and feature-flagged Sign in with Apple (`AppleAuthProvider`, `FeatureFlagsService.appleSso` / `AbeRemoteConfigKeys.appleSso` / `ENABLE_APPLE_SSO` defaulting `false`) into `FirebaseBackendService` and `WelcomeAuthScreen` with `abe_app/test/sso_auth_test.dart` (`isNewUser` onboarding handoff and OAuth error mapping).
  - Hardened `ALLOW_DEV_SWITCHER` production release guards in `AbeEnvironmentConfig` (`StateError` if enabled in `prod`, `isDevSwitcherAllowed`) and `AbeApp` (`envConfigOverride`, `_allowDevSwitcher` forced `false` in `prod`), verified in `abe_app/test/production_release_config_test.dart`.
  - Isolated POPIA Privacy Policy and Terms of Service copy into `abe_app/lib/features/legal/data/legal_documents_copy.dart` (`LegalDocumentsCopy.isDraftPendingLegalReview`) for a 1-file lawyer swap, verified in `abe_app/test/legal_and_account_deletion_test.dart`.
  - Created `ops/GLOSSIT_AUTH_EMAIL_TEMPLATES.md` (Email Address Verification, Password Reset, Email Address Change matching `brand/BRAND_GUIDELINES.md` and `support@glossit.co.za`) and `ops/GLOSSIT_CUSTOM_DOMAIN_CHECKLIST.md` (`glossit.co.za` / `www.glossit.co.za` / optional `app.glossit.co.za` DNS, SSL, Firebase Auth Authorised Domains, CSP, and Peach return URLs).
  - Integrated `abe_app` verification: `flutter analyze` (`0` issues), `flutter test` (`257/257` passing, `+11` new tests).

- [x] **Prompt 6: Release Build Prep, iOS Runbook & Partner Salon Addendum Wiring (`dev`):**
  - Aligned `abe_app/ios/Runner.xcodeproj/project.pbxproj` `PRODUCT_BUNDLE_IDENTIFIER` from `co.za.abe.abeApp` to `co.za.abe.abe_app` (`Runner`) and `co.za.abe.abe_app.RunnerTests` (`RunnerTests`) while preserving `DEBUG_INFORMATION_FORMAT = "dwarf-with-dsym"`.
  - Created `ops/GLOSSIT_IOS_AND_STORE_RELEASE_GUIDE.md` covering macOS `GoogleService-Info.plist` setup, `DefaultFirebaseOptions.ios` sync, Xcode Signing & Capabilities (`Push Notifications`, `Background Modes` remote notifications, `Sign in with Apple`, `REVERSED_CLIENT_ID` URL scheme), APNs `.p8` upload, SPM Crashlytics dSYM Run Script, `ExportOptions.plist`, Android SHA-1/SHA-256 registration (Play Integrity + Google Sign-In), `key.properties`, QA APK, and Play Store `.aab` builds.
  - Added `LegalDocumentType.partnerSalonAddendum` and `LegalDocumentsCopy.partnerSalonAddendumSections` (preserving `isDraftPendingLegalReview = true` until formal lawyer-approved POPIA Privacy Policy, Terms of Service, and Partner Salon Addendum copy is supplied), and wired links from `AccountProfileScreen` and `SalonSettingsScreen`.
  - Built `abe_app/build/app/outputs/flutter-apk/app-prod-release.apk` (`--release --flavor prod --dart-define=ALLOW_DEV_SWITCHER=false`) and verified `flutter analyze` (`0` issues), `flutter test` (`258/258` passing), `public-site` `node --test test/public_site.test.mjs` (`6/6` passing), and `functions` `npm test` (`14/14` passing, 1 offline emulator suite skipped).

- [x] **Prompt 2 Storage & Cost-Guard Closure (`abe-beauty-sa-6cc5a`):** Provisioned default Firebase Storage bucket (`gs://abe-beauty-sa-6cc5a.firebasestorage.app`, `US-EAST1` always-free 5 GB tier, production mode), deployed `storage.rules` live (`npx -y firebase-tools@latest deploy --only storage --project abe-beauty-sa-6cc5a`), and applied 1-day Artifact Registry `gcf-artifacts` auto-cleanup policies in both `africa-south1` and `europe-west1` (`firebase functions:artifacts:setpolicy`).
- [x] **Production-First Login Gate & Live Web Redeploy (`dev`):** Converted `abe_app` to land directly on `WelcomeAuthScreen` when signed out (hiding guest browse and `dev_switch_view_button`), switched live Firestore `loadGlobalDemoFallback()` and `_useDemoFallback` defaults to `false`, removed hardcoded demo seed leakage in Client/Tech/Partner Salon/Admin shells, added `admin_sign_out_button` and unified `_handleSignOut()`, verified `flutter analyze` (`0` issues) + `flutter test` (`258/258`), and redeployed `hosting:web-dashboards` (`https://abe-beauty-sa-6cc5a.web.app`) + verified `storage.rules`.

### Remaining Deferred & Physical QA Items (Must Stay Checked Off Before Store Launch)
- [ ] **Prompt 5 Remaining (Paused Pending Peach Payments Account Onboarding):** Offline Peach Payments Growth Plan API alignment (`functions/src/booking/bookingLifecycleHandlers.js`, `functions/src/webhooks/paymentWebhookProcessor.js`, `functions/src/webhooks/signatureVerifier.js`, `functions/src/payouts/payoutBatchHandler.js`, `functions/src/index.js`, `functions/test/functions.test.js`, `14/14` unit/contract tests passing) is complete on `dev`. Once Rio's Peach Payments account/sandbox is active, set `PEACH_ACCESS_TOKEN`, `PEACH_WEBHOOK_SECRET`, and `PEACH_PAYOUT_API_KEY` via `npx -y firebase-tools@latest functions:secrets:set`, set `PEACH_ENTITY_ID`, redeploy `functions`, configure `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/peachWebhook` in the Peach dashboard, and run the live Blaze checkout + Thursday payout dry run.
- [ ] **Billing Budget Alert Verification:** Confirm in Google Cloud Console (`Billing -> Budgets & alerts`) that the `$5` budget alert targets `abe-beauty-sa-6cc5a` and notifies `riolyng@gmail.com`.
- [ ] **A4 Live Auth Deletion & Re-Auth QA:** Pending physical Android device / disposable account verification of live Firebase Auth + `users/{uid}` deletion (including `requires-recent-login` password re-authentication).
- [ ] **A4 / E3 Lawyer-Approved POPIA Copy:** Formal legal review pending; `LegalDocumentType.partnerSalonAddendum` wiring and draft sections are complete with `isDraftPendingLegalReview = true` until lawyer-approved Privacy Policy, Terms of Service, and Partner Salon 1-page Addendum text is supplied.
- [ ] **B1 / E3 Physical Device GPS & Custom Coordinates:** Pending physical Android and iOS devices to verify `geolocator` runtime permission prompt, real device GPS coordinates, CPT/JHB city auto-detection, and live custom venue distance badges.
- [ ] **B2 / E3 Physical Device Push Delivery:** Pending physical Android and iOS devices (plus Apple APNs `.p8` key upload on macOS) to verify real FCM push notification token registration and foreground/background delivery.
- [ ] **B2 Optional Web Push VAPID Key:** Optional post-preview; configure `vapidKey` in `PushNotificationService` if browser push notifications are enabled later.
- [ ] **B2 / D2 Scheduled Reminders Live, WhatsApp & Email Deferred:** `dispatchScheduledReminders` (`every 15 minutes`) and `runWeeklyPayoutBatch` (`0 8 * * 4` `Africa/Johannesburg`) are deployed live in `europe-west1` on Blaze; WhatsApp alerts and transactional Email APIs remain deferred to post-launch.
- [ ] **B3 / E3 Android Release Crashlytics Check:** `abe_app/build/app/outputs/flutter-apk/app-prod-release.apk` built cleanly with `--flavor prod --dart-define=ALLOW_DEV_SWITCHER=false`; pending physical Android device install and Crashlytics console verification.
- [ ] **B3 / E3 iOS Crashlytics & `GoogleService-Info.plist`:** iOS bundle ID `co.za.abe.abe_app` is aligned and macOS runbook is created in `ops/GLOSSIT_IOS_AND_STORE_RELEASE_GUIDE.md`; pending macOS/Xcode execution (`GoogleService-Info.plist`, capabilities, APNs `.p8`, and Crashlytics dSYM Run Script).
- [ ] **E3 Pre-Launch Cleanup & E2E Device QA:** `ALLOW_DEV_SWITCHER` prod guard is active (`false` in prod); pending physical Android/iOS E2E verification (4-digit PIN + biometric start lock, live camera completion lock, Storage upload, and live R250 Peach test booking).

### Post-Launch Enhancements (v1.1+, Deferred Out of Phase 1 Soft Launch)
- [ ] **Partner Salon Google Calendar / iCal 2-Way Bridge (v1.1+):** Add optional 1-click Google Calendar / private iCal sync for Partner Salons so salons already running Fresha, Booksy, or Timely can sync busy blocks and Glossit chair bookings through Google Calendar (zero third-party credential sharing or scraping). Phase 1 launch uses dedicated unstaffed off-peak desks + 1-tap Walk-In Block.
- [ ] **Partner Salon 30-Min Chair Timeline Grid (v1.1+):** Add a multi-chair 30-minute timeline view (chairs across top, 30-min rows down the side) once Partner Salons reach 3+ active Glossit chairs with daily repeat bookings.

---

## 4. Recommended Opening Prompt for Your New Chat
> Read `AGENTS.md`, `docs/WORKSPACE_INDEX.md`, `DEV_STATE.md`, `PHASE_3_LAUNCH_PLAN.md`, and `.agents/skills/ponytail/SKILL.md`. We are on branch `dev` (`0` analyser issues, `258/258` Flutter tests, `14/14` Cloud Functions unit/contract tests + live emulator suite, `6/6` Public Site tests, `app-prod-release.apk` built cleanly, project `abe-beauty-sa-6cc5a` on Blaze with $300 Google Cloud credit). Prompts 1, 2 (fully live including `storage.rules` on `US-EAST1` free tier + 1-day `gcf-artifacts` cleanup policies in `africa-south1` and `europe-west1`), 3, 4, and 6 (`ops/GLOSSIT_IOS_AND_STORE_RELEASE_GUIDE.md`, iOS bundle ID `co.za.abe.abe_app`, `LegalDocumentType.partnerSalonAddendum` wiring with `isDraftPendingLegalReview = true`, `app-prod-release.apk`) are complete on `dev`, and Prompt 5 offline Peach Checkout V2 / webhook / `realtime-eft` payout alignment is committed on `dev`. Pending manual Console/ops steps before store launch: `$5` billing budget alert check, Peach Payments account/sandbox onboarding (then resume Prompt 5 secrets + redeploy + dry run), `glossit.co.za` DNS/SSL + Auth email template paste (`ops/GLOSSIT_AUTH_EMAIL_TEMPLATES.md`, `ops/GLOSSIT_CUSTOM_DOMAIN_CHECKLIST.md`), Apple Developer + macOS Xcode setup (`ops/GLOSSIT_IOS_AND_STORE_RELEASE_GUIDE.md`), lawyer POPIA/Addendum sign-off (noting US Google Cloud Storage cross-border hosting under POPIA Section 72), and physical Android/iOS device QA.
