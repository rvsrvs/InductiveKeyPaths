# Post-review actions (`plan-review` on `COMPLETE`)

Detail for the skill-layer completion path after the `plan-review` workflow returns
`status: COMPLETE` with `verdict`, `findings`, and `designConcerns`. The multi-agent review
itself stays in the workflow; `post-review-actions.md` covers **report → fix → commit → import**.

## 1. Report

1. Print the **Verdict** — one of:
   - `Ready to implement` — no Must-fix *and* no Should-fix findings remain
   - `Needs fixes before implementation` — list Must-fix and Should-fix items
   - `Needs revision`
2. Print the **recommendation table** from `findings`, grouped by priority:

   | Priority | Item | Location |
   |---|---|---|

   Omit any priority level with no rows. If `findings` is empty, write
   "No findings — plan conforms to all requirements."
3. For each entry in `designConcerns`, invoke `/issue-create` to file it as a `design` bug —
   structural observations for future planning, not Must-fix items for the current plan.
   The workflow only computes them; this skill files them.

## 2. Drive to Ready, then commit

A plan is never committed with a known actionable gap. **`Ready to implement`** means no
`Must fix` *and* no `Should fix` remain.

| Outcome | Action |
|---|---|
| `Needs revision`, or any `Must fix` present | Stop — needs plan-level judgment that must not be automated. Report findings; do not commit. |
| Only `Should fix` (no `Must fix`) | Apply every `Should fix` to the plan file (optional: actionable `Informational`), reaching the ready bar, then commit. |
| `Ready to implement` (clean, or after applying all `Should fix`) | Commit. |

**Exception:** A `Should fix` needing a decision that cannot be made from the plan and review
alone — surface it, skip the commit, leave the rest applied; do not guess.

### Commit via `/git-commit`

Unblocks `plan-implement`, which treats the committed plan as ground truth (an uncommitted
or draft-only plan cannot be implemented):

| Field | Value |
|---|---|
| Files | `plans/<PLAN_FILE>` plus `plans/INDEX.md` if it carries an uncommitted registration for this plan |
| Title | `Plan <PLAN> — register reviewed plan (plan-review passed)` |
| Body | One line noting the verdict and the `Should fix` items applied (or "no actionable findings" if already clean) |

## 3. Import into the live DAG

Once (and only once) the plan is committed at `Ready to implement`, import it into git-bug so
the in-progress plan resolves `SOURCE=gitbug` and `phase-ledger`'s per-phase status flip
activates from the first `plan-implement` phase — store as live coordination, not only a
landed-plan archive (bug `e636deb`, D2).

Skip import for any outcome other than a committed `Ready to implement` (a
`Needs revision` / `Must fix` plan is not yet real and must not enter the DAG).

The import is **idempotent per slug**: later `plan-cutover.sh` at land and re-review
re-import are no-ops.

```bash
REPO=$(git rev-parse --show-toplevel)
/opt/homebrew/bin/bash "$REPO/.claude/scripts/plan-import.sh" import --file "plans/$PLAN_FILE"
```

The imported plan-bug carries `kind:plan`, its `slug:`, `release:`/`type:`, one phase node
per `## Phase N` at checklist-derived state (`not-started` for a fresh plan), and **no**
`landed:` label — INDEX projects version as `— (pending)` until land. Do **not** stamp a
version here. Host without git-bug → no-op (`SOURCE=file` fallback).
