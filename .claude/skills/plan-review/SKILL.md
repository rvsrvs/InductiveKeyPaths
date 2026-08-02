---
name: plan-review
description: This skill should be used when asked to review or evaluate a plan file before implementation begins.
---

# Review Plan

Discoverable trigger for the `plan-review` workflow. The orchestration — four evaluation
dimensions in parallel, an adversarial verify pass over every Must-fix, then a synthesized
verdict — lives in `.claude/workflows/plan-review.js` (Grok port: `.grok/workflows/plan-review.rhai`).
This skill runs pre-flight, resolves the plan file, dual-dispatches the workflow, and applies
post-completion actions.

## Pre-flight — verify the worktree branch

Before resolving args or launching the workflow, run the branch-discipline gate. Plan review
is read-only and the target plan is often an uncommitted draft, so run `--preflight`
**without** `--rebase` (a rebase would abort on the dirty tree):

```bash
/opt/homebrew/bin/bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight
```

If it exits non-zero, **HALT immediately and await instructions** — do not resolve args,
launch the workflow, or read any file. A non-zero exit means the tree is detached or on the
wrong branch. Do not switch branches or resolve it yourself. (In the primary clone the gate
reports N/A and passes.)

## Resolve the plan file

Pass a date-slug, Dewey-decimal id, or file name. Resolve it, then build the absolute path:

```bash
REPO=$(git rev-parse --show-toplevel)
eval "$(/opt/homebrew/bin/bash "$REPO/.claude/scripts/parse-plan-id.sh" <arg>)"  # PLAN, PLAN_FILE
echo "$REPO/plans/$PLAN_FILE"
```

| Input | Resolves to |
|---|---|
| `2026-07-28-date-slug-plan-naming-label-version-binding` | `2026-07-28-date-slug-plan-naming-label-version-binding.md` (date-slug — current form) |
| `2` | `Plan2.md` (deprecated Dewey — still resolves) |
| `2.1` | `Plan2.1.md` (deprecated Dewey) |
| `Plan2.1.md` | `Plan2.1.md` (pass through) |

If the argument is omitted, use the most recent un-landed plan in `plans/INDEX.md` (its last
`in-progress` row), regardless of naming scheme — do not assume a Dewey `PlanN.md`.

## Invoke the workflow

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

The plan path was empty or unreadable. Ask the user to confirm the plan identifier and that
the plan file exists in `plans/`. Do not proceed.

### `COMPLETE`

Follow `references/post-review-actions.md` in order:

1. **Report** — verdict, findings table, `/log-bug` for each `designConcerns` entry
2. **Ready bar + commit** — stop on Must-fix / Needs revision; apply Should-fix then
   `/git-commit` only when Ready (commit title/body and files in that reference)
3. **Import** — only after a Ready commit, run `plan-import.sh` (idempotent; no version stamp)

Do not re-encode the multi-agent review in this skill — that stays in the workflow.
