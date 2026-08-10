# Post-review actions (`plan-review` on `COMPLETE`)

Detail for the skill-layer completion path after the `plan-review` workflow returns
`status: COMPLETE` with `verdict`, `findings`, and `designConcerns`. The multi-agent review
itself stays in the workflow; `post-review-actions.md` covers **report → fix → commit → sync-to-git-bug**.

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
| Files | `plans/<PLAN_FILE>` (feature branches never stage `plans/INDEX.md` — see `plan-create` Step 5) |
| Title | `Plan <PLAN> — register reviewed plan (plan-review passed)` |
| Body | One line noting the verdict and the `Should fix` items applied (or "no actionable findings" if already clean) |

## 3. Sync edits to git-bug (mandatory)

After committing, sync the plan file back into the git-bug store. This is **mandatory without
exception**: plan-project.sh regeneration reads from git-bug, so any review prose, Phase 0
sections, or traceability tables not synced here are silently overwritten on the next
regeneration.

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
