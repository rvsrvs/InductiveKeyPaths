# Group E — Skill/Workflow Quality Patch Design

**Date:** 2026-08-03
**Release kind:** patch
**Type:** tooling
**Bugs addressed:** aef966f, 9fdcf81, 817dce7, 61c3e59, a24bc1c
**Deferred:** f38d50b (rigorous workflow testing — future plan)

---

## Background

A triage session on 2026-08-03 classified five Group E bugs as P2 and confirmed they have
zero file overlap with the active Group B+C plan (which touches `plan-bug.sh`,
`plan-import.sh`, `issue-create.sh`). All five bugs are `.claude/`-only — no Swift source,
no `Package.swift`.

Recent commits d41caa6b, 27b34265, and faebf2cf partially addressed four of the five bugs.
The bugs remain open because formal verification and bug closure were not performed at
commit time.

---

## Bug Triage: Actual Work Remaining

| Bug | Filed for | State at design time | Remaining work |
|---|---|---|---|
| aef966f | Add `AGENT_DETERMINISM_HINTS` signal to skill-signals.sh | Signal code present ✓; **no test** ✗ | Add 2 tests to skill-signals.bats; close |
| 9fdcf81 | Group D brief: agent-task determinism sub-check | Section fully present ✓ | Verify; close |
| 817dce7 | `PROSE_BRANCH_COUNT` threshold → script-extract | No threshold rule ✗ | Add rule to Group D brief + criteria.md; close |
| 61c3e59 | skill-creator: judgment-audit step per agent dispatch | Step fully present ✓ | Verify; close |
| a24bc1c | session-audit: shared `detect-deterministic-llm.sh` | Script skill-local only; not in `.claude/scripts/`; not in INDEX.md ✗ | Move script; update test-utils.bash; update SKILL.md Step 5; regen INDEX.md; close |

---

## Design Decisions

### D1 — AGENT_DETERMINISM_HINTS test (aef966f)

Add two `@test` cases to `.claude/skills/skill-review/tests/skill-signals.bats` following
the existing positive/negative fixture pattern:

1. **Positive:** body with deterministic-only dispatch language (`Check if the file has a
   header`) and no judgment keywords → `AGENT_DETERMINISM_HINTS ≥ 1`.
2. **Negative:** same body with an added judgment keyword (`Evaluate whether the approach
   is appropriate`) → `AGENT_DETERMINISM_HINTS=0`.

The signal code itself (`_det_pat` / `_judge_pat` arithmetic in skill-signals.sh) is
not modified; this phase only adds test coverage.

### D2 — PROSE_BRANCH_COUNT threshold (817dce7)

**Root cause:** `PROSE_BRANCH_COUNT=14` on `git-commit/SKILL.md` fired no recommendation
because the current Group D brief says "These are cues weighed together, not fixed
cutoffs" — no threshold and no link to `/script-extract`.

**Rule to add** in both `group-d-workflow-complexity.md` and `criteria.md` (Decomposition
cues section):

> **`PROSE_BRANCH_COUNT` gate.** When `PROSE_BRANCH_COUNT ≥ 8`, inspect the
> branch language in the body:
>
> - **Conditional gate-selection** (e.g. `if file is .sh → shellcheck; if .md →
>   markdownlint`) — a routing table the agent re-derives identically each invocation.
>   Severity: **Should fix** — "N branch points form a routing table; extract to a
>   script (`/script-extract`)."
> - **Contextual reasoning** (e.g. `if the user intends X / depending on what the
>   agent observes`) — judgment not extractable. Severity: **Informational** — report
>   count as a decomposition cue.

**Threshold justification:** `git-commit/SKILL.md` (`PROSE_BRANCH_COUNT=14`) is the
prototypical false negative. Threshold 8 is half that, catching clear cases without
firing on skills with 4–6 well-reasoned conditional clauses.

The rule is "Should fix" for gate-selection, never "Must fix" — consistent with the
existing scriptability/workflow-shape severity model.

### D3 — detect-deterministic-llm.sh move (a24bc1c)

**Problem:** `detect-deterministic-llm.sh` lives in the skill-local
`.claude/skills/session-audit/scripts/` and is not indexed in `.claude/scripts/INDEX.md`.
The shared scripts surface is the discovery-optimization layer; scripts that consumers
could reach for should appear there.

**Changes:**

1. **Copy** script to `.claude/scripts/detect-deterministic-llm.sh`.
   Add the standard three-field header immediately after the shebang (per
   `lib/executable-header.md`):

   ```bash
   #!/opt/homebrew/bin/bash
   # when: scanning session commits for LLM-as-script anti-patterns — agent dispatches
   #   whose task is fully deterministic (check/count/list/verify/find/compare patterns
   #   with no judgment language); emits COULD_BE_SCRIPTED findings.
   # usage: detect-deterministic-llm.sh
   # approved: yes
   ```

2. **Delete** `.claude/skills/session-audit/scripts/detect-deterministic-llm.sh`.

3. **Update `test-utils.bash`:** replace the `_SESSION_AUDIT_DIR`-relative path with a
   repo-root-relative path using `git rev-parse --show-toplevel`:

   ```bash
   DETECT_SCRIPT="$(git -C "${BATS_TEST_DIRNAME}" rev-parse --show-toplevel)/.claude/scripts/detect-deterministic-llm.sh"
   ```

4. **Update session-audit `SKILL.md` Step 5:** change the script path from
   `"$REPO/.claude/skills/session-audit/scripts/detect-deterministic-llm.sh"` to
   `"$REPO/.claude/scripts/detect-deterministic-llm.sh"`.

5. **Regenerate `INDEX.md`:** run `build-executable-index.sh` to pick up the new entry.

---

## Phase Structure

| Phase | Scope | Bugs closed |
|---|---|---|
| 0 | Housekeeping | — |
| 1 | Verify aef966f + add `AGENT_DETERMINISM_HINTS` tests; verify 9fdcf81 + 61c3e59 | aef966f, 9fdcf81, 61c3e59 |
| 2 | Add `PROSE_BRANCH_COUNT ≥ 8` rule to Group D brief + criteria.md | 817dce7 |
| 3 | Move `detect-deterministic-llm.sh` to `.claude/scripts/`; update test-utils.bash, SKILL.md, INDEX.md | a24bc1c |

---

## File Change Surface

```text
.claude/skills/skill-review/tests/skill-signals.bats                      Phase 1 — add 2 tests
.claude/skills/skill-review/references/fast-briefs/group-d-workflow-complexity.md  Phase 2 — add PROSE_BRANCH_COUNT rule
.claude/skills/skill-review/references/criteria.md                        Phase 2 — add same rule
.claude/scripts/detect-deterministic-llm.sh                               Phase 3 — new (moved from skill-local)
.claude/skills/session-audit/scripts/detect-deterministic-llm.sh          Phase 3 — deleted
.claude/skills/session-audit/tests/lib/test-utils.bash                    Phase 3 — update DETECT_SCRIPT path
.claude/skills/session-audit/SKILL.md                                     Phase 3 — update Step 5 path
.claude/scripts/INDEX.md                                                   Phase 3 — regenerated
```

**Zero overlap with active Group B+C plan** (`plan-bug.sh`, `plan-import.sh`,
`issue-create.sh` are untouched).

---

## Acceptance Criteria

| Phase | Criterion |
|---|---|
| 1 | `skill-signals.bats` passes; AGENT_DETERMINISM_HINTS tests present and green; bugs aef966f/9fdcf81/61c3e59 closed |
| 2 | Running skill-review on `git-commit/SKILL.md` (`PROSE_BRANCH_COUNT=14`) produces a Should-fix routing-table finding; bugs 817dce7 closed |
| 3 | `detect-deterministic-llm.bats` passes with script at new path; `INDEX.md --check` exits zero; session-audit SKILL.md Step 5 references `.claude/scripts/`; bug a24bc1c closed |
