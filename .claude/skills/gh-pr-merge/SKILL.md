---
name: gh-pr-merge
description: This skill should be used when asked to merge a pull request, land a branch on master, or tag a plan-final release on the master commit.
---

# GitHub PR Merge

Squash-merge a pull request and, for plan-final phases, tag the master merge commit.

---

## Step 1 — Verify prerequisites

```bash
gh auth status
```

If this fails, stop: "GitHub CLI is not authenticated. Run `gh auth login` and try again."

---

## Step 2 — Confirm the PR is ready

Run `/gh-pr-review` and require a clean verdict (all CI checks green, no Must-fix violations) before continuing.

---

## Step 3 — Detect plan-final phase

Before merging, check whether this PR completes the final phase of a plan.

Fetch the PR title:

```bash
gh pr view --json title --jq '.title'
```

Match against the pattern `Plan M · Phase N — <Phase Title>`. If matched:

1. Locate `plans/PlanM.md` (e.g. `plans/Plan2.2.md` for M = `2.2`).
2. Find the highest-numbered phase in that file.
3. If Phase N equals the highest phase number: this is a **plan-final merge**.
4. Derive the version tag from `.claude/PROJECT.md`. If `.claude/PROJECT.md` does not exist, skip the version-tag step and note the omission to the user. Otherwise:
   - plan `N` (integer) → `0.N.0`
   - plan `N.M` (decimal sub-plan) → `0.N.M`
   - plan `Na` (letter suffix) → `0.N.1`, `Nb` → `0.N.2`, etc.
5. Note the one-line plan summary from the plan's overview section — used in the tag message.
6. Capture the PR URL now, before the merge:

```bash
PR_URL=$(gh pr view --json url --jq '.url')
```

If the PR title does not match the pattern, proceed without tagging (Step 6 is skipped).

---

## Step 3.5 — Capture implementation history (plan-final only)

If Step 3 identified this as a plan-final merge, append the phase commit log to the plan
file **before** the squash so it survives into the final commit:

```bash
REPO=$(git rev-parse --show-toplevel)
PLAN_LOG="$REPO/.claude/skills/plan-archive/scripts/plan-log.sh"
if [[ -x "$PLAN_LOG" ]]; then
  bash "$PLAN_LOG" <plan-id>
else
  echo "Warning: plan-log.sh not found — skipping audit log entry."
fi
```

If the script reports commits were added, stage and commit the updated plan file:

```bash
git add plans/Plan<N>.md
git commit -m "plans/Plan<N>.md: add implementation history"
```

This commit will be folded into the squash in Step 4.

---

## Step 4 — Squash merge

Capture the current branch name (you stay on it — worktree branches are persistent and are
never switched away from or deleted):

```bash
git rev-parse --abbrev-ref HEAD   # e.g. wt/claude
```

Then squash-merge. **Do not pass `--delete-branch`:** worktree branches (`wt/*`) are reused
across plans, and `--delete-branch` makes `gh` check out the default branch (`master`)
locally after the merge — which fails in a worktree, because `master` is owned by the
primary clone (`fatal: 'master' is already used by worktree`).

```bash
gh pr merge --squash
```

`--squash` folds all branch commits into one commit on `master`.

Wait for the merge to complete and capture the squash commit SHA from the output.

---

## Step 5 — Rebase the worktree branch onto the merged master

**Never check out `master` from a worktree.** `master` is owned by the primary clone, and a
worktree stays on its own branch — it is *rebased onto* master, never switched to it. Sync the
current branch in place by fetching the squash commit and rebasing through the canonical gate:

```bash
git fetch origin
bash "$(git rev-parse --show-toplevel)/.claude/scripts/enforce-worktree-branch.sh" --preflight --rebase
```

This rebases the worktree branch onto the updated `origin/master` without leaving the branch;
commits already contained in the squash are detected and skipped. Confirm the branch tip:

```bash
git log --oneline -1
```

(In the primary clone the gate reports N/A and exits 0. Only there — where no worktree owns
`master` — may you fast-forward it directly with `git checkout master && git pull`.)

---

## Step 6 — Tag if plan-final

If Step 3 identified this as a plan-final merge:

```bash
git tag -a <version> -m "Plan M complete — <one-line summary from plan overview>"
git push origin <version>
```

Confirm the tag is on origin:

```bash
git ls-remote --tags origin | grep <version>
```

If `git push origin <version>` fails, report the exact error and provide the command for the user to run manually — do not silently skip.

---

## Step 6.5 — Archive the plan (plan-final only)

If Step 3 identified this as a plan-final merge, run `/plan-archive` with:

- **Plan ID:** the plan number M from Step 3
- **PR URL:** `$PR_URL` (captured in Step 3 before branch deletion)
- **Tag URL:** `https://github.com/<owner>/<repo>/releases/tag/<version>`

This marks the plan complete in `plans/INDEX.md` and pushes the update to master.

---

## Step 7 — Report

Summarise:

- Merge commit SHA
- Tag created and pushed to origin (if plan-final), or "No tag — not the final phase"
- Current `master` HEAD (`git log --oneline -1`)

---

## Portability

For projects where `gh` is unavailable, report the missing prerequisite and stop.
For projects without the Dewey-decimal version scheme, skip the tagging step and note the omission.
