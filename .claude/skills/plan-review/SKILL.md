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
preflight/resolve/report/import, launches the workflow, then asks the user whether to
apply fixes.

## HARD CAP — ONE workflow run (period)

**Never launch a second `plan-review` workflow for the same plan in one review engagement.**
The budget script enforces this mechanically — exit 3 means stop, full stop.

Enforce with the budget script **before the workflow launch**:

```bash
/opt/homebrew/bin/bash "$REPO/.claude/skills/plan-review/scripts/workflow-budget.sh" \
  --plan "$PLAN" tick
# exit 3 → budget exhausted → HALT (do not invoke Workflow/workflow tool)
```

**Scripts (prefer these over one-liners):**

| Script | When |
|---|---|
| `scripts/preflight.sh [plan-id]` | Branch gate + harness + host workflow file + resolve target |
| `scripts/resolve-target.sh [plan-id]` | Resolve PLAN / PLAN_FILE / PLAN_ABS only |
| `scripts/workflow-budget.sh --plan <slug> status\|tick\|reset` | **HARD CAP** — tick before launch; exit 3 if already 1 |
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

## Invoke the workflow (single run only)

**Before launch — tick the budget:**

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

### `COMPLETE` — report, ask, then act

1. Report **Verdict** and findings to the user.
2. For each `designConcerns` entry, file a design bug via **`/log-bug`** (script:
   `.claude/skills/log-bug/scripts/file-bug.sh --title … --body … --label design`).
   Also invoke **`/learning-capture`** if the review reveals a project-wide rule gap
   (a constraint not yet in CLAUDE.md or learnings.md) or if the same class of plan
   defect has appeared before and was not captured — one action-oriented sentence per lesson.
3. **Ask the user** using the `AskUserQuestion` tool:
   - Question: "Apply all Must-fix and Should-fix items to the plan file automatically?"
   - Header: `"Auto-fix"`
   - Options:
     - `"Yes — apply all fixes"` — description: "Claude edits the plan file for every Must-fix and Should-fix finding, then commits and imports"
     - `"No — show findings only"` — description: "Report findings only; you decide what to fix manually"

4. **If user says Yes:**
   - Apply every Must-fix and every Should-fix to the plan file.
   - If any Should-fix requires a judgment call you cannot make from the plan and review
     alone: apply everything else, surface the undecidable item to the user, skip commit
     until the user resolves it.
   - **Context-review gate** — before committing, check whether any CLAUDE.md, skill
     body, or hook has pending changes (staged and unstaged combined) in this session:

     ```bash
     git diff --name-only HEAD | grep -E '(CLAUDE\.md|\.claude/skills/|\.claude/hooks/)'
     ```

     If non-empty: invoke **`/context-review`** and fix any Must-fix issues before
     proceeding. If the grep returns no output, skip this gate.
   - Commit the changed plan file (and `plans/INDEX.md` if it has an uncommitted
     registration) via **`/git-commit`**:
     - Title: `Plan <PLAN> — register reviewed plan (plan-review passed)`
     - Body: verdict + list of Must-fix and Should-fix items applied
   - Run `post-ready.sh` (see below).

5. **If user says No:**
   - Print the full findings table. Stop. Do not edit the plan file or commit.

6. **Import into the live DAG** (after Ready commit only):

   ```bash
   /opt/homebrew/bin/bash "$REPO/.claude/skills/plan-review/scripts/post-ready.sh" \
     --file "plans/$PLAN_FILE"
   ```

   Idempotent per slug. Skips if not Ready-committed. Proves `SOURCE=gitbug` + non-empty
   `PLAN_BUG_ID` (and runs `.claude/scripts/plan-assert-gitbug.sh` when present). Do **not**
   stamp a version here.

---

`assets/graph.mmd` · `assets/graph.md` · `assets/graph.png` — invocation graph; generated by `refresh-graph.sh`.
