---
name: plan-review
description: This skill should be used when asked to review or evaluate a plan file before implementation begins.
---

# Review Plan

Discoverable trigger for the `plan-review` workflow. The orchestration —
four evaluation dimensions in parallel, an adversarial verify pass over every
Must-fix, then a synthesized verdict — lives in `.claude/workflows/plan-review.js`
(Grok: `.grok/workflows/plan-review.rhai`). This skill runs deterministic scripts for
preflight/resolve/report/import, launches the workflow, and drives the plan to Ready.

**Scripts (prefer these over one-liners):**

| Script | When |
|---|---|
| `scripts/preflight.sh [plan-id]` | Branch gate + harness + host workflow file + resolve target |
| `scripts/resolve-target.sh [plan-id]` | Resolve PLAN / PLAN_FILE / PLAN_ABS only |
| `scripts/write-result.sh <path>` | Persist workflow return JSON (stdin) as `result.json` |
| `scripts/format-result.sh --json\|--journal\|--stdin` | Print verdict + findings table + SUMMARY line |
| `scripts/post-ready.sh --file plans/<slug>.md` | After Ready commit: import + **fail-closed** `plan-assert-gitbug` (date-slugs) |

## Pre-flight + resolve (scripted)

```bash
REPO=$(git rev-parse --show-toplevel)
eval "$(/opt/homebrew/bin/bash "$REPO/.claude/skills/plan-review/scripts/preflight.sh" [<plan-id>])"
# sets: PLAN PLAN_FILE PLAN_ABS RESOLVE_MODE HARNESS WORKFLOW_PATH
```

`preflight.sh` runs `enforce-worktree-branch.sh --preflight` **without** `--rebase` (drafts are
often dirty). Non-zero → **HALT** — do not switch branches or continue.

### Default target when `<plan-id>` is omitted

`resolve-target.sh` (called by preflight) picks, in order:

1. **Last `in-progress` row** in `plans/INDEX.md` (if any).
2. Else the **newest un-landed** `plans/*.md` (file whose `> **Landed:**` is still the
   placeholder `_assigned at land_` or has no concrete `X.Y.Z` semver) — covers draft plans
   that are not yet in INDEX (INDEX is a git-bug projection; drafts often never appear until
   import/land).
3. Else exit 2 — ask the user for a plan id.

Do **not** assume INDEX alone lists every reviewable plan.

| You type | Resolves to |
|---|---|
| `2026-07-28-date-slug-…` | `2026-07-28-….md` |
| `2` / `2.1` | `Plan2.md` / `Plan2.1.md` (deprecated Dewey) |
| `Plan2.1.md` | pass-through filename |

## Invoke the workflow

**Dual-dispatch (Claude vs Grok)** — contract: `.grok/workflows/README.md`.

`HARNESS` and `WORKFLOW_PATH` come from `preflight.sh`. Missing host file → fail-closed
(do not hand-roll dimension subagents when a port exists).

| Host | Require | Invoke |
|---|---|---|
| `claude` | `.claude/workflows/plan-review.js` | Claude `Workflow` tool: `Workflow({name: 'plan-review', args: {plan: PLAN, planFile: PLAN_ABS}})` |
| `grok` | `.grok/workflows/plan-review.rhai` | Grok `workflow` tool: `{name: 'plan-review', args: {plan: PLAN, planFile: PLAN_ABS}}` |

Print the workflow run ID / display name after launch so the user can resume if interrupted.

**Do not poll** workflow `state.json` with sleep loops — wait for the host completion
notification. If you must recover a result later, use `format-result.sh --journal <path>`.

## On workflow completion

The workflow returns `{status, verdict, findings, designConcerns, plan, planFile}`.

### Persist + report (scripted)

```bash
# Prefer: write the returned object, then format
printf '%s' '<workflow-result-json>' | \
  /opt/homebrew/bin/bash "$REPO/.claude/skills/plan-review/scripts/write-result.sh" \
    /tmp/plan-review-result.json
/opt/homebrew/bin/bash "$REPO/.claude/skills/plan-review/scripts/format-result.sh" \
  --json /tmp/plan-review-result.json

# Grok recovery: if only journal.jsonl is available
/opt/homebrew/bin/bash "$REPO/.claude/skills/plan-review/scripts/format-result.sh" \
  --journal path/to/wf_…/journal.jsonl
```

Present the script output to the user (verdict + tables + SUMMARY line).

### `DISCOVER_ERROR`

Plan path empty or unreadable. Confirm the plan identifier / that the file exists under
`plans/`. Do not proceed.

### `COMPLETE` — drive to Ready, then commit + import

1. Report **Verdict** and findings (from `format-result.sh`).
2. For each `designConcerns` entry, file a design bug via **`/log-bug`** (script:
   `.claude/skills/log-bug/scripts/file-bug.sh -t … -m … -l design`).
3. **Drive the plan to `Ready to implement`, then commit.** Ready means no `Must fix` **and**
   no `Should fix` remain.

   | Outcome | Action |
   |---|---|
   | `Needs revision`, or any `Must fix` | Stop. Report findings; do not commit. |
   | Only `Should fix` (no `Must fix`) | Apply every `Should fix` (optional: actionable Informational). **Then re-run this skill’s workflow once** (same plan) and require a clean verdict (or only Informational) before commit. If the re-review still has only Should-fix you already applied, fix any remaining, re-run once more (cap: 2 re-reviews after the initial apply). Do not commit on a known Should-fix. |
   | `Ready to implement` (clean, or after apply + green re-review) | Commit. |

   A `Should fix` that needs a decision you cannot make from the plan and review alone:
   surface it, skip the commit, leave the rest applied — do not guess.

   Commit via **`/git-commit`**:
   - Files: `plans/<PLAN_FILE>` (+ `plans/INDEX.md` only if it has an uncommitted registration).
   - Title: `Plan <PLAN> — register reviewed plan (plan-review passed)`.
   - Body: verdict + Should-fix applied (or “no actionable findings”).

4. **Import + fail-closed re-assert** (after Ready commit only; Plan
   `2026-08-02-hard-gate-new-plans-into-git-bug-store` D1/D3):

   ```bash
   /opt/homebrew/bin/bash "$REPO/.claude/skills/plan-review/scripts/post-ready.sh" \
     --file "plans/$PLAN_FILE"
   ```

   For **date-slug** plans this always:

   1. Runs `plan-import.sh import --file` (idempotent — second Ready does not duplicate phase nodes)
   2. Runs **required** `.claude/scripts/plan-assert-gitbug.sh` (must exist; no soft skip)

   | Assert / post-ready exit | Meaning | Action |
   |---|---|---|
   | **0** | `SOURCE=gitbug` + non-empty `PLAN_BUG_ID` | Ready path complete |
   | **1** | Malformed label / resolve / missing assert script | **Not Ready / HALT** — fix label or environment |
   | **2** | `SOURCE=file` or empty `PLAN_BUG_ID` after import | **Not Ready / HALT** — retry import/store lock; do not soft-continue on `SOURCE=file` |
   | other non-zero | Unexpected | **Not Ready / HALT** |

   Missing git-bug binary is a **hard environment error**, not a soft skip that leaves
   `SOURCE=file`. **Dewey** / intentional legacy labels skip the hard assert (reversible
   `SOURCE=file` fallback). Do **not** stamp a version here.
