---
name: abe-jules-delegation
description: >-
  Formats and delegates self-contained background coding tasks (unit tests,
  widget tests, UI polish, shimmer skeletons, and edge-case checks across
  abe_app/, functions/, and public-site/) to Antigravity background subagents
  via invoke_subagent.
---

# Glossit Background Subagent Delegation Skill

> **Execution Pattern:** All self-contained background coding, test expansion, and audit tasks in `PHASE_3_LAUNCH_PLAN.md` are executed directly inside Antigravity via `invoke_subagent` (using `TypeName: "self"`, `Workspace: "inherit"` for shared-tree tasks, or `"branch"` for isolated checks).

---

## How Background Subagents Work in Antigravity
1. Before spawning a subagent, assign disjoint **Owned Files** so parallel workers never edit the same source or test file simultaneously.
2. Every subagent prompt must instruct the subagent to read `AGENTS.md`, `docs/WORKSPACE_INDEX.md`, `PROJECT_CONTEXT.md`, and `PHASE_3_LAUNCH_PLAN.md` first.
3. Never spawn a subagent to modify Aqeelah's `[ ]` checkboxes in `ROADMAP_AQEELAH.md` or `founder-hub/data/roadmap.json`.

---

## Template for Spawning a Background Subagent Task
When invoking `invoke_subagent` for a scoped task, pass this structured prompt:

```markdown
### [Background Subagent Task] <Short Descriptive Title>
**Context Files to Read First:** `AGENTS.md`, `docs/WORKSPACE_INDEX.md`, `PROJECT_CONTEXT.md`, `PHASE_3_LAUNCH_PLAN.md`
**Owned Files (ONLY modify these):**
- `<exact/path/to/file1.dart>`
- `<exact/path/to/test_file1.dart>`

**Requirements:**
1. <Specific requirement 1 following UK/SA English, zero em-dashes, Ponytail minimalism, and Glossit design/security rules>
2. <Specific requirement 2>

**Verification / Done Criteria:**
- Run `flutter analyze` and `flutter test <test_file_path>` (or `functions`/`public-site` tests) with zero errors and report results via `send_message`.
```
