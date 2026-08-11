# Design-concern bug filing (plan-review)

Invoked by `plan-review-complete.js` (Phase 1) for each `designConcern` entry whose
`owner`, `resolutionPath`, and `deferHorizon` fields are all populated. Concerns with any
empty field are promoted to Must-fix findings by the workflow (Phase 2 of
`2026-08-10-actionable-bug-filing`) and do not reach this step.

## Bug-filing invocation

For each `designConcern` entry, the apply agent calls:

```text
git bug bug new --non-interactive \
  --title "design concern (<PLAN>): <concern.item.slice(0,60)>" \
  --body "Design concern surfaced during plan-review of <PLAN>.

Rationale: <concern.rationale>
Owner: <concern.owner>
Resolution path: <concern.resolutionPath>
Defer horizon: <concern.deferHorizon>"

git bug bug label new <id> kind:bug
git bug bug label new <id> design
```

`--force-create` semantics are not needed — each invocation is a novel concern. `kind:bug`
and `design` labels are both stamped so the bug appears in the standard bug listing *and* in
a design-concern filter.

## Lock discipline

> **HARD: closing a design-concern bug after addressing it in-plan MUST route through
> `/issue-review` or `with_store_lock`.** Never use raw `flock` on an ad-hoc path such as
> `.claude/git-bug.lock` — that path is not the canonical lock and does not serialize against
> other git-bug callers. Source the lock helper and use the canonical lock file:

```bash
REPO="$(git rev-parse --show-toplevel)"
LOCK_FILE="$(git rev-parse --git-common-dir)/plan-bug-store.lock"
source "$REPO/.claude/scripts/lib/gitbug-store-lock.sh"
with_store_lock git bug bug status <id> resolved
```
