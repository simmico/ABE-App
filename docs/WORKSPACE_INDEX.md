# Glossit Workspace Index & Cold-Start Directory

> **Purpose:** Single canonical map of active directories, key files, Git repository boundaries, and verification commands for **Glossit** (`c:\Users\USER\Documents\Projects\ABE`).

---

## 1. 60-Second Cold-Start Read Order
1. `AGENTS.md` (auto-loaded global rules, non-negotiable business/security invariants, Cold-Start summary, Pre-Flight Skill/Plugin Routing Table).
2. `docs/WORKSPACE_INDEX.md` (this directory map).
3. `PHASE_3_LAUNCH_PLAN.md` (active Wave 0 + Phases A to D soft-launch engineering roadmap & QA gate).
4. `DEV_STATE.md` (current branch, test baseline, Firebase project `abe-beauty-sa-6cc5a`, deployed URLs).
5. Task-specific references:
   - **UI, copy & visual assets:** `brand/BRAND_GUIDELINES.md`
   - **Product specs & rules:** `PROJECT_CONTEXT.md` + `ops/EGM_FINDINGS_LOG.md`
   - **Pricing, suburbs, Peach Payments & add-on defaults:** `ops/NOTEBOOKLM_RESEARCH_SYNTHESIS.md` + `ops/RIO_PAYMENTS_AND_LAUNCH_GUIDE.md`

---

## 2. Active Repository & Folder Map

| Path | Role & Contents | Rules / Boundaries |
| :--- | :--- | :--- |
| `abe_app/` | Main Flutter app (Android, iOS, Web Admin & Preview). Contains `lib/core/` (config, theme, UAC, Firebase/GPS/FCM/Crashlytics), `lib/features/` (admin, auth, booking, disputes, payment, portfolio, profile, venue, wallet), `lib/shared/`, `test/`. | Follow Warm Luxury Glossit tokens (`#FAF6F5`, `#F5E6E8`, `#C87D87`, `#2B2123`), UK/SA English, zero `"Visual Contract"` in user-facing UI. |
| `functions/` | Firebase Cloud Functions v2 (`africa-south1`, Node 20): Peach Payments webhook (`peachWebhook`), server-authoritative booking/lock/ledger/payout callables, public onboarding endpoints, and scheduled FCM reminder dispatcher. | Keep secrets (`PEACH_ACCESS_TOKEN`, `PEACH_WEBHOOK_SECRET`, `PEACH_PAYOUT_API_KEY`) strictly in Functions secrets; test with `npm test`. |
| `public-site/` | Static marketing, waitlist, and onboarding site (`index.html`, `css/`, `js/app.js`, `test/public_site.test.mjs`). | Hosted on Firebase Hosting (`target: public-site`); security headers live in root `firebase.json`. |
| `founder-hub/` | **Separate nested Git repository** (`simmico/ABE`), excluded by root `.gitignore`. Interactive founder plan (`index.html`, `concept.html`, `data/roadmap.json`, `data/scripts.json`). | Check `git -C founder-hub status` separately. Never tick or modify Aqeelah's `"completed": false` items in `data/roadmap.json`. |
| `brand/` | Locked Glossit identity (`BRAND_GUIDELINES.md`, Icon 01 & wordmark SVGs/PNGs, prototypes `glossit_brand_board.html` & `glossit_splash_demo.html`, archived `explorations/`). | Icon 01 and *Alex Brush* + *Cormorant Garamond* + *Plus Jakarta Sans* are locked. |
| `ops/` | Ground operations, 6-standard Certified Pro rubric, Empty Chair Salon Pitch, Outreach Playbook, NotebookLM synthesis, EGM Findings Log, Peach launch guide, and Rio's side-ops tracker. | Tracked in root Git repo; sync copy changes with `founder-hub/data/scripts.json` when scripts change. |
| `docs/archive/` | Read-only completed historical plans (`PHASE_2_UI_POLISH_PLAN.md`, `ROADMAP_TECH.md`, `PROJECT STRATEGIC BLUEPRINT_ Aqeelah’s Beauty Empire.pdf`, `chats/CHAT_0..5`, `chats/CHAT_BRAND_STUDIO.md`). | **Historical only.** Never treat archived files as active requirements. |
| `.agents/skills/` | Project-local skills (`abe-*`, `glossit-egm-gate`, `ponytail`, `ponytail-review`, `brand`, `design*`, `ui-*`, `banner-design`, `slides`). | Read matching skills before starting work per `AGENTS.md`. |
| Root Firebase configs | `.firebaserc`, `firebase.json`, `firestore.rules`, `firestore.indexes.json`, `storage.rules`. | **Mandatory:** All edits to `firestore.rules` (and aligned `storage.rules`) must be delegated to `firestore-rules-author` and audited via `firebase-security-rules-auditor`. |

---

## 3. Git Repository Boundaries
- **Root Repo (`c:\Users\USER\Documents\Projects\ABE`):** Active branch `dev` (mirrored to `main`). Tracks `abe_app/`, `functions/`, `public-site/`, `ops/`, `brand/`, `docs/`, `.agents/`, `.github/`, and root Markdown/Firebase configs.
- **Nested Repo (`c:\Users\USER\Documents\Projects\ABE\founder-hub`):** Independent repository (`simmico/ABE`), ignored by root `.gitignore`. Run `git -C founder-hub status` / `commit` / `push` explicitly when modifying `founder-hub/`.

---

## 4. Canonical Verification & CLI Commands
Always run Firebase CLI via `npx -y firebase-tools@latest` (never bare `firebase`).

```powershell
# 1. Flutter static analysis & full test suite
cd abe_app; flutter analyze
cd abe_app; flutter test

# 2. Cloud Functions unit & contract tests
cd functions; npm test

# 3. Public Site HTML/CSP/copy tests
cd public-site; node --test test/public_site.test.mjs

# 4. Firebase Emulators (requires Java JRE on PATH; check `java -version` first)
npx -y firebase-tools@latest emulators:exec --only firestore,auth,storage,functions "cd functions; npm test"
```
