# DEV_STATE.md: Glossit Living Technical State & Multi-Chat Handoff

> **Purpose:** Every coding chat (`Chat 1` through `Chat 5`) and all Antigravity background subagents read this file first to see what has already been built and update this file whenever a Roadmap Item is completed.

---

## 1. Current Overall Build Status
- **Active Phase:** Phase 3 Launch & Firebase Backend (`abe-beauty-sa-6cc5a`) -> **See [PHASE_3_LAUNCH_PLAN.md](PHASE_3_LAUNCH_PLAN.md) for the active checklist, Firebase details, and new-chat handoff.**
- **Active Branch:** `feat/firebase-backend` (branched from `dev` after merging `ui/page-by-page-polish` at `d19351b`; `0` analyser issues, `169/169` Flutter tests passing)
- **Completed Foundation & UI Polish:**
  - Phase 1 Foundation (`Item 1` through `Item 18`, `18 / 18` completed on `dev`)
  - Phase 2 Page-by-Page UI Polish (`Page 1` through `Page 15`, merged into `dev`, archived in [PHASE_2_UI_POLISH_PLAN.md](PHASE_2_UI_POLISH_PLAN.md))
  - Phase 3 Milestones A (A1-A4), B (B1-B4), and C1 complete: Firebase Auth, Cloud Firestore `africa-south1`, rules/indexes, live hydration with demo fallback toggle, POPIA legal placeholders, real account deletion, live `geolocator` GPS distance sorting (including custom Firestore `commercial_venues` coordinates), FCM push token sync, Firebase Crashlytics, live web preview deployed at `https://abe-beauty-sa-6cc5a.web.app`, and 6-tab Founder Admin Console (`MasterAdminCommandCentreScreen`) + Deferred & Physical QA Verification Checklist tracked in [PHASE_3_LAUNCH_PLAN.md](PHASE_3_LAUNCH_PLAN.md)

---

## 2. Installed Project Skills (`.agents/skills/`)
All agents working in this workspace have direct access to these installed local skills:
- **UI & Anti-AI Design:**
  - `.agents/skills/abe-anti-ai-design/SKILL.md` (Glossit Dusty Rose & Cream Luxury Design System + UK English rules)
  - `.agents/skills/ui-ux-pro-max/SKILL.md` (Searchable UI/UX intelligence database)
  - `.agents/skills/design-system/SKILL.md`
  - `.agents/skills/ui-styling/SKILL.md`
  - `.agents/skills/brand/SKILL.md`
- **Security & Anti-Fraud:**
  - `.agents/skills/abe-security-auditor/SKILL.md` (Closed-Loop Wallet, Strict Venue-Only, 4-Digit PIN + Biometrics, Live Camera Lock)
  - Built-in `firestore-rules-author` subagent & `firebase-security-rules-auditor` skill
- **Multi-Chat & Google Jules Orchestration:**
  - `.agents/skills/abe-state-handoff/SKILL.md`
  - `.agents/skills/abe-jules-delegation/SKILL.md`

---

## 3. Repository & Directory Map
- `PROJECT_CONTEXT.md`: Master business model and product rules.
- `AGENTS.md`: Global rules for Antigravity and Google Jules.
- `ROADMAP_AQEELAH.md` & `ROADMAP_TECH.md`: 18-item roadmaps for Aqeelah and Rio.
- `AQEELAH_GROWTH_GUIDE.md`: Aqeelah's personal growth guide and outreach scripts.
- `brand/`: Locked **Glossit** brand identity (`BRAND_GUIDELINES.md`, interactive `glossit_brand_board.html`, `glossit_splash_demo.html`, SVG masters in `assets/`, and archived explorations).
- `founder-hub/`: Interactive web hub (`index.html`, `concept.html`, `data/*.json`).
- `chats/`: Dedicated instruction & checkpoint files for each chat (`CHAT_0` to `CHAT_5`).
- `abe_app/`: Flutter iOS, Android, and Web application (deployed to **Firebase Hosting** at `https://abe-beauty-sa-6cc5a.web.app`).

---

## 4. Completed Architecture & Database Log
*(Updated automatically by each chat as items are completed)*
- [x] **Founder Hub (`founder-hub/`)**: Built for local and Firebase Hosting use (Firebase Hosting is the sole web hosting platform; Cloudflare Pages is not used).
- [x] **Brand & Launch Splash (`brand/`, `GlossitSplashScreen`)**: Locked **Glossit** brand identity (Brush Cursive `Glossit` on Soft Blush Icon 01), bundled `AlexBrush-Regular.ttf`, exported Icon 01 PNGs (Web, Android, iOS), wired the right-handed 5-shade tonal manicure animated splash screen into `abe_app/lib/main.dart`, applied Brush Cursive `Glossit` logo headers to Welcome/Sign-In and Explore AppBar, rebranded `abe_app/`, `public-site/`, `founder-hub/`, `functions/`, and root docs, and deployed live on Firebase Hosting (`https://abe-beauty-sa-6cc5a.web.app`).
- [x] **Item 1:** Flutter & Backend Workspace Initialisation (`abe_app/`, `BrandConfig`, `AbeTheme`, `UacPermissionMatrix`, `FeatureFlagsService`)
- [x] **Item 2:** Core Database Schemas & Security Rules (`AbeUser`, `UacGroup`, `TechProfile`, `CommercialVenue`, `VisualContractItem`, `VoucherCode`, `StoreProduct`, `StoreOrder`, `DisputeTicket`, `StaffAuditLog`, `InputSanitiser`, `firestore.rules`)
- [x] **Item 3:** Auth Screens & Role Onboarding (`WelcomeAuthScreen`, `RoleCityOnboardingScreen` for `CPT` and `JHB`)
- [x] **Item 4:** Signature Visual Contract Card UI (`VisualContractCard` + widget tests)
- [x] **Item 5:** Visual Contract Discovery Feed (`DiscoveryFeedScreen` with `CPT`/`JHB`, Tier Badge, and Price Range filters + `DiscoveryFeedSkeletonCard`)
- [x] **Item 6:** Booking Screen & Dynamic Modifier Calculator (`BookingModifier`, `BookingPriceQuote`, `BookingCalculatorService`, `VisualContractDetailScreen`)
- [x] **Item 7:** Tech Portfolio Upload Flow (`TechPortfolioUploadScreen`, `VisualContractRepository`)
- [x] **Item 8:** Stage 1 & 2 Prototype Review Refinements (`AbeApp` unified prototype navigation, `abe-design-agent` & `flutter_a11y_agent` audit refinements)
- [x] **Item 9:** Tech Availability Calendar & Slot Engine (`SlotGeneratorService`, `TechCalendarSetupScreen`, `ClientSlotPickerSheet`)
- [x] **Item 10:** Strict Venue-Only Booking Lock (Zero House Calls) (`VenueSelectionService`, `BookingVenueSelection`, `VenueConfirmationCard`, hardened `firestore.rules`)
- [x] **Item 11:** Grading & Tier Badge Engine (`TierProgressionService`, `NailTechDashboardScreen`, `TechDashboardSnapshot`)
- [x] **Item 12:** Biometric + 4-Digit Randomised PIN Start Lock (`AppointmentStartLockService`, `TechStartAppointmentScreen`, `firestore.rules`)
- [x] **Item 13:** In-App Live Completion Camera Lock (`AppointmentCompletionLockService`, `OfflineEncryptedPhotoQueue`, `TechCompleteAppointmentScreen`)
- [x] **Item 14:** Closed-Loop Wallet & 75/25 Cancellation Split (`WalletAndLedgerService`, `CouponVoucherService`, `ClientWalletScreen`, `TechEarningsScreen`)
- [x] **Item 15:** 3-Photo Dispute View & Empty Chair Salon Portal (`MasterAdminCommandCentreScreen`, `DisputeSupportQueueScreen`, `StockUpStoreAndWarehouseScreen`, `SalonPartnerPortalScreen`)
- [x] **Item 16:** South African Payment Gateways (Paystack/Peach + PayJustNow), Webhook & Notification Handlers (`functions/`), and CSP/XSS-Hardened Public Website + Admin Quick Profile Seeder (`public-site/`)
- [x] **Item 17:** Full Security Audit & End-to-End QA
- [x] **Item 18:** Production Deployment (CPT & JHB Launch)
