# [ARCHIVED - SUPERSEDED] PHASE_2_UI_POLISH_PLAN.md: Completed Page-by-Page UI Audit

> **ARCHIVED & SUPERSEDED:** Completed and merged into `dev` (`d19351b`). Flat per-slot chair fees and full in-house salon POS rules in this historical note are superseded by **EGM-09** (hourly chair-use fee, pro-rated in 30-minute blocks, `Chair Fee <= 35% of Look Price`) and **EGM-12** (no launch salon POS; manage chairs via Admin + read-only check-in alert).
> **For all active launch steps, see [`../../PHASE_3_LAUNCH_PLAN.md`](../../PHASE_3_LAUNCH_PLAN.md) and [`../../ops/EGM_FINDINGS_LOG.md`](../../ops/EGM_FINDINGS_LOG.md).**

---

## 1. Locked-In Business & UX Rules (Pre-Firebase)
1. **Strict Venue-Only Policy (Zero House Calls):**
   - **Own Verified Studio (`verifiedStudioId`):** 85% Tech / 15% ABE.
   - **Empty Chair Partner Salon (`partnerSalonChairSlotId`):** Flat off-peak chair fee per slot (paid to Partner Salon) + 15% ABE platform fee + remainder to Tech.
   - **Bring Your Own Kit:** For Empty Chair bookings, the nail tech brings 100% of her own kit (gels, lamp, drill, tips). No supply surcharge in Phase 1.
   - **Early Setup Guardrail:** External techs see a 15-minute early arrival setup reminder + optional 1-line Salon House Note on confirmed Empty Chair jobs.
2. **Free Built-In Synced Salon Calendar (Baked into ABE Partner Salon Role):**
   - No separate app and no 3rd-party salon API integrations in Phase 1.
   - One Salon Workspace (`venueId`), separate personal logins (`uid`) for Owner and Staff (synced live on their own phones).
   - Salon logs private walk-ins for free, marks quiet-hour chairs as Open for ABE, and uses a 1-tap **"Block Chair"** toggle to prevent double-bookings.
   - **Owner Controls (Zero Onboarding Friction):** Minimum Tier filter (*All Verified Techs* vs. *Verified & Certified Pro only*) + 1-tap **"Restrict Tech"** (no manual per-tech approval queue, no salon-to-tech star reviews in Phase 1).
3. **Lean Booking & Discovery Flow:**
   - **Explore Feed:** Nearby Nail Artists landing view sorted by closest venue distance (R0 API cost using venue `lat`/`lng` + Haversine in Dart), with City/Tier/Price filters removed from the feed and Preferred City managed in Profile -> Settings (auto-GPS switchable once location is wired). Zero "Visual Contract" jargon anywhere in UI copy.
   - **Look Detail:** Clean price, `Est. time`, no studio block or promo codes (promo codes live on Checkout only), `"These are extras offered by [Tech Name]"`, and `Estimated duration` in `Xh Ym` format + `Total price`.
   - **Slot Picker:** Client picks Day & Time -> open verified venue(s) auto-filter underneath with `~X km` distances. If no slot fits the full duration with extras, jumps to the next available date and gently notes if removing extras opens earlier slots today.
   - **Tech Location Changes (Test Scenario Note):** Evaluate requiring nail techs to submit a location-move request (rather than freely hopping suburbs) so clients are not surprised by sudden venue shifts; test this scenario during the Tech & Admin polish pass.
   - **Cancellation Policy (Phase 1 Launch):** Client cancellation credits **100% to the client's ABE Wallet** (0% client fee; quiet background monitoring for serial cancellations). Nail artists get 3 free cancellations per 90 days before tier/account review.
   - **Temporary Testing Tab:** Role switching removed from Client Profile and placed in a dedicated temporary `Switch` bottom tab (to be removed before production launch).
4. **Authentication (Phase 1):**
   - Email + Password only (Google/Apple SSO deferred to early next year).
   - Password reset via Firebase Auth `sendPasswordResetEmail` (R0 cost).
   - 4-digit Booking PINs stay server-generated per `bookingId` (no SMS/email OTP costs).
5. **Testing & Launch Sequence:**
   - Finish Page-by-Page GUI Audit -> Run Flutter locally & deploy Firebase Hosting preview for Aqeelah -> Independent salon & tech outreach (defer corporate chains like Sorbet to late Phase 1 / Phase 2) -> Wire Firebase + Paystack + Android Emulator camera/biometrics QA.

---

## 2. Page-by-Page UI Audit Checklist (`abe_app/`)

### Auth & Onboarding
- [x] **Page 1: `WelcomeAuthScreen`** (`auth/presentation/screens/welcome_auth_screen.dart`)
  - Added password visibility toggle, Forgot Password dialog, email/password-only flow, human-friendly role picker on Create Account, and removed client-facing "Visual Contract" jargon.
- [x] **Page 2: `RoleCityOnboardingScreen`** (`auth/presentation/screens/role_city_onboarding_screen.dart`)
  - Synced pre-selected role from Welcome screen, human-friendly role labels, added Tech Own Studio vs. Partner Salon Empty Chair (1 to 3 venues by city) picker, and tailored role-based CTA labels.

### Client Flow (Polished)
- [x] **Page 3: `DiscoveryFeedScreen`** (Switched landing view to "Nail Artists Near You" sorted by closest venue distance, removed top-right dev profile icon and City/Tier/Price filters, zero "Visual Contract" copy)
- [x] **Page 4: `VisualContractDetailScreen` & `ClientSlotPickerSheet`** (Clean price, `Est. time` in `Xh Ym`, removed studio block and promo codes from detail page, `"These are extras offered by [Tech Name]"`, `~X km` venue distances, smart next-available-date jump + optional extras nudge)
- [x] **Page 5: `CheckoutPaymentScreen`** (Auto-detects wallet balance with custom Rand amount slider, plain-English card security copy, removed Gateway Processor picker)
- [x] **Page 6: `ClientBookingsScreen`** (Plain-English PIN header, `"SESSION PIN"`, `"Cancel Booking"` confirmation dialog crediting 100% to ABE Wallet with 0% fee, Completed Booking `Booked Look vs Finished Nails` comparison + Report Issue dispute sheet)
- [x] **Page 7: `ClientWalletScreen`** (`"My Wallet"`, `"Wallet Balance"`, plain-English subtitle, `"Book Now"`, `"Cancellation credit"`, vouchers hidden when empty)

### Nail Tech Flow (Polished)
- [x] **Page 8: `NailTechDashboardScreen` (Home)** (Removed "Tech Studio Hub" / studio subtitle / "100% live photos" / Stock-Up Credit / duplicate Upload & Studio Hours buttons; clean greeting, tier progress nudge with Admin fast-track override support, equal-height This Week / This Month earnings cards, Today's Appointments with empty state)
- [x] **Page 9: `TechJobsScreen` (Unified Calendar), `TechStartAppointmentScreen`, `TechCompleteAppointmentScreen`** (Merged Jobs + Calendar with 30-day scrollable strip + `Pick Date` up to 6 months ahead, Block Full Day & Block Time Window; Phase 1 Session PIN-only start; plain-English completion photo copy with no internal `bk_demo` IDs; 3-strikes tech cancellation dialog)
- [x] **Page 10: `TechPortfolioUploadScreen` (My Looks)** (Simplified to Photo + Own-Work attestation, Title, free-text Style, Base Price, Est. duration; pulls preferred salons and global optional extras from Tech Profile)
- [x] **Page 11: `TechEarningsScreen` (Earnings)** (Phase 1 clean: Total Earned, Next Weekly Payout, Paid Out So Far, and filterable booking-by-booking drill-down; Stock-Up Store & Instant Cash-Out deferred to Phase 2)
- [x] **Page 12: Tech Profile & DB Schema (`TechProfile`, `AccountProfileScreen`)** (Added Tech Profile tab with single Preferred City synced to Preferred Salons max 5 + Location Move Request, custom Optional Extras add/edit/delete with price & duration, and full Personal Details page)

### Partner Salon, Admin & Shared (Polished)
- [x] **Page 13: `SalonPartnerPortalScreen`, `SalonEarningsScreen`, `SalonSettingsScreen`** (3-tab Salon shell: `Calendar` with 30-day strip + `Pick Date`, chair-by-chair schedule, walk-in booking without overbooking; `Earnings` chair fee summary; menu-driven `Profile` with dedicated `Salon Details`, `Operating Hours`, and `Chairs & ABE Allocation` edit pages with explicit Save buttons. Supports **Standalone Salon Mode** with `Chairs Allocated to ABE = 0` so salons can use ABE strictly as a free booking/chair diary with zero obligation to host external artists; no direct payouts to salon in-house staff in Phase 1 to prevent poaching friction.)
- [x] **Page 14: `AccountProfileScreen` & Top-Right Temporary `Switch`** (Full Personal Details page across all profiles with name, email, phone, bio, change password, delete account; single Preferred City; role switcher moved to temporary top-right `Switch` AppBar icon to be removed before launch)
- [x] **Page 15: `MasterAdminCommandCentreScreen` & `DisputeSupportQueueScreen`** (Clean 3-tab Phase 1 Admin shell: `Overview` with Requests tab for Artist Location Move Requests, Tier Fast-Track Approvals, and Client Cancellation Monitor, plus `Team & Access` and `Vouchers`; `Disputes` with plain-English 3-photo labels; `Profile` with full Personal Details. Warehouse/Stock-Up deferred to Phase 2; top-right temporary `Switch` icon wired consistently.)
