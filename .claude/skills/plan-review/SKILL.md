---
name: plan-review
description: This skill should be used when asked to review or evaluate a plan file before implementation begins.
---

# Review Plan

Discoverable trigger for the `plan-review` workflow. The orchestration —
four evaluation dimensions in parallel, an adversarial verify pass over every
Must-fix, then a synthesized verdict — lives in `.claude/workflows/plan-review.js`.
This skill runs the pre-flight gate, resolves the plan file, launches the workflow,
and reports its result.

## Pre-flight — verify the worktree branch

Before resolving args or launching the workflow, run the branch-discipline gate.
Plan review is read-only and the target plan is often an uncommitted draft, so run
`--preflight` WITHOUT `--rebase` (a rebase would abort on the dirty tree):

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight
```

If it exits non-zero, **HALT immediately and await instructions** — do not resolve args,
launch the workflow, or read any file. A non-zero exit means the tree is detached or on the
wrong branch. Do not switch branches or resolve it yourself. (In the primary clone the gate
reports N/A and passes.)

## Resolve the plan file

Pass a Dewey-decimal plan identifier or file name. Resolve it, then build the absolute path:

```bash
REPO=$(git rev-parse --show-toplevel)
eval "$(bash "$REPO/.claude/scripts/parse-plan-id.sh" <arg>)"   # sets PLAN and PLAN_FILE
echo "$REPO/plans/$PLAN_FILE"                                    # absolute plan path
```

| You type | Resolves to |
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

Report the result to the user:

1. Print the **Verdict** — one of `Ready to implement` (no Must-fix *and* no Should-fix
   findings remain), `Needs fixes before implementation` (list the Must-fix and Should-fix
   items), or `Needs revision`.
2. Print the **recommendation table** from `findings`, grouped by priority:

   | Priority | Item | Location |
   |---|---|---|

   Omit any priority level with no rows. If `findings` is empty, write
   "No findings — plan conforms to all requirements."
3. For each entry in `designConcerns`, invoke `/log-bug` to file it as a `design` bug —
   these are structural observations for future planning, not Must-fix items for the current
   plan. The workflow only computes them; this skill files them.
4. **Drive the plan to `Ready to implement`, then commit.** A plan is never committed with a
   known actionable gap — `Ready to implement` means no `Must fix` *and* no `Should fix`
   remain. Route on the outcome:

   | Outcome | Action |
   |---|---|
   | `Needs revision`, or any `Must fix` present | Stop — needs plan-level judgment that must not be automated. Report findings; do not commit. |
   | Only `Should fix` (no `Must fix`) | Apply every `Should fix` to the plan file (optional: actionable `Informational`), reaching the ready bar, then commit. |
   | `Ready to implement` (clean, or after applying all `Should fix`) | Commit. |

   A `Should fix` needing a decision you cannot make from the plan and review alone is the one
   exception: surface it, skip the commit, leave the rest applied — do not guess.

   Commit via `/git-commit` — this unblocks `plan-implement`, which treats the committed plan
   as ground truth (an uncommitted or draft-only plan cannot be implemented):
   - Files: `plans/<PLAN_FILE>` plus `plans/INDEX.md` if it carries an uncommitted
     registration for this plan.
   - Title: `Plan <PLAN> — register reviewed plan (plan-review passed)`.
   - Body: one line noting the verdict and the `Should fix` items applied (or "no actionable
     findings" if already clean).

5. **Import the approved plan into the live DAG.** Once (and only once) the plan is committed
   at `Ready to implement`, import it into git-bug so the in-progress plan resolves
   `SOURCE=gitbug` and `phase-ledger`'s per-phase status flip activates from the first
   `plan-implement` phase — making the store the live coordination layer, not a landed-plan
   archive (bug `e636deb`, D2). Skip this for any outcome other than a committed
   `Ready to implement` (a `Needs revision` / `Must fix` plan is not yet real and must not enter
   the DAG). The import is **idempotent per slug**, so the later `plan-cutover.sh` round-trip at
   land composes (a second import is a no-op) and a re-review re-import is a no-op:

   ```bash
   REPO=$(git rev-parse --show-toplevel)
   bash "$REPO/.claude/scripts/plan-import.sh" import --file "plans/$PLAN_FILE"
   ```

   The imported plan-bug carries `kind:plan`, its `slug:`, `release:`/`type:`, one phase node per
   `## Phase N` at its checklist-derived state (`not-started` for a fresh plan), and **no**
   `landed:` label — so its `plans/INDEX.md` row projects the version as `— (pending)` until land.
   Do **not** stamp a version here. A host without git-bug is a no-op (the plan stays
   `SOURCE=file`, the reversible fallback).
