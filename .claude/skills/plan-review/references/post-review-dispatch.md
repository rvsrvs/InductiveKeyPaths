# Post-review dispatch (plan-review)

Drive the plan to `Ready to implement`, then register it. Called from SKILL.md after the
verdict is reported (see `post-review-report.md`).

## Drive to Ready

A plan is never committed with a known actionable gap. **`Ready to implement`** means no
`Must fix` *and* no `Should fix` remain.

| Outcome | Action |
|---|---|
| `Needs revision`, or any `Must fix` present | Stop — needs plan-level judgment. Report findings; do not commit. |
| Only `Should fix` (no `Must fix`) | Apply every `Should fix`, reaching the ready bar, then commit. |
| `Ready to implement` (clean or after applying all `Should fix`) | Commit. |

**Exception:** A `Should fix` requiring a decision the plan text alone cannot resolve — surface
it, leave the rest applied, skip the commit; do not guess.

## APPROVE routing

Single decision point — evaluate once, act on it throughout:

| `APPROVE` | Action |
|---|---|
| `true` (`--approve` flag set) | Skip the consent gate; dispatch `plan-review-complete.js` with `apply: true`; then run `post-review-sync.md`. |
| `false` | Ask the consent gate (see below); dispatch based on the answer. |

## Consent gate (APPROVE=false only)

Ask the user only when verdict has Should-fix items and **no** Must-fix:

- **Question:** "Apply all Should-fix items to the plan file automatically?"
- **Header:** `"Auto-fix"`
- **Options:**
  - `"Yes — apply Should-fix items"` — description: "Claude applies every Should-fix finding, syncs to git-bug, and commits"
  - `"No — show findings only"` — description: "Report findings only; you decide what to fix manually"

## Workflow dispatch

| Answer / APPROVE | Invocation |
|---|---|
| Yes (or APPROVE=true) | `Workflow({name: 'plan-review-complete', args: {planFile: PLAN_ABS, plan: PLAN, findings: actionableItems, designConcerns, apply: true}})` |
| No (or no Should-fix) | `Workflow({name: 'plan-review-complete', args: {planFile: PLAN_ABS, plan: PLAN, findings: [], designConcerns, apply: false}})` |

`plan-review-complete.js` files design bugs (see `design-concern-bug-filing.md`) and —
when `apply:true` — applies findings, syncs to git-bug (see `post-review-sync.md`), and
commits.

## Commit via /git-commit

Unblocks `plan-implement`, which treats the committed plan as ground truth:

| Field | Value |
|---|---|
| Files | `plans/<PLAN_FILE>` plus `plans/INDEX.md` if a new INDEX row was added (see `post-review-sync.md`) |
| Title | `Plan <PLAN> — register reviewed plan (plan-review passed)` |
| Body | One line noting the verdict and the `Should fix` items applied (or "no actionable findings" if already clean) |
