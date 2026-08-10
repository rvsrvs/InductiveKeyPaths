# Post-review actions (`plan-review` on `COMPLETE`)

Detail for the skill-layer completion path after the `plan-review` workflow returns
`status: COMPLETE` with `verdict`, `findings`, and `designConcerns`. The multi-agent review
stays in `plan-review.js`; the agent-dispatch completion steps (design-bug filing, fix
application, sync, commit) stay in `plan-review-complete.js`. `post-review-actions.md` covers the
**skill-layer steps**: report → consent gate → workflow dispatch.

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

Design-concern bug filing is handled by `plan-review-complete.js` (§3 dispatch) — not
directly by this skill.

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
| Files | `plans/<PLAN_FILE>` (feature branches never stage `plans/INDEX.md` — see `plan-create` Step 5) |
| Title | `Plan <PLAN> — register reviewed plan (plan-review passed)` |
| Body | One line noting the verdict and the `Should fix` items applied (or "no actionable findings" if already clean) |

## 3. Consent gate — AskUserQuestion

Ask the user only when verdict has Should-fix items and **no** Must-fix:

- **Question:** "Apply all Should-fix items to the plan file automatically?"
- **Header:** `"Auto-fix"`
- **Options:**
  - `"Yes — apply Should-fix items"` — description: "Claude applies every Should-fix finding, syncs to git-bug, and commits; Must-fix items require manual judgment"
  - `"No — show findings only"` — description: "Report findings only; you decide what to fix manually"

Then dispatch `plan-review-complete.js`:

| Answer | Workflow invocation |
|---|---|
| Yes | `Workflow({name: 'plan-review-complete', args: {planFile: PLAN_ABS, plan: PLAN, findings: shouldFixItems, designConcerns, apply: true}})` |
| No (or no Should-fix) | `Workflow({name: 'plan-review-complete', args: {planFile: PLAN_ABS, plan: PLAN, findings: [], designConcerns, apply: false}})` |

`plan-review-complete.js` files design bugs (parallel) and — if `apply:true` — applies findings, runs `plan-reimport.sh`, and commits.

### Design concern bug filing template

For each `designConcern` entry (those with all three actionability fields populated), invoke:

```text
/opt/homebrew/bin/bash "$REPO/.claude/skills/issue-create/scripts/issue-create.sh" \
  --kind bug \
  --title "<concern.item>" \
  --body "<concern.rationale>" \
  --label design \
  --owner "<concern.owner>" \
  --resolution-path "<concern.resolutionPath>" \
  --defer-horizon "<concern.deferHorizon>" \
  --force-create
```

Note: by Phase 2 of `2026-08-10-actionable-bug-filing`, concerns with empty `owner`,
`resolutionPath`, or `deferHorizon` have been promoted to Must-fix findings in the workflow
layer — they do not reach this step. Only fully-populated concerns appear in `designConcerns`
here. `--force-create` is appropriate (caller context is novel; no dedup needed).

> **HARD: closing a design-concern bug after addressing it in-plan MUST route through
> `/issue-review` or `with_store_lock`.** Never use raw `flock` on an ad-hoc path such as
> `.claude/git-bug.lock` — `.claude/git-bug.lock` is not the canonical lock and does not serialize against
> other git-bug callers. Source the lock helper and use the canonical lock file:
>
> ```bash
> REPO="$(git rev-parse --show-toplevel)"
> LOCK_FILE="$(git rev-parse --git-common-dir)/plan-bug-store.lock"
> source "$REPO/.claude/scripts/lib/gitbug-store-lock.sh"
> with_store_lock git bug bug status <id> resolved
> ```

## 4. Sync edits to git-bug (mandatory)

`plan-review-complete.js` runs `plan-reimport.sh` automatically when `apply:true`. This
section documents what it does, and provides the manual invocation for recovery runs.

After applying and committing, sync the plan file back into the git-bug store. This is
**mandatory without exception**: plan-project.sh regeneration reads from git-bug, so any
review prose, Phase 0 sections, or traceability tables not synced here are silently
overwritten on the next regeneration.

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-reimport.sh" \
    --file "<PLAN_ABS>"
```

`plan-reimport.sh` updates the preamble comment and each phase comment in the plan-bug in
place, then writes the canonical projection back to `plans/<slug>.md`. It handles both the
plan-create template format and plan-project.sh projection format.

If the canonical projection differs from the committed file (format normalisation), commit
the updated file immediately:

| Field | Value |
|---|---|
| Files | `plans/<PLAN_FILE>` |
| Title | `Plan <PLAN> — canonicalize projection after plan-review reimport` |
| Body | `Canonical plan-project.sh projection after plan-reimport.sh sync.` |

**Do not use `plan-import.sh import`** — that command creates new plan-bug entries and will
fail or produce a duplicate when the slug already exists (bug `1110ef3`). `plan-reimport.sh`
updates existing comments in place.
