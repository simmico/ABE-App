# PHASE_2_UI_POLISH_PLAN.md: Active Next Steps & Page-by-Page UI Audit

> **Active Working Document:** All Phase 1 foundation items (`Item 1` through `Item 18`) are complete on `dev`. This file is the single source of truth for the current **UI Polish & Business Logic Alignment** phase on branch `ui/page-by-page-polish`.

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
   - **Explore Feed:** Portfolio-first nail looks (no internal "Visual Contract" jargon in client-facing buttons) + **"Near Me"** distance sorting (R0 API cost using venue `lat`/`lng` + Haversine in Dart).
   - **Look Detail:** Shows the tech's approved venue(s) upfront.
   - **Slot Picker:** Client picks Day & Time -> open verified venue(s) auto-filter underneath. Slots with no open venue chair are automatically greyed out.
   - **Tech City Switching:** One active city (`CPT` or `JHB`) at a time, switchable in Tech Profile / Calendar Setup (existing confirmed bookings stay untouched; new city requires at least 1 verified studio or partner venue).
4. **Authentication (Phase 1):**
   - Email + Password only (Google/Apple SSO deferred to early next year).
   - Password reset via Firebase Auth `sendPasswordResetEmail` (R0 cost).
   - 4-digit Booking PINs stay server-generated per `bookingId` (no SMS/email OTP costs).
5. **Testing & Launch Sequence:**
   - Finish Page-by-Page GUI Audit -> Run Flutter locally & deploy Cloudflare Pages preview for Aqeelah -> Independent salon & tech outreach (defer corporate chains like Sorbet to late Phase 1 / Phase 2) -> Wire Firebase + Paystack + Android Emulator camera/biometrics QA.

---

## 2. Page-by-Page UI Audit Checklist (`abe_app/`)

### Auth & Onboarding
- [x] **Page 1: `WelcomeAuthScreen`** (`auth/presentation/screens/welcome_auth_screen.dart`)
  - Added password visibility toggle, Forgot Password dialog, email/password-only flow, human-friendly role picker on Create Account, and removed client-facing "Visual Contract" jargon.
- [x] **Page 2: `RoleCityOnboardingScreen`** (`auth/presentation/screens/role_city_onboarding_screen.dart`)
  - Synced pre-selected role from Welcome screen, human-friendly role labels, added Tech Own Studio vs. Partner Salon Empty Chair (1 to 3 venues by city) picker, and tailored role-based CTA labels.

### Client Flow
- [x] **Page 3: `DiscoveryFeedScreen` & `VisualContractCard`** (De-jargoned client copy, added R0-cost "Near Me" Haversine filter & distance pills, removed Tech "Upload Set" button from Client shell)
- [x] **Page 4: `VisualContractDetailScreen` & `ClientSlotPickerSheet`** (De-jargoned booking title/CTA, shows tech's approved venues upfront, baked-in Day/Time -> auto-filtered open verified venues underneath before Checkout)
- [x] **Page 5: `CheckoutPaymentScreen`** (Wired into slot + venue flow cleanly)
- [x] **Page 6: `ClientBookingsScreen`** (4-digit PIN display, exact venue + Get Directions button, 75/25 late cancellation split)
- [x] **Page 7: `ClientWalletScreen`** (Closed-loop wallet clarity, vouchers, history)

### Nail Tech Flow
- [x] **Page 8: `NailTechDashboardScreen`** (Tier progression & quick links to Calendar/Portfolio)
- [x] **Page 9: `TechJobsScreen`, `TechStartAppointmentScreen`, `TechCompleteAppointmentScreen`** (15-min early setup reminder + Salon House Note on Empty Chair jobs, clear 2-way vs. 3-way chair fee net payout, Biometric + PIN start lock, Live Camera completion lock)
- [x] **Page 10: `TechPortfolioUploadScreen`** (Fixed price, duration, modifiers — strictly inside Tech shell)
- [x] **Page 11: `TechCalendarSetupScreen`** (Active city switcher CPT/JHB, Own Studio vs. 1 to 3 Partner Salons selector)
- [x] **Page 12: `TechEarningsScreen`** (Clear 2-way vs. 3-way Empty Chair flat chair fee payout breakdown card)

### Partner Salon, Admin & Shared
- [x] **Page 13: `SalonPartnerPortalScreen`** (Free Built-In Synced Chair Diary, Walk-In logger, 1-tap Block Chair, Flat Chair Fee setting, Owner vs. Staff separate login invites, Minimum Tier rule, 1-tap Restrict Tech, Salon House Note)
- [x] **Page 14: `AccountProfileScreen`** (Clear preview role switcher note, role-specific descriptions, city preference)
- [x] **Page 15: `MasterAdminCommandCentreScreen`, `DisputeSupportQueueScreen`, `StockUpStoreAndWarehouseScreen`** (Admin role strictly separated in Admin shell)
