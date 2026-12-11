# Glossit: Master Project Context

> **Purpose of this file:** This document is the single source of truth for **Glossit** (formerly working title ABE / Aqeelah's Beauty Empire). Any new chat session or agent working in this workspace must read this file and `brand/BRAND_GUIDELINES.md` first to understand the business model, product rules, architecture decisions, and team roles.

---

## 0. Writing and Language Rules (Mandatory)
- **UK English Only:** All documentation, user interface copy, schedules, and messages must be written in British/South African English (e.g., *colour, centre, organise, programme, practice/practise, licence, cancelled*).
- **Natural Tone (No Em-Dashes or AI Clichés):** Never use em-dashes in any text, page titles, or code comments. Avoid robotic buzzwords or filler phrases (e.g., *delve, testament, tapestry, seamless, game-changer, elevate, leverage, foster*). Write in direct, natural, human prose.
- **Founder Names:** Always refer to the two founders by name: **Aqeelah** and **Rio**.

---

## 1. Core Concept and Value Proposition
- **The Problem:** South Africa's beauty industry suffers from a trust deficit (the "Inspo vs. Reality" gap) and slow 20-minute WhatsApp booking back-and-forths.
- **The Solution (Booked Nail Look / Visual Contract):** A visual-first booking marketplace starting with **Nails** for the MVP launch. A technician's portfolio acts as a **Digital Contract**: every portfolio photo has a fixed base price (minimum **R250** catalogue floor) and exact duration for that exact look (use *"booked nail look"* / *"look listing"* in customer-facing UI copy).
- **Modifiers and Add-ons:** The base photo price covers the exact look shown, with optional toggle modifiers configured by the tech (such as *Own Soak-Off*, *Foreign Soak-Off*, *Extra Length*, *Nail Repair*, *Accent Art*, and *Full-Set French/Chrome*) that automatically add to the total price and duration.
- **Strict Venue-Only Policy (No House Calls):** For client and technician safety, **no house calls or home visits are permitted**. Every appointment must take place at either:
  1. **A Verified Salon or Commercial Studio** (where the tech already works or rents a station), OR
  2. **An "Empty Chair" Partner Salon** (independent salons and nail bars with a signed 1-page addendum that list their idle chairs during quiet hours in exchange for an **hourly chair-use fee, pro-rated in 30-minute blocks**, capped at `<= 35%` of the look price; host salons keep **100%** of any direct retail or extra service upsells).

---

## 2. Target Markets and Team Roles
### Launch Hubs (Dual-City Launch)
1. **Cape Town (CPT):** Managed on the ground by **Aqeelah**.
2. **Johannesburg (JHB):** Managed on the ground by **Rio**.

### Team Split
- **Rio (JHB):**
  - Product architecture, mobile app development (iOS, Android, and Web Admin), wallet engineering, database security, and JHB salon/tech ground operations.
- **Aqeelah (CPT):**
  - Market research, independent nail tech recruitment, "Empty Chair" salon partnership pitches, "Certified Pro" skill auditions and grading, social media/influencer seeding, and customer dispute resolution.
  - *Workflow focus:* Unrushed, confidence-building progression (Current Focus items rather than rigid daily deadlines) with clear scripts, checklists, and step-by-step research guides to build independence, business ownership, and communication confidence.

---

## 3. Product Mechanics (Phase 1 Launch vs. Post-Launch v1.1+)

### Phase 1: Core Nail Marketplace MVP
1. **Booked Nail Looks Feed and Booking:**
   - Browse verified nail looks by city (CPT / JHB), style, price (`>= R250`), and availability.
   - Instant booking with 100% upfront payment via **Peach Payments (Growth Plan)**: Card, Instant EFT / Pay by Bank, Apple Pay, Google Pay, and Capitec Pay.
2. **The Grading and Verification System (Free-Market Pricing + Merit Badges):**
   - Techs set their own prices (`>= R250` floor, subject to the `Chair Fee <= 35%` guard at Partner Salons), paired with clear tier badges:
     - **Rising Tech:** Entry tier upon onboarding and venue verification.
     - **Verified Tech:** Unlocked after **10+ completed bookings**, **4.7+ star average rating**, and audited live in-app completion photos.
     - **Certified Pro:** The highest standard. Fast-tracked via Aqeelah's 6-standard, 12-point quality audition (`>= 10/12` average across 5 unedited sets, zero automatic fails).
3. **Anti-Fraud and Appointment Lifecycle ("Before/After Lock"):**
   - **Start of Appointment:** The tech must pass a **Biometric / Live Selfie Check** (supporting nitrile-glove selfie fallback) and enter the client's **randomised 4-digit booking PIN** (generated server-side per booking) to start the job timer. *No PIN/Biometric = No Payout.*
   - **End of Appointment (Dispute Protection):** The tech must take an **in-app live camera photo** (gallery uploads are blocked) of the finished nails to close the job.
   - **Dispute Resolution:** If a client disputes the quality, admins compare three photos side-by-side: (1) The booked **Portfolio Photo**, (2) The Tech's live **Completion Photo**, and (3) The Client's **Complaint Photo**.
4. **Financial Engine and Closed-Loop Wallet ("The Float"):**
   - **Platform Fee:** **15%** commission per booking (**0%** on a Founding Artist's first 3 completed bookings).
   - **3-Line Ledger & Weekly Thursday Batch Payouts:** Single Peach merchant account collects 100%, writes an immutable 3-line Firestore ledger (`platformFee`, `salonChairFee`, `artistNet`), and pays out weekly every Thursday via Peach `realtime-eft` batch payouts. *(Instant Cash-Out and in-house salon POS are deferred post-launch.)*
   - **Closed-Loop Customer Wallet:** Customers cannot withdraw cash. Refunds are credited to their in-app wallet (cash refunds are a last resort).
   - **Cancellation Policy (Phase 1 Launch):**
     - *Client Cancellation (before 15-minute no-show cutoff):* **100%** credited automatically to the client's Glossit Wallet (0% client fee; serial cancellations and repeat pair loops tracked quietly for Admin). Past the 15-minute cutoff, self-service refund is blocked and routed to Admin review.
     - *Tech Cancellation:* **100%** credited to the client's Glossit Wallet plus a single-use apology voucher (`GLOSSIT_CARE_*`, R75, min spend R250). Artists get 3 free cancellations per 90 days before review.

### Post-Launch (v1.1+): Expansion (Deferred from Soft Launch)
- **B2B "Stock-Up" Supply Store:** Techs buy nail supplies directly in the app using their "Pending Payouts" (zero upfront capital), delivered via local suppliers and Pargo.
- **The Monthly "Beauty Box":** Curated customer subscription boxes with influencer early-unboxings and "Golden Ticket" mystery extras.
- **Squad Parties and Bridal Packages:** Group bookings hosted at partner salons or venues.
- **PayJustNow BNPL & Additional Beauty Categories:** Expanding payment options (PayJustNow) and categories from Nails into Wigs/Hair and Lashes/Brows.

---

## 4. Interactive Founder Hub (`founder-hub/`)
To make planning, learning, and execution effortless for both Aqeelah and Rio, the repository includes a dedicated web application inside `founder-hub/` that works both by double-clicking the HTML files locally (`file://`) and when hosted on **Firebase Hosting** (our sole web hosting platform, at `https://abe-beauty-sa-6cc5a.web.app`):
- **Aesthetic & Palette:** Sophisticated Dusty Rose (`#C87D87`), Soft Blush (`#F5E6E8`), Warm Champagne (`#B89278`), Alabaster Cream (`#FAF6F5`), and Deep Espresso (`#2B2123`).
- **`founder-hub/index.html` (Aqeelah & Rio's Workspace):**
  - Switch between **Aqeelah's View** and **Rio's View**.
  - Displays **Current Focus**, **Recently Completed**, and an **Upcoming / Previous Items** slider, plus a **Full Checklist** view and tabs for **Aqeelah's Growth Map** and **Research & Copy-Paste Scripts**.
- **`founder-hub/concept.html` (Interactive Master Plan with Scroll-Driven SVG Animations):**
  - A visual walkthrough of the entire business from start to finish, featuring custom scroll-scrubbed SVG animations.
- **Data & Sync Architecture:**
  - Data lives in `founder-hub/data/roadmap.json`, `growth.json`, and `scripts.json` (with an automatic fallback in `js/sync.js` so it also works immediately when opened directly via `file://` without a web server).

---

## 5. Locked Tech Stack (Core Platform)
- **Mobile App & Web Admin:** **Flutter** (Single codebase compiling natively to iOS and Android, plus responsive 6-workspace Web Admin Portal).
- **Backend and Database:** **Firebase** (`abe-beauty-sa-6cc5a`, region `africa-south1`: Firebase Auth, Cloud Firestore, Cloud Functions v2, Cloud Storage, Firebase Hosting, App Check, Remote Config, FCM, Crashlytics).
- **Payments (South Africa):** **Peach Payments (Growth Plan)** only at soft launch (Card tokenisation, Instant EFT / Pay by Bank, Apple/Google/Capitec Pay, webhooks, and Thursday `realtime-eft` batch payouts). PayJustNow BNPL and secondary gateways are deferred post-launch.
