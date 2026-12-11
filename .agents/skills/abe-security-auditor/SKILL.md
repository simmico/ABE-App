---
name: abe-security-auditor
description: >-
  Audits and enforces Glossit security invariants across firestore.rules,
  storage.rules, functions/, abe_app/lib/, and public-site/: Dynamic UAC
  Matrix, XSS/CSP hardening, App Check, Peach Payments Growth Plan webhooks &
  3-line ledger, R250 floor, 35% hourly chair-fee cap, Closed-Loop Wallet,
  15-min no-show cutoff, Strict Venue-Only bookings, PIN + Biometric start lock,
  and Live Camera completion lock.
---

# Glossit Security & Anti-Fraud Auditor Skill

Use this skill alongside `firestore-rules-author` and `firebase-security-rules-auditor` whenever creating or reviewing `firestore.rules`, `storage.rules`, Cloud Functions (`functions/`), authentication, UAC permissions, checkout/wallet/payout logic, or web forms (`public-site/`).

---

## Mandatory Security Audit Checklist (Red-Team Every Change)

### 1. Dynamic UAC Groups & Permission Matrix (`uac_groups`, `users`, `staff_audit_logs`)
- **Granular Permission Checks:** Enforce permission keys from the user's Firestore `users/{uid}` and `uac_groups` record (`super_admin`, `ops_admin`, `support_agent`, `salon_partner`, `tech`, `client`), including `disputes.view`, `disputes.resolve`, `wallet.credit_client`, `techs.approve`, `techs.award_pro`, `vouchers.manage`, `uac.manage_roles`, `ledger.export`.
- **Cross-Service `storage.rules` Staff Lookup:** `storage.rules` must verify active staff via `firestore.get(/databases/(default)/documents/users/$(request.auth.uid)).data` (`isActive == true && uacGroupId in ['super_admin', 'ops_admin', 'support_agent']`), never unminted `request.auth.token.admin` claims.
- **Instant Revocation & Audit Log:** Setting `isActive: false` or revoking a UAC group immediately blocks protected reads/writes. Every staff mutation appends an immutable record to `staff_audit_logs`.
- **Profile Update Safety:** Owner profile updates (`name`, `email`, `phone`, `bio`, `city`) must never overwrite immutable `uacGroupId`, `permissions`, `isActive`, `walletBalanceZar`, or strike counters (`cancellationStrikesLast90Days`, `noShowStrikesLast90Days`, `promoRestricted`).

### 2. Web, API & App Hardening (XSS, Injection, App Check & Anti-Collusion)
- **XSS & HTML Sanitisation:** Strip/escape HTML and script tags on every user-supplied string. Enforce strict `Content-Security-Policy`, `X-Frame-Options: DENY`, `X-Content-Type-Options: nosniff`, and `Referrer-Policy` headers in `firebase.json` (and `public-site/`).
- **Brute-Force & Anti-Collusion (EGM-07):**
  - **4-Digit PIN Lockout:** Maximum 5 failed PIN attempts on `verifyAppointmentStartLock` locks PIN entry for 15 minutes (`lockedUntilIso`) and writes `support_security_alerts/{alertId}`.
  - **Promo & First-Booking Collusion Checks:** Check unique verified client `deviceId` and Peach `cardFingerprint` / `registrationId` on first-booking promos and Founding `0%` fee bookings, logging suspicious loops to `collusion_flags/{flagId}`.
  - **Firebase App Check:** Enforce `enforceAppCheck: true` in production Cloud Functions and `FirebaseAppCheck.instance.activate(...)` in `abe_app/`.

### 3. Peach Payments Growth Plan, 3-Line Ledger & Closed-Loop Wallet
- **Single Gateway & Server-Only Secrets:** Only **Peach Payments (Growth Plan)** (`peachWebhook`, `x-peach-signature`) and `abe_wallet` are active at launch. `PEACH_ACCESS_TOKEN`, `PEACH_WEBHOOK_SECRET`, and `PEACH_PAYOUT_API_KEY` live strictly in Cloud Functions secrets (`defineSecret`), never in `abe_app/`.
- **Pricing & Chair-Fee Guards (Evaluated on Pre-Voucher Gross Subtotal):**
  - **R250 Global Catalogue Floor:** `basePriceZar >= 250` and pre-voucher `totalPriceZar >= 250` (`grossTotalCents >= 25000`) enforced across Dart, Cloud Functions, and `firestore.rules`.
  - **Hourly Chair-Use Cap (`<= 35%`):** `chairFeeCents` (pro-rated in 30-minute blocks) must satisfy `chairFeeCents * 100 <= grossTotalCents * 35`.
  - **Immutable 3-Line Ledger & `payout_batches`:** `allow write: if false;` from clients on `wallets`, `financial_ledger`, `payout_batches`, `collusion_flags`, and `bookings` create (`createCheckoutSession` only). Weekly Thursday `realtime-eft` batch payouts skip Capitec Live Better / GoTyme `53*` accounts into `failedBeneficiaries`.
- **Closed-Loop Customer Wallet & 15-Minute No-Show Cutoff:** Zero client cash-withdrawal endpoints. Before the 15-minute no-show cutoff, client cancellation credits 100% to `wallets/{clientId}`; past 15 minutes, self-refund is blocked (`no_show_review`).

### 4. Strict Venue-Only & Hardware Security Locks
- **Strict Venue-Only Policy:** Every booking requires an active verified commercial venue (`verified_studio` or `partner_salon_chair` with `addendumAccepted == true`). Zero residential visits.
- **PIN Secrecy & Biometric Start Lock:** `booking_pins/{bookingId}` is readable only by the owning client, never by the tech. `verifyAppointmentStartLock` requires `biometricVerified === true` and constant-time PIN match.
- **Live Camera Completion Lock:** `completeAppointmentAndSettle` requires `photoSource === 'camera'` (`ImageSource.camera`, gallery disabled) and a valid HTTPS Firebase Storage `liveCompletionPhotoUrl`.
