---
name: abe-state-handoff
description: >-
  Enforces the crash-proof checkpoint and state-sync protocol across
  PHASE_3_LAUNCH_PLAN.md, DEV_STATE.md, ops/EGM_FINDINGS_LOG.md, and
  founder-hub/data/roadmap.json (without altering Aqeelah's checkboxes).
---

# Glossit Checkpoint & State Handoff Skill

Activate this skill whenever completing a milestone or operational update so any future chat can resume cleanly from `AGENTS.md` + `docs/WORKSPACE_INDEX.md` + `PHASE_3_LAUNCH_PLAN.md`, and `founder-hub/` stays accurate.

---

## 1. After Completing Any Milestone or Phase Task
Update these active tracking files immediately (historical `docs/archive/chats/` and `docs/archive/ROADMAP_TECH.md` are read-only archives):
1. **`PHASE_3_LAUNCH_PLAN.md`**:
   - Tick completed milestone/task checkboxes (`[x]`).
   - Update `## 4. Recommended Opening Prompt for Your New Chat` with the exact active branch (`dev`), current test counts (`flutter analyze`, `flutter test`, `functions`, `public-site`), and the next incomplete milestone.
2. **`DEV_STATE.md`**:
   - Record completed capabilities, newly added Cloud Functions/collections/packages, and verified test status.
3. **`ops/EGM_FINDINGS_LOG.md`**:
   - Log any newly discovered EGM findings (`EGM-XX`) or mark resolved findings as implemented.

---

## 2. Founder Hub (`founder-hub/`) Rules
- `founder-hub/` is a separate nested Git repo (`simmico/ABE`), deployed on **Firebase Hosting** (not Cloudflare Pages).
- **CRITICAL:** NEVER tick, modify, or rewrite Aqeelah's `[ ]` checkboxes in `ROADMAP_AQEELAH.md` or `"aqeelah": { "completed": false, ... }` entries in `founder-hub/data/roadmap.json`.
- When syncing scripts or Rio-only roadmap items in `founder-hub/`, update `founder-hub/data/scripts.json` / `data/roadmap.json` AND mirror the fallback constants in `founder-hub/js/sync.js`, then commit inside `founder-hub/` (`git -C founder-hub add -A; git -C founder-hub commit -m "..."`).
