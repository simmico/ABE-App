# Glossit: NotebookLM Launch & Market Research Synthesis (CPT & JHB)

> **Compiled From:** Rio's 6-prompt NotebookLM research session against Glossit operational docs, CPT/JHB salon menus, Paystack vs Peach Payments docs, and SA chair-rental listings.
> **Target Soft Launch:** ~February 2027 (Android & iOS, Cape Town & Johannesburg).

---

## 1. Hourly Salon Chair Rate & Artist Break-Even Model

Under Glossit's Empty Chair model, Glossit collects **100% upfront** into a single merchant account, deducts its **15% platform fee** (or **0%** on a Founding Artist's first 3 completed bookings), deducts the **Partner Salon's hourly chair fee (pro-rated in 30-minute blocks)**, and pays out both parties weekly.

### 30-Minute Block Billing & Card Processing Baseline
- **R250 (45 min actual = 0.75h):** Occupies **2 blocks (1.0h billed)**. Card fee (~2.9% + R1) = R8.25. Glossit nets **R29.25** (Normal) / **-R8.25** (Promo).
- **R450 (90 min actual = 1.5h):** Occupies **3 blocks (1.5h billed)**. Card fee = R14.05. Glossit nets **R53.45** (Normal) / **-R14.05** (Promo).
- **R800 (150 min actual = 2.5h):** Occupies **5 blocks (2.5h billed)**. Card fee = R24.20. Glossit nets **R95.80** (Normal) / **-R24.20** (Promo).

### Artist Net Take-Home & Effective Hourly Earnings

**R250 Booking (45 min actual | 1.0h billed)**
*Artist gross after platform fee: R212.50 (Normal 15%) | R250.00 (Promo 0%)*

| Salon Rate | Chair Fee (1.0h) | Normal Net Take-Home | Normal Effective / hr | Promo Net Take-Home | Promo Effective / hr |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **R50/hr** | R50.00 | **R162.50** | R216.67/hr | **R200.00** | R266.67/hr |
| **R80/hr** | R80.00 | **R132.50** | R176.67/hr | **R170.00** | R226.67/hr |
| **R110/hr** | R110.00 | **R102.50** | R136.67/hr | **R140.00** | R186.67/hr |
| **R150/hr** | R150.00 | **R62.50** | R83.33/hr | **R100.00** | R133.33/hr |

**R450 Booking (90 min actual | 1.5h billed)**
*Artist gross after platform fee: R382.50 (Normal 15%) | R450.00 (Promo 0%)*

| Salon Rate | Chair Fee (1.5h) | Normal Net Take-Home | Normal Effective / hr | Promo Net Take-Home | Promo Effective / hr |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **R50/hr** | R75.00 | **R307.50** | R205.00/hr | **R375.00** | R250.00/hr |
| **R80/hr** | R120.00 | **R262.50** | R175.00/hr | **R330.00** | R220.00/hr |
| **R110/hr** | R165.00 | **R217.50** | R145.00/hr | **R285.00** | R190.00/hr |
| **R150/hr** | R225.00 | **R157.50** | R105.00/hr | **R225.00** | R150.00/hr |

**R800 Booking (150 min actual | 2.5h billed)**
*Artist gross after platform fee: R680.00 (Normal 15%) | R800.00 (Promo 0%)*

| Salon Rate | Chair Fee (2.5h) | Normal Net Take-Home | Normal Effective / hr | Promo Net Take-Home | Promo Effective / hr |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **R50/hr** | R125.00 | **R555.00** | R222.00/hr | **R675.00** | R270.00/hr |
| **R80/hr** | R200.00 | **R480.00** | R192.00/hr | **R600.00** | R240.00/hr |
| **R110/hr** | R275.00 | **R405.00** | R162.00/hr | **R525.00** | R210.00/hr |
| **R150/hr** | R375.00 | **R305.00** | R122.00/hr | **R425.00** | R170.00/hr |

### Locked Code Guards & Onboarding Band
- **Practical Ceiling:** **R100 to R105/hr** for standard bookings (above R110/hr, artists on R250 to R450 looks drop below 50% net take-home).
- **Dynamic Payout Guard (Enforce in Code):** `Chair Fee <= 35% of Look Price` (guarantees Artist Net >= 50% after Glossit's 15% fee), i.e., `Look Price >= (Salon Hourly Rate * Billed Hours) / 0.35`. If a salon's rate breaches this for a look, hide that chair for that look.
- **Global Catalogue Floor:** Hard minimum base look price of **R250** (or **R300** to protect 45-min 2-block rounding margins).
- **Recommended Onboarding Band:** **R60/hr to R95/hr** (target **R70 to R85/hr**):
  - **R60 to R80/hr:** Volume/suburban hubs (Sea Point, Claremont, Parkhurst, Linden).
  - **R80 to R95/hr:** High-rent, higher-ticket hubs (Sandton, Hyde Park, Parktown North, specialist CPT studios).
  - *Salon value pitch:* Just 4 booked hours/day across 3 quiet days (Tue to Thu) earns **R720 to R1,140/week (~R3,000 to R4,900/month per chair)** plus 100% of direct upsells.

---

## 2. Market-Verified CPT & JHB Pricing & Add-On Defaults

| Service / Add-On | CPT Market Range | JHB Market Range | Recommended CPT Default | Recommended JHB Default |
| :--- | :--- | :--- | :--- | :--- |
| **Base BIAB / Structured Gel** | R265 to R530 (Rubber Base from R225) | R280 to R500 (Sandton up to R710) | **R350 to R520** (+ R250 to R340 Rubber Base tier) | **R350 to R520** (allow up to R650 Sandton/Hyde Park) |
| **Own Soak-Off** | R60 to R95 (20 to 35m) | R40 to R100 (15 to 45m) | **R80 \| +25 mins** | **R75 \| +25 mins** (range R50 to R100) |
| **Foreign Soak-Off** | R120 to R200 (15 to 30m+) | R90 to R150+ (25 to 60m) | **R140 \| +40 mins** (range R110 to R180) | **R140 \| +45 mins** (range R100 to R180) |
| **Extra Length (Long / XL)** | ~R100 to R200 (+30 to 40m) | R50 to R200 (+40 to 60m) | **R120 \| +40 mins** (range R80 to R180) | **R120 \| +40 mins** (range R80 to R200) |
| **Nail Repair (Per Nail)** | R45 to R65 (15m) | R30 to R65 (15 to 30m) | **R45 \| +15 mins** (range R35 to R65) | **R45 \| +15 mins** (range R30 to R65) |
| **Accent Art (1 to 2 Nails)** | R10 to R30/nail (5 to 10m/nail) | R20 to R35/nail (15 to 30m) | **R40 (2 nails) \| +15 mins** (R20 to R60) | **R45 (2 nails) \| +15 mins** (R20 to R70) |
| **Full-Set French / Chrome** | R70 to R155 (30m) | R60 to R195 (15 to 60m) | **R100 \| +30 mins** (range R70 to R150) | **R110 \| +35 mins** (range R70 to R180) |

---

## 3. Single SA Payment Gateway Verdict (Milestone D3): Peach Payments (Growth Plan)

**Winner for February 2027 Android & iOS soft launch: Peach Payments (Growth Plan)**
- **Fees (ex VAT):** R0/month setup; Local 3DS Cards & Apple/Google/Samsung Pay **2.95% + R1.50**; Pay by Bank (Instant EFT) & Capitec Pay **1.50% + R1.50**; Free next-business-day settlement (after first 2 weeks).
- **Why Peach beats Paystack for Glossit:**
  1. **No 1% Payout Top-Up Tax:** Paystack charges 1.0% on every SA EFT balance top-up; Peach funds Payouts from settlement funds or RTC.
  2. **Single-Call Weekly Batching:** One `create payout request` array via `realtime-eft` clears to artists and salons in ~90 seconds.
  3. **Flutter & Mobile Wallets:** Dedicated Embedded Checkout for Flutter, native Android/iOS SDKs, plus Apple Pay, Google Pay, and Capitec Pay.
  4. **Lower Onboarding Friction:** Accepts both sole proprietors and registered businesses (Paystack blocks Transfers for Starter Businesses).
- **Pre-Application Checklist:**
  - Request Peach's written **Payouts API per-transaction ZAR fee** before final sign-off.
  - Prepare business bank statement / bank confirmation letter (source of funds), CIPC registration (recommended), and Information Officer / PAIA manual registration.
  - Note: Peach BANV validates SA ID (artists) and company reg (salons), but cannot pay out to Capitec Live Better or GoTyme SME accounts starting with `53`.

---

## 4. Top CPT & JHB Launch Suburb Clusters

- **Cape Town (Target: 5 Founding Artists + 2 to 3 Partner Salons):**
  - **#1 Sea Point:** 3 artists + 1 to 2 salons (`Le Boudoir Jolie`, `BOA Beauty Bar`, `POSH`, `McQueens`).
  - **#2 Claremont:** 1 to 2 artists + 1 salon (`Rua Beauty`, `Shenanigans 14 Cavendish St`, `Tammy's Beauty Lounge`).
  - **#3 Gardens / Rondebosch:** 1 salon (`Shenanigans Mill St`, `Carla Brown Makeup and Beauty`).
- **Johannesburg (Target: 5 Founding Artists + 2 to 3 Partner Salons):**
  - **#1 Parkhurst:** 2 to 3 artists + 1 to 2 salons (`Nails and Hair Bar`, `Nail'D!`, `The Aesthetics Room`).
  - **#2 Linden:** 1 to 2 artists + 1 salon (`Lemon Berry Beauty Bar`, `Vanilla Nails`).
  - **#3 Sandton / Parkmore:** 1 to 2 artists + 1 salon (`Harmony at The Marc`, `Studio by Lwazi`, `KC Beauty Collections`).
  - *(Defer Rosebank until after the first 10 Founding Artists are live.)*

---

## 5. Top 10 Objection-Handling Rebuttals (Quick Reference)
1. **15% Fee:** 0% Glossit fee on first 3 completed bookings (15% from booking 4); replaces 20-min WhatsApp chats and EFT chasing with 100% upfront bookings.
2. **Hourly Chair Fee:** Artists see exact chair fee and net take-home (`Look Price - 15% - Hourly Chair Fee`) before accepting; dynamic code guard prevents margin wipeout.
3. **Phase 1 100% Wallet Refunds:** Closed-loop wallet keeps funds on Glossit for rebooking while tracking serial cancellers; artists get 3 free cancellations per 90 days.
4. **Client No-Shows:** Past the 15-minute cutoff, no-shows go through Admin rather than a free refund; chair fees are never deducted on uncompleted bookings.
5. **Biometric/Selfie + 4-Digit PIN:** Includes live in-app selfie fallback when wearing nitrile gloves; protects artist payout by proving presence at the verified venue.
6. **Live-Camera-Only Finish Photo:** One live photo closes the job, triggers payout, and protects artists in 3-photo disputes; clients agree to hand-photo consent at checkout.
7. **House-Call Ban & Undisclosed Damage:** Commercial venues only for safety; Pre-PIN Condition Check SOP lets artists request in-app add-on approval before entering the PIN.
8. **Salon Payroll & Upsells:** Host salon never pays the visiting artist (Glossit pays weekly). Salon charges clients directly for any extra salon service/retail and keeps 100%.
9. **Equipment & Desk Damage:** Salon provides desk, chairs, power, bin, and surface sanitiser; artist brings all tools, lamps, and consumables. Covered in the 1-page signed Partner Addendum.
10. **Client Poaching & Peak Disruption:** 1-page Addendum prohibits poaching walk-ins; salons keep Fri/Sat peak hours 100% for their own team and receive a simple read-only check-in alert.

---

## 6. Low-Pressure Catch-Up Brief for Aqeelah
*(Ready to share on WhatsApp or over coffee whenever Aqeelah is ready.)*

Hey Aqeelah,

Hope you are doing well. Ahead of our **February 2027 soft launch**, here is a quick, calm catch-up on everything already built and prepped behind the scenes, plus the three areas where we really need your eye and beauty-industry instincts next.

**What Is Already Built and Ready:**
- The **Glossit** app, Dusty Rose & Soft Blush brand identity, splash screen, GPS sorting, push notifications, and 6-tab Founder Admin Console are built, tested, and live on a shareable web preview (`https://abe-beauty-sa-6cc5a.web.app`).
- Your Founder Hub (`Aqeelah's View`), Certified Pro Quality Checklist, 1-Page Empty Chair Salon Pitch, Founding Artist Outreach Playbook, and CPT/JHB Master Research Sheet are all ready whenever you want to look at them.
- Rio is handling the remaining backend work (photo storage, Peach Payments weekly payouts, lawyer-reviewed POPIA terms, Google/Apple sign-in, and physical phone testing).

**Top 3 Decisions Where Your Beauty-Industry Judgement Matters Most:**
1. **Setting the "Certified Pro" Visual Bar:** Confirming what truly passes as clean luxury nail work on our 6-standard rubric and which Cape Town artists deserve the Certified Pro badge right away.
2. **Sense-Checking Add-On Prices & Chair Times:** Confirming whether our revised add-on defaults (e.g. Own Soak-Off +25 mins, Foreign Soak-Off +40 to 45 mins, Extra Length +40 mins, and splitting 1 to 2 nail Accent Art from Full-Set French/Chrome) feel fair in real Cape Town studios.
3. **Shaping Glossit's Social Look & First Cape Town Matches:** Setting the visual tone for `@glossitsa` and picking which Sea Point, Claremont, Gardens, and Rondebosch spots feel like the warmest fit for our first Founding Artists and Partner Salons.

Take your time reading through this, and let me know which of those three decisions you want to tackle first over a quick coffee or call.
