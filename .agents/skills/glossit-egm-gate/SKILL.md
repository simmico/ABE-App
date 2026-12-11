---
name: glossit-egm-gate
description: >-
  Project-local Elephant-Goldfish Model (EGM) gate and router for Glossit.
  Triggers automatically on design specs, .md documentation audits, drift
  detection reports, pre-launch readiness checks, security/architecture reviews,
  and PR/milestone quality gates across abe_app/, functions/, public-site/,
  firestore.rules, storage.rules, ops/, and PHASE_3_LAUNCH_PLAN.md.
---

# Glossit EGM Gate (Auto-Invoked Router)

Global EGM skills under `C:\Users\USER\.gemini\config\plugins\egm\skills\egm-*\SKILL.md` declare `disable-model-invocation: true`, which hides them from automatic `<skills>` matching. This project-local skill bridges that gap so EGM audits, drift checks, and multi-persona reviews run automatically without manual prompting.

---

## 1. When to Activate Automatically
Activate this skill whenever a task involves:
- Creating or editing architecture specs, feature plans, or roadmap/process `.md` files (`PHASE_3_LAUNCH_PLAN.md`, `PROJECT_CONTEXT.md`, `ops/*`).
- Running a drift report between specs/docs and live source code (`abe_app/`, `functions/`, `public-site/`, `firestore.rules`, `storage.rules`).
- Conducting pre-launch reviews, admin/UX critiques, or post-milestone verification gates.
- Reviewing multi-file changes before sign-off (paired with `ponytail-review`).

---

## 2. Routing Table to Global EGM Workflows
Read the exact target EGM workflow skill before executing:
- **Drift Check (Docs vs Code):** `C:\Users\USER\.gemini\config\plugins\egm\skills\egm-drift-report\SKILL.md`
- **Design / Spec / Plan Review:** `C:\Users\USER\.gemini\config\plugins\egm\skills\egm-review\SKILL.md`
- **Structured Design Drafting:** `C:\Users\USER\.gemini\config\plugins\egm\skills\egm-draft\SKILL.md`
- **Resolving EGM Findings:** `C:\Users\USER\.gemini\config\plugins\egm\skills\egm-resolve\SKILL.md`
- **Brainstorming / Trade-offs:** `C:\Users\USER\.gemini\config\plugins\egm\skills\egm-brainstorm\SKILL.md`

---

## 3. Isolated Read-Only Goldfish Persona Dispatch
When running a Goldfish review or multi-angle audit, spawn isolated read-only subagents via `invoke_subagent` (`TypeName: "self"`, `Workspace: "inherit"`) so each reviewer runs in a clean context without conversation-history bias. Instruct each subagent to read its persona file first, avoid editing any files, and enforce `AGENTS.md` (UK/SA English, zero em-dashes, zero robotic AI filler):

- **Zoom Out (YAGNI & Strategic Scope):** `C:\Users\USER\.gemini\config\plugins\egm\agents\zoom_out.md`
- **Comprehension (Ambiguity & Clarity Check):** `C:\Users\USER\.gemini\config\plugins\egm\agents\comprehension.md`
- **Design Critic (UX, Flows & Edge Cases):** `C:\Users\USER\.gemini\config\plugins\egm\agents\design_critic.md`
- **Structural (Contracts, Boundaries & Consistency):** `C:\Users\USER\.gemini\config\plugins\egm\agents\structural.md`
- **Style (Copy, Tone & Brand Alignment):** `C:\Users\USER\.gemini\config\plugins\egm\agents\style.md`
- **Implementation Readiness (Dependencies, Schemas & Failure Modes):** `C:\Users\USER\.gemini\config\plugins\egm\agents\implementation_readiness.md`
- **Codebase Details (Exact Symbol & Line Audit):** `C:\Users\USER\.gemini\config\plugins\egm\agents\codebase_details.md`

---

## 4. Logging & Output Rules
1. Log every confirmed new finding (`EGM-XX`) and founder decision in `ops/EGM_FINDINGS_LOG.md`.
2. Never trust memory: verify live file paths, symbol names, rules, and test output before reporting findings or declaring "No drift detected".
3. Report concise, actionable findings with exact file paths, severity (`Blocker`, `Major`, `Nit`), and concrete remediation steps.
