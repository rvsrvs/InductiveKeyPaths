---
name: plan-review
description: This skill should be used when asked to review or evaluate a plan file before implementation begins.
---

# Review Plan

## Pre-flight — verify and rebase the worktree branch

Before anything else, run the branch-discipline gate with `--rebase` so the review runs on a
branch that is current with `origin/master`:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase
```

Non-zero → **HALT**. Do not resolve the plan target, launch the workflow, or touch any file.
Do not attempt to resolve it yourself.

---

## Overview

Discoverable trigger for the `plan-review` workflow. The orchestration —
four evaluation dimensions in parallel, an adversarial verify pass over every
Must-fix, then a synthesized verdict — lives in `.claude/workflows/plan-review.js`
(Grok: `.grok/workflows/plan-review.rhai`). This skill runs deterministic scripts for
preflight/resolve/report/import, launches the workflow, and drives the plan to Ready.

## HARD CAP — at most TWO workflow runs (period)

**Never launch a third `plan-review` workflow for the same plan in one review engagement.**

| Run | When allowed |
|---|---|
| **#1** | After preflight — always the first launch |
| **#2** | Only after applying findings from run #1 (Must and/or Should) |
| **#3+** | **FORBIDDEN** — stop, report residual findings, do not re-launch |

Enforce with the budget script **before every workflow launch**:

```bash
/opt/homebrew/bin/bash "$REPO/.claude/skills/plan-review/scripts/workflow-budget.sh" \
  --plan "$PLAN" tick
# exit 3 → budget exhausted → HALT (do not invoke Workflow/workflow tool)
```

| After run #2 | Action |
|---|---|
| Ready (no Must/Should) | Commit + import |
| Still Must or Should | Apply all Must and Should fixes to the plan file. Commit as ready (fixes applied post-run-2). Do **not** re-launch a third workflow. |
| Only Informational | Treat as Ready → commit + import |
| Any finding requires a judgment call you cannot make | Apply everything else; surface the undecidable item to the user; skip commit until resolved. |

Do **not** thrash on interface-wording nits after the second run. The budget script is the
mechanical backstop when prose is ignored.

**Scripts (prefer these over one-liners):**

| Script | When |
|---|---|
| `scripts/workflow-budget.sh --plan <slug> status\|tick\|reset` | **HARD CAP** — tick before each workflow launch; exit 3 if already 2 |
| `scripts/write-result.sh <path>` | Persist workflow return JSON (stdin) as `result.json` |
| `scripts/format-result.sh --json\|--journal\|--stdin` | Print verdict + findings table + SUMMARY line |
| `scripts/post-ready.sh --file plans/<slug>.md` | After Ready commit: import + prove SOURCE=gitbug |

## Target resolve (manual until preflight.sh is written)

Resolve `PLAN`, `PLAN_FILE`, `PLAN_ABS`, `HARNESS`, and `WORKFLOW_PATH` by reading
`plans/INDEX.md` for the target plan slug. `HARNESS` is always
`.claude/workflows/plan-review.js`; `WORKFLOW_PATH` is its absolute path.

| Input | Resolves to |
|---|---|
| `2026-07-28-date-slug-plan-naming-label-version-binding` | `2026-07-28-date-slug-plan-naming-label-version-binding.md` (date-slug — current form) |
| `2` | `Plan2.md` (deprecated Dewey — still resolves) |
| `2.1` | `Plan2.1.md` (deprecated Dewey) |
| `Plan2.1.md` | `Plan2.1.md` (pass through) |

If the argument is omitted, use the most recent un-landed plan in `plans/INDEX.md` (its last
`in-progress` row), regardless of naming scheme — do not assume a Dewey `PlanN.md`.

## Invoke the workflow (run #1 or #2 only)

**Before launch — always tick the budget:**

```bash
/opt/homebrew/bin/bash "$REPO/.claude/skills/plan-review/scripts/workflow-budget.sh" \
  --plan "$PLAN" tick
```

Exit 3 → **HALT**. Print budget status; do not launch.

**Dual-dispatch (Claude vs Grok)** — contract: `.grok/workflows/README.md`.

```bash
HARNESS=$(/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/detect-agent-harness.sh" --print) \
  || { echo "Set AGENT_HARNESS=claude|grok"; exit 2; }
```

| Host | Require | Invoke |
|---|---|---|
| `claude` | `.claude/workflows/plan-review.js` | Claude `Workflow` tool: `Workflow({name: 'plan-review', args: {plan: PLAN, planFile: '…'}})` |
| `grok` | `.grok/workflows/plan-review.rhai` | Grok `workflow` tool: `{name: 'plan-review', args: {plan: PLAN, planFile: '…'}}` |

Missing file for host → fail-closed (do not hand-roll subagents when a port exists).

Print the workflow run ID after launch so the user can `--resume` if the session is
interrupted.

## On workflow completion

The workflow returns a status object with `status`, `verdict`, `findings`, and
`designConcerns`.

### `DISCOVER_ERROR`

Plan path empty or unreadable. Confirm the plan identifier / that the file exists under
`plans/`. Do not proceed.

### `COMPLETE` — drive to Ready (with HARD CAP)

1. Report **Verdict** and findings (from `format-result.sh`).
2. For each `designConcerns` entry, file a design bug via **`/log-bug`** (script:
   `.claude/skills/log-bug/scripts/file-bug.sh --title … --body … --label design`).
3. Read budget status:

   ```bash
   /opt/homebrew/bin/bash "$REPO/.claude/skills/plan-review/scripts/workflow-budget.sh" \
     --plan "$PLAN" status
   # COUNT=1 → may still do one apply + second workflow
   # COUNT=2 → this was the final run — no further workflow launches
   ```

4. **Branch on outcome and COUNT:**

   | Outcome after this run | COUNT | Action |
   |---|---|---|
   | Ready (no Must, no Should) | any | Commit + import |
   | Only Informational | any | Commit + import (treat as Ready) |
   | Any Must fix | 1 | Apply every Must (and every Should). **One** second workflow only (`tick` then launch). |
   | Only Should fix | 1 | Apply every Should. **One** second workflow only (`tick` then launch). |
   | Any Must or Should | 2 | Apply all Must and Should fixes. Commit as ready. Do **not** re-launch. |
   | Needs revision | any | Stop. Report. Do not commit. |

   **Forbidden patterns (causes thrash — never do these):**

   - Launching a third (or later) workflow for the same plan after two ticks
   - “One more re-review” after COUNT=2 to validate the post-run-2 applied fixes

   A `Should fix` that needs a decision you cannot make from the plan and review alone:
   apply everything else, surface the undecidable item, skip commit until the user resolves it.

5. **Commit** only when Ready (or Informational-only), via **`/git-commit`**:
   - Files: `plans/<PLAN_FILE>` (+ `plans/INDEX.md` only if it has an uncommitted registration).
   - Title: `Plan <PLAN> — register reviewed plan (plan-review passed)`.
   - Body: verdict + which run (1 or 2) passed + Should-fix applied if any.

6. **Import into the live DAG** (after Ready commit only):

   ```bash
   /opt/homebrew/bin/bash "$REPO/.claude/skills/plan-review/scripts/post-ready.sh" \
     --file "plans/$PLAN_FILE"
   ```

   Idempotent per slug. Skips if not Ready-committed. Proves `SOURCE=gitbug` + non-empty
   `PLAN_BUG_ID` (and runs `.claude/scripts/plan-assert-gitbug.sh` when present). Do **not**
   stamp a version here.
