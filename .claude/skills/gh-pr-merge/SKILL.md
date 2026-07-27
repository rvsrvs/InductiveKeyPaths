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

Before merging, check whether this PR completes the final phase of a plan. The
deterministic detection + version-tag derivation is a script; the merge and tag
**actions** stay in this skill (Steps 4 and 6).

Fetch the PR title and hand it to the derivation script, which reports a
machine-readable verdict:

```bash
TITLE="$(gh pr view --json title --jq '.title')"
bash "$(git rev-parse --show-toplevel)/.claude/skills/gh-pr-merge/scripts/plan-final-tag.sh" --title "$TITLE"
```

The script parses `Plan M · Phase N — <Phase Title>`, locates `plans/PlanM.md`,
finds the highest-numbered phase, and emits `KEY=value` lines on stdout:

- `IS_PLAN_FINAL=true|false` — whether Phase N is the plan's final phase.
- `VERSION_TAG=…` — the derived tag (per the Dewey rule in `.claude/PROJECT.md`),
  present only when `IS_PLAN_FINAL=true`.

Consume the verdict:

- `IS_PLAN_FINAL=true` → this is a **plan-final merge**; carry `VERSION_TAG`
  forward to Step 6, and note the one-line plan summary from the plan's overview
  section for the tag message.
- `IS_PLAN_FINAL=false`, or a non-zero exit (title not matched, or plan file
  missing) → proceed without tagging (Step 6 is skipped).

If `.claude/PROJECT.md` does not exist the Dewey scheme is absent — skip the
version-tag step and note the omission to the user.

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

If Step 3 reported `IS_PLAN_FINAL=true`, tag the master merge commit with the
`VERSION_TAG` the script derived:

```bash
git tag -a <VERSION_TAG> -m "Plan M complete — <one-line summary from plan overview>"
git push origin <VERSION_TAG>
```

Confirm the tag is on origin:

```bash
git ls-remote --tags origin | grep <VERSION_TAG>
```

If `git push origin <VERSION_TAG>` fails, report the exact error and provide the command for the user to run manually — do not silently skip.

> **No `plans/INDEX.md` step here.** The INDEX row is marked complete *before* the PR is opened
> (by `plan-implement`'s final-phase step), so it rides in with the squash merge. This skill only
> creates the tag — it never edits or pushes `plans/INDEX.md`, avoiding a trailing archive commit.
> If an INDEX row was missed, repair it out-of-band with `/plan-archive` (see its Repair workflow).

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
