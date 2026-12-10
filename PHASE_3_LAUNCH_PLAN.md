# PHASE_3_LAUNCH_PLAN.md: Glossit Firebase Backend, Admin Console & Soft Launch Roadmap

> **Active Working Document (Single Source of Truth for Next Chat):**
> All Phase 1 foundation items (`Item 1` to `Item 18`) and Phase 2 UI Polish (`Page 1` to `Page 15`) are **completed and merged into `dev`**.
> Current working branch: **`feat/firebase-backend`** (`0` analyser issues, `169/169` Flutter tests passing).

---

## 1. Quick Context Handoff (Read First in New Chat)
- **Founders:** **Aqeelah** (Brand, Quality, CPT Ops) and **Rio** (Engineering, Architecture, JHB Ops).
- **Hosting Platform:** **Firebase Hosting only** (`https://abe-beauty-sa-6cc5a.web.app`, target `hosting:web-dashboards`). Cloudflare Pages is not used.
- **Locked Brand Name & Rollout:** **Glossit** (formerly working title ABE). Full codebase (`abe_app/`, `public-site/`, `founder-hub/`, `functions/`, docs), bundled `AlexBrush-Regular.ttf`, Icon 01 PNGs (Web, Android, iOS), `GlossitSplashScreen`, and Brush Cursive logo spots (Splash, Welcome/Sign-In, Explore AppBar) are live on Firebase Hosting. See `brand/BRAND_GUIDELINES.md` for the visual spec and `abe_app/lib/core/config/brand_config.dart` for app tokens.
- **Firebase Project (Spark Free Plan, R0/month):**
  - Account: `riolyng@gmail.com`
  - Project ID: **`abe-beauty-sa-6cc5a`** (Project Number: `168662738371`)
  - Web App ID: `1:168662738371:web:fa630c2f563d991b948976`
  - Android App ID: `1:168662738371:android:df4793894d49f01d948976` (package `co.za.abe.abe_app`)
  - CLI rule: Always use `npx -y firebase-tools@latest` (never naked `firebase`).
- **Locked-In Rules (`AGENTS.md`):**
  - UK / South African English only, **zero em-dashes**, zero AI cliches, zero `"Visual Contract"` in user-facing UI strings.
  - **Ponytail Mode (`full`):** Smallest complete change, reuse existing code, zero unneeded abstractions/dependencies.
  - **Firestore Rules:** Always delegate any edits to `firestore.rules` to the `firestore-rules-author` subagent.
  - **Phase 1 Cancellation Policy:** 100% credited to Client Wallet (0% client fee; quiet background serial-cancellation monitor). Nail artists get 3 free cancellations per 90 days before review.
  - **Temporary Dev Switch:** Top-right `Switch` icon (`Key('dev_switch_view_button')`) is for testing only and **must be removed before production release**.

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

### Milestone D: Cloud Storage, Automation & Live Payments (Blaze Plan + Merchant Keys)
- [ ] **D1. Firebase Storage (Real Nail Photography):**
  - Upgrade to Firebase Blaze (pay-as-you-go with free tier) and upload portfolio looks, live completion camera photos, and dispute photos to Cloud Storage instead of placeholder URLs.
- [ ] **D2. Cloud Functions (`functions/`):**
  - Deploy server-side payment webhooks, closed-loop wallet ledger writes, automated cancellation credits, and scheduled reminder push notifications.
- [ ] **D3. South African Payment Gateway & Artist Payouts:**
  - Plug in live **Paystack** or **Peach Payments** API keys once merchant approval is ready.
  - Handle Nail Artist SA bank details / KYC and weekly ZAR payout splits directly via the payment gateway API (subaccounts / transfer recipients).

### Milestone E: Final Branding, SSO & App Store Launch
- [ ] **E1. Custom Domain & Branded Auth Emails:**
  - Connect the production **Glossit** custom domain and configure Firebase Auth email templates with the locked Glossit branding (`brand/BRAND_GUIDELINES.md`).
- [ ] **E2. Google & Apple SSO:**
  - Enable **Google Sign-In** and **Sign in with Apple** once the Apple Developer account is active (satisfies App Store requirement to offer Apple SSO alongside Google SSO).
- [ ] **E3. Pre-Launch Cleanup & Device QA:**
  - Remove temporary top-right **`Switch`** button (`Key('dev_switch_view_button')`).
  - Replace POPIA legal placeholders with lawyer-approved Privacy Policy and Terms of Service.
  - End-to-end physical device QA on Android and iOS (live camera completion lock, GPS, push notifications, real R1 test booking) -> Google Play & Apple App Store submission.

---

## 3. Deferred & Physical QA Verification Checklist (Consolidated A3-B3 & Pre-Launch)

### Completed in This Batch (Software & Live Spark-Plan Checks)
- [x] Custom Firestore `commercial_venues` `latitude` and `longitude` hydration into `_venueCoords` Haversine distance sorting (verified by unit/widget tests and live `commercial_venues/venue_cpt_seapoint_01` read).
- [x] Live Firestore `bookings` write passing `firestore.rules` once a verified commercial venue (`venue_cpt_seapoint_01`) is seeded (and invalid/unverified venue booking rejected with `PERMISSION_DENIED`).

### Remaining Deferred & Physical QA Items (Must Stay Checked Off Before Store Launch)
- [ ] **A4 Live Auth Deletion & Re-Auth QA:** Test live Firebase Auth + `users/{uid}` deletion (including `requires-recent-login` password re-authentication) with a disposable account on physical device / web preview.
- [ ] **A4 / E3 Lawyer-Approved POPIA Copy:** Replace draft POPIA Privacy Policy and Terms of Service copy in `LegalDocumentScreen` with lawyer-approved legal text.
- [ ] **B1 / E3 Physical Device GPS & Custom Coordinates:** Verify `geolocator` runtime permission prompt, real device GPS coordinates, CPT/JHB city auto-detection, and live custom venue distance badges on physical Android and iOS devices.
- [ ] **B2 / E3 Physical Device Push Delivery:** Verify real FCM push notification token registration and foreground/background delivery on physical Android and iOS devices (APNs + FCM).
- [ ] **B2 Optional Web Push VAPID Key:** Configure `vapidKey` in `PushNotificationService` if browser push notifications are enabled post-preview.
- [ ] **B2 / D2 Automated Reminders, WhatsApp & Email:** Deploy scheduled 24h/2h appointment reminders, WhatsApp alerts, and transactional emails in `functions/` after upgrading to Blaze plan.
- [ ] **B3 / E3 Android Release Crashlytics Check:** Run `flutter build apk --release --flavor prod` and confirm non-fatal/test crash reporting appears in Firebase Crashlytics console.
- [ ] **B3 / E3 iOS Crashlytics & `GoogleService-Info.plist`:** Add `GoogleService-Info.plist` and Xcode Crashlytics dSYM upload run-script phase on macOS/Xcode.
- [ ] **E3 Pre-Launch Cleanup & E2E Device QA:** Remove temporary `Key('dev_switch_view_button')` and run end-to-end physical R1 test booking + 4-digit PIN + biometric start lock + live camera completion lock QA.

---

## 4. Recommended Opening Prompt for Your New Chat
> Read `AGENTS.md`, `DEV_STATE.md`, `PHASE_3_LAUNCH_PLAN.md`, and `.agents/skills/ponytail/SKILL.md`. We are on branch `feat/firebase-backend` (`0` analyzer issues, `166/166` tests passing, project `abe-beauty-sa-6cc5a`). Milestones A (A1-A4), B (B1-B4), and C1 (Founder Admin Console + live web preview at `https://abe-beauty-sa-6cc5a.web.app`) are complete. Let's begin **Milestone D1** (Firebase Storage for real nail photography) or support live artist/studio onboarding tests on `https://abe-beauty-sa-6cc5a.web.app`.
