# AGENTS.md: Glossit Global Rules for Antigravity & Subagents

> **Mandatory Instructions for All AI Agents (Antigravity and Subagents):**
> Read this file, `docs/WORKSPACE_INDEX.md`, `PROJECT_CONTEXT.md`, and `brand/BRAND_GUIDELINES.md` before writing any code, creating any UI, or modifying any database schema.

---

## 0. Cold-Start Directory & Mandatory Pre-Flight Skill Routing
*(Full map, Git repo boundaries, and verification commands live in [`docs/WORKSPACE_INDEX.md`](docs/WORKSPACE_INDEX.md).)*

### 60-Second Cold-Start Read Order
1. `AGENTS.md` (auto-loaded global rules, invariants, and skill routing below)
2. `docs/WORKSPACE_INDEX.md` (folder roles, root vs `founder-hub/` git boundaries, CLI commands)
3. `PHASE_3_LAUNCH_PLAN.md` (active Wave 0 and Phases A to D launch roadmap)
4. `DEV_STATE.md` (current branch `dev`, test baseline, Firebase project `abe-beauty-sa-6cc5a`)
5. Task-specific reads: `brand/BRAND_GUIDELINES.md` (UI/copy), `PROJECT_CONTEXT.md` + `ops/EGM_FINDINGS_LOG.md` (rules), `ops/NOTEBOOKLM_RESEARCH_SYNTHESIS.md` (pricing/Peach)

### Active Folder Map
- `abe_app/` -> Main Flutter app (Android, iOS, Web Admin & Preview).
- `functions/` -> Firebase Cloud Functions v2 (`africa-south1`, Node 20).
- `public-site/` -> Marketing/waitlist static site (`firebase.json` `public-site` target).
- `founder-hub/` -> Standalone nested git repo (`simmico/ABE`); manage git separately (`git -C founder-hub ...`).
- `brand/` -> Locked Glossit visual tokens, Icon 01 & wordmark masters, prototypes.
- `ops/` -> Ground ops, Certified Pro 6-standard rubric, Salon Pitch, Outreach Playbook, EGM log, NotebookLM synthesis, Peach guide.
- `docs/archive/` -> Read-only historical Stage 0-5 logs (`chats/`, `ROADMAP_TECH.md`, `PHASE_2_UI_POLISH_PLAN.md`). Never treat as active specs.
- Root Firebase configs -> `.firebaserc`, `firebase.json`, `firestore.rules`, `firestore.indexes.json`, `storage.rules`.

### Mandatory Pre-Flight Skill & Plugin Routing Table
Before editing files or producing architecture/UI/ops deliverables, read and invoke all matching skills, subagents, and MCP servers:
- **Any Code Change / Bugfix / Refactor:** `.agents/skills/ponytail/SKILL.md` (`full` default) + `.agents/skills/ponytail-review/SKILL.md` on multi-file or risky diffs.
- **Flutter UI / Widgets / Admin / Copy:** `abe-anti-ai-design`, `flutter-apply-architecture-best-practices`, `flutter-build-responsive-layout`, `flutter-fix-layout-issues`, `dart-run-static-analysis`, `flutter-add-widget-test`, `flutter_dart-mcp-server` (`analyze_files`, `widget_inspector`), and accessibility checks.
- **Dart Domain Logic / Tests:** `dart-add-unit-test`, `dart-use-pattern-matching`, `dart-use-path-package`, `dart-generate-test-mocks`.
- **Android Emulator / Physical Device QA:** `android-cli`, `android-device-hub`.
- **Firebase Auth / Firestore / Hosting / Storage / Remote Config / Crashlytics:** `abe-security-auditor`, `firebase-firestore`, `firebase-auth-basics`, `firebase-hosting-basics`, `firebase-crashlytics`, `firebase-remote-config-basics`, `firebase-ai-logic-basics`. Always invoke Firebase CLI via `npx -y firebase-tools@latest`.
- **Any `firestore.rules` or `storage.rules` Edit:** `abe-security-auditor` + **mandatory delegation** to `firestore-rules-author` subagent + audit via `firebase-security-rules-auditor`.
- **GPS / Maps / Venue Coordinates / Distance:** `google-maps-platform`.
- **Public Site / Founder Hub (HTML, CSS, JS):** `abe-anti-ai-design` + `modern-web-guidance` (FIRST), `a11y-debugging`, `debug-optimize-lcp`, `chrome-devtools`.
- **Brand Assets / Flyers / Social / Pitch Decks:** `brand/BRAND_GUIDELINES.md`, `canva-agent-guide` -> `canva-create-flyer` / `canva-instagram-post` / `canva-brand-check` / `canva_canva` MCP.
- **Ops Sheets, Docs, Drive, Founder Comms:** `gsheets`, `gdocs`, `gdrive`, `gmail`.
- **AI Features / Gemini SDK:** `gemini-api-dev` + `gemini-api_gemini-api-docs` MCP.
- **Design Docs, Audits, Drift Checks, Roadmaps, Pre-Launch Reviews:** `.agents/skills/glossit-egm-gate/SKILL.md` (spawns isolated read-only Goldfish personas via `invoke_subagent`).
- **Background QA / Multi-Task Offload:** `abe-jules-delegation` (`invoke_subagent`).
- **Checklist / Roadmap Updates:** `abe-state-handoff` (`PHASE_3_LAUNCH_PLAN.md`, `DEV_STATE.md`, `founder-hub/`).

---

## 1. Language, Copy, and Tone Rules (Strict)
1. **UK / South African English Only:** Every string, UI label, comment, commit message, and documentation file must use British/South African spelling (*colour, centre, organise, programme, practice/practise, licence, cancelled, tokenisation, randomised*).
2. **Zero Em-Dashes:** Never use the em-dash character in any UI copy, markdown file, or code comment.
3. **No Robotic AI Clichés:** Never use generic AI filler words (*delve, testament, tapestry, seamless, elevate, game-changer, leverage, foster, revolutionise*). Write crisp, direct, human copy suited to a modern South African beauty brand.
4. **Founder Names:** The two founders are **Aqeelah** (Brand, Quality, and Cape Town Operations) and **Rio** (Engineering, Architecture, and Johannesburg Operations).
5. **City Scope:** Launch cities are **Cape Town (CPT)** and **Johannesburg (JHB)**. Do not hard-code narrow suburb restrictions into the core data models.

---

## 2. Non-Negotiable Business & Security Invariants
Every feature, API endpoint, and database security rule must enforce these invariants:

1. **The Visual Contract & Pricing Floor:**
   - Every portfolio item uploaded by a nail technician has a **hard-coded base price (in ZAR / Rands, minimum R250 catalogue floor)** and **base duration (in minutes)** for that exact look, plus optional toggle modifiers (*Own Soak-Off*, *Foreign Soak-Off*, *Extra Length*, *Nail Repair*, *Accent Art*, *Full-Set French/Chrome*) that dynamically add price and minutes. Use `"booked nail look"` / `"look listing"` (never `"Visual Contract"`) in user-facing UI strings.
2. **Strict Venue-Only Policy (Zero House Calls):**
   - **No house calls or residential home visits are permitted anywhere in the codebase.**
   - Every booking record must reference either:
     - `verifiedStudioId`: A verified commercial salon/studio where the tech works, OR
     - `partnerSalonChairSlotId`: An "Empty Chair" partner salon slot reserved during off-peak hours (with a signed 1-page Partner Salon Addendum).
   - **Chair-Use Fee (Per 30 Min) & 35% Guard:** Partner Salons set a **chair-use rate per 30 minutes (ZAR, e.g. R30 to R48 per 30 min; stored internally as `hourlyChairRateCents = halfHourRate * 200`)**. Every Partner Salon booking must enforce `Chair Fee <= 35% of Look Price` (preserving at least 50% artist take-home after the 15% platform fee). Host salons keep **100%** of any direct upsells charged to visiting clients.
   - Any booking payload missing a valid commercial venue reference must be rejected by backend validation and database rules.
3. **Appointment Start Lock (Biometric + Randomised 4-Digit Client PIN):**
   - Each confirmed booking generates a randomised 4-digit PIN visible only to the client.
   - A booking cannot transition to `in_progress` unless the tech passes biometric/selfie verification AND submits the matching 4-digit PIN (server-verified; 5 failed attempts = 15-minute lockout + `support_security_alerts`).
4. **Appointment Completion Lock (Live In-App Camera Only):**
   - A booking cannot transition to `completed` (and funds cannot move to the tech's pending payout ledger) unless the tech captures a **live in-app camera photo** (`source: ImageSource.camera`, with gallery picker disabled) of the completed nails.
5. **Peach Payments Growth Plan, 3-Line Ledger & Closed-Loop Wallet:**
   - **Single Gateway at Launch:** **Peach Payments (Growth Plan)** only (Card, Instant EFT, Apple/Google/Capitec Pay, single-call Thursday `realtime-eft` batch payouts). Paystack, second gateways, and PayJustNow BNPL are deferred post-launch.
   - **15% Platform Fee** on every completed booking (**0%** on a Founding Artist's first 3 completed bookings), settled via an immutable **3-line ledger** (`platformFee`, `salonChairFee`, `artistNet`).
   - **Customer Wallet is Closed-Loop:** Clients can spend wallet credits at checkout, but there must **never** be a client cash-withdrawal endpoint, and client SDKs must **never** have direct write access to `walletBalance`.
   - **Client Cancellation (Phase 1 Launch):** Before the **15-minute no-show cutoff**, automatically credits **100%** to the client's Glossit Wallet (0% cancellation fee; serial cancellations tracked quietly for Admin). Past the 15-minute cutoff, self-service refund is blocked and routed to Admin review.
   - **Tech Cancellation:** Automatically credits **100%** to the client's Glossit Wallet plus generates a single-use apology voucher (`GLOSSIT_CARE_*`, R75, min spend R250).

---

## 3. Glossit Brand Identity & Anti-AI Design System ("Warm Luxury Beauty Studio")
Never generate default blue/purple Material templates or generic AI dashboards. Follow `brand/BRAND_GUIDELINES.md` (the locked visual source of truth) and `.agents/skills/abe-anti-ai-design/SKILL.md`:
- **Brand Name & Wordmark:** **Glossit** (formerly working title ABE). Primary wordmark uses Brush Cursive *Alex Brush* (`#2B2123`) on Soft Blush (`#F5E6E8`); App Icon uses **Icon 01** (full Brush Cursive `Glossit` centred on a Soft Blush satin tile `#F8ECEE` to `#EED7DB`).
- **Colour Tokens:**
  - Alabaster Cream Background: `#FAF6F5`
  - Pure Surface Card: `#FFFFFF`
  - Soft Blush Highlight: `#F5E6E8`
  - Primary Dusty Rose: `#C87D87` (Hover/Active Deep Rose: `#A65E68`)
  - Warm Champagne / Rose Gold Accent: `#B89278`
  - Deep Espresso Charcoal Text: `#2B2123` (Muted Text: `#6E5A5D`)
  - Warm Border Hairline: `#EADCD9`
  - Sage Success: `#5E8C76`
- **Typography:**
  - Brand Signature / Wordmark & Splash `G`: *Alex Brush* (Brush Cursive)
  - Editorial Headings: *Cormorant Garamond* (semi-bold/bold, tight tracking)
  - Body, Prices, Badges & Controls: *Plus Jakarta Sans*
- **Component Feel:** Generous padding, `14px` to `22px` border radii, subtle warm borders (`1px solid #EADCD9`), soft espresso shadows (`rgba(43, 33, 35, 0.05)`), and high-contrast price/duration pills stamped cleanly onto nail photography.

---

## 4. Checkpoint & Multi-Chat Recovery Protocol
Active launch engineering progress lives in `PHASE_3_LAUNCH_PLAN.md` and `DEV_STATE.md` (historical Stage 0-5 logs and `ROADMAP_TECH.md` are archived in `docs/archive/`).
- Whenever an agent completes a milestone or task in `PHASE_3_LAUNCH_PLAN.md`, it **must immediately update `PHASE_3_LAUNCH_PLAN.md` and `DEV_STATE.md`** to:
  1. Tick the completed task checkbox (`[x]`),
  2. Record touched files, verification results (`flutter analyze`, `flutter test`, `npm test`), and any new EGM findings (`ops/EGM_FINDINGS_LOG.md`), and
  3. Update the handoff section with the exact next milestone to run.
- **Founder Ownership Rule:** Never tick, alter, or rewrite Aqeelah's `[ ]` checkboxes in `ROADMAP_AQEELAH.md` or `"aqeelah": { "completed": false, ... }` entries in `founder-hub/data/roadmap.json`.

---

## 5. Engineering Minimalism (Ponytail Principles)
Before creating new abstractions, helper layers, or packages, follow `.agents/skills/ponytail/SKILL.md`:
1. **Reuse First:** Check existing services, widgets, and models in `abe_app/lib/` before writing new ones.
2. **Zero Unneeded Dependencies:** Prefer Flutter/Dart built-in APIs and already-installed packages over adding new dependencies.
3. **Keep Code Lean:** Write direct, readable implementations without speculative wrappers. Use `.agents/skills/ponytail-review/SKILL.md` to trim bloat during code reviews.
