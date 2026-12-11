# Rio's South African Payments & Launch Guide (Glossit)

> **Purpose:** Operational checklist for connecting **Peach Payments (Growth Plan)** to Glossit's Firebase backend (`abe-beauty-sa-6cc5a`, region `africa-south1`) and completing merchant verification safely before soft launch.

---

## 1. Locked Launch Payment Architecture (Single Gateway)
Glossit launches with **one** South African payment gateway: **Peach Payments (Growth Plan)** plus our **Closed-Loop Glossit Wallet**.
*(Paystack, second gateways, and PayJustNow BNPL are deferred to post-launch v1.1+ per EGM-11 and `NOTEBOOKLM_RESEARCH_SYNTHESIS.md`.)*

1. **Checkout Methods Enabled at Launch:**
   - Debit & Credit Cards (Embedded Checkout / Card Tokenisation)
   - Instant EFT / Pay by Bank
   - Apple Pay, Google Pay, and Capitec Pay
   - Closed-Loop Glossit Wallet & single-use Vouchers (auto-applied server-side before gateway charge)
2. **Single Merchant Account & Weekly Thursday Batch Payouts:**
   - Clients pay 100% upfront into Glossit's single Peach merchant account.
   - Upon live in-app completion photo (`completeAppointmentAndSettle`), Cloud Functions write an immutable **3-line ledger** (`platform_commission_15pct` [0% on a Founding Artist's first 3 completed bookings], `salon_chair_fee_credit` [hourly rate pro-rated in 30-minute blocks, capped at `<= 35%` of look price], and `tech_net_earning`).
   - Every Thursday at 08:00 SAST, `runWeeklyPayoutBatch` executes a single-call Peach `realtime-eft` batch payout to verified tech and Partner Salon SA bank accounts (excluding Capitec Live Better / GoTyme SME `53*` accounts that fail BANV, routing them to Admin retry).
3. **Phase 1 Cancellation & No-Show Policy:**
   - **Client Cancellation (before 15-minute no-show cutoff):** **100%** credited automatically to the client's closed-loop Glossit Wallet (0% client fee; serial cancellations and same-pair loops tracked quietly for Admin).
   - **Past 15-Minute No-Show Cutoff:** Self-service cancellation and instant refund are blocked; booking moves to `no_show_review` for Admin review.
   - **Artist Cancellation:** **100%** credited to Client Wallet plus a single-use apology voucher (`GLOSSIT_CARE_*`, R75, min spend R250). Artists get 3 free cancellations per 90 days before account review.

---

## 2. FICA & Merchant Onboarding Checklist (Peach Payments Growth Plan)
Before applying at `peachpayments.com`, prepare:
1. **South African ID** (Smart ID card or green barcoded ID) for directors/founders.
2. **Proof of Residential Address** (utility bill or bank statement under 3 months old).
3. **CIPC Business Registration** (PTY Ltd registration certificate COR14.3) and tax reference.
4. **Business Bank Account Confirmation Letter** (stamped or downloaded PDF from FNB, Standard Bank, Nedbank, Capitec Business, or Investec).
5. **Written Payouts API Fee Confirmation:** Obtain Peach's written per-payout ZAR transaction fee schedule for weekly `realtime-eft` batch payouts before production sign-off.
6. **Live Public Website (`https://abe-beauty-sa-6cc5a.web.app` / `https://glossit.co.za`):**
   - Clear description of verified commercial-salon nail appointments in CPT and JHB (strictly zero house calls),
   - **Phase 1 Cancellation & Refund Policy** (100% closed-loop Glossit Wallet refund before 15-minute cutoff; Admin no-show review),
   - **POPIA Privacy Policy** and **Terms & Conditions** (with Information Officer / PAIA details),
   - Support email (`support@glossit.co.za`).

---

## 3. Secrets & Deployment Commands (`npx -y firebase-tools@latest`)
Never invoke bare `firebase` (always use `npx -y firebase-tools@latest`), and never commit live keys or `.env` files to Git.

1. **Client Sandbox / Production Entity ID (`abe_app/.env` or `--dart-define`):**
   ```text
   ABE_ENV=prod
   PEACH_ENTITY_ID=<your-peach-entity-id>
   ALLOW_DEV_SWITCHER=false
   ```
   *(Server-only secrets must NEVER appear in `abe_app/` or Flutter `--dart-define` builds.)*

2. **Server-Only Secrets in Firebase Cloud Functions (`africa-south1`):**
   ```powershell
   npx -y firebase-tools@latest use abe-beauty-sa-6cc5a
   npx -y firebase-tools@latest functions:secrets:set PEACH_ACCESS_TOKEN
   npx -y firebase-tools@latest functions:secrets:set PEACH_WEBHOOK_SECRET
   npx -y firebase-tools@latest functions:secrets:set PEACH_PAYOUT_API_KEY
   ```

3. **Deploy Rules, Indexes, Functions & Hosting:**
   ```powershell
   npx -y firebase-tools@latest deploy --only firestore:rules,firestore:indexes,storage
   npx -y firebase-tools@latest deploy --only functions
   npx -y firebase-tools@latest deploy --only hosting:public-site,hosting:web-dashboards
   ```

4. **Paste the `peachWebhook` URL Into Peach Dashboard:**
   - After `deploy --only functions`, copy the `https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net/peachWebhook` URL into Peach Payments webhook settings and confirm `x-peach-signature` verification passes.

5. **Pre-Launch Live Verification (Physical Phone QA):**
   - Run a live R250 test booking on a physical Android and iOS device using a real bank card.
   - Confirm `bookings/{id}` moves to `confirmed`, the 4-digit PIN appears only on the client screen, biometric/selfie + PIN starts the booking, a live in-app camera photo completes it, and the 3-line ledger + Thursday `payout_batches` dry run reconcile to the cent.
