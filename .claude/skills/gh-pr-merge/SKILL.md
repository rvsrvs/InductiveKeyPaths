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

The script accepts **either** PR-title form — the phase-level
`Plan M · Phase N — <Phase Title>` **and** the plan-level
`Plan M — <Title> (VERSION)` that `plan-implement`'s final-phase step drafts via
`gh-pr-create` (a whole-plan landing is inherently plan-final). It locates
`plans/PlanM.md`, finds the highest-numbered phase, and emits `KEY=value` lines
on stdout:

- `IS_PLAN_FINAL=true|false` — whether Phase N is the plan's final phase.
- `RELEASE=major|minor|patch` — the plan's declared release kind, present only
  when `IS_PLAN_FINAL=true` **and** the plan file carries a `> **Release:** <kind>`
  header (the land-time path — Plan 3.2 D2).
- `VERSION_TAG=…` — the derived tag (per the Dewey rule in `.claude/PROJECT.md`),
  present only when `IS_PLAN_FINAL=true` **and** no `Release:` header is present
  (the legacy path — Plan 3.2 D3).

Exactly one of `RELEASE=` / `VERSION_TAG=` is emitted on a plan-final verdict.

Consume the verdict by **exit code first**, then the emitted keys:

- **Exit 0** — a verdict was produced:
  - `IS_PLAN_FINAL=true` → this is a **plan-final merge**; carry whichever of
    `RELEASE` / `VERSION_TAG` was emitted forward to Step 6, and note the one-line
    plan summary from the plan's overview section for the tag message.
  - `IS_PLAN_FINAL=false` → legitimately not the final phase; proceed without
    tagging (Step 6 is skipped).
- **Exit 2** — the PR title matched neither accepted form (unparseable). **Do
  not proceed silently** — this is exactly the failure that once dropped a
  release tag. HALT and report the exact title to the user; only continue once a
  human confirms the phase is genuinely not plan-final, or supplies the plan and
  phase explicitly (`--plan M --phase N`).
- **Exit 1** — bad arguments, missing plan file, or underivable tag. HALT and
  report the error; do not merge on a broken detector.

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

## Step 5 — Resync the worktree branch onto the merged master

**Never check out `master` from a worktree.** `master` is owned by the primary clone, and a
worktree stays on its own branch — it is *resynced onto* master, never switched to it.

A plain `git rebase origin/master` (or `enforce-worktree-branch.sh --rebase`) does **not**
work here: `gh pr merge --squash` folded the branch's commits into one *new* commit on
master, so the branch's originals are not ancestors of the squash and a rebase replays them
one-by-one, conflicting on their intermediate states. The resync script squashes the
branch's own commits into a single commit **first** — its net patch equals the squash's, so
the rebase applies it as already-present and drops it, landing the branch exactly on
`origin/master` — then force-pushes:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/resync-worktree-after-squash.sh"
```

The script fetches, requires a clean tree, and only force-pushes when the branch is fully
contained in the squashed master (otherwise it restores the original tip and halts — see its
header). Confirm the branch tip:

```bash
git log --oneline -1
```

(On the base branch the script reports N/A and exits 0. In the primary clone — where no
worktree owns `master` — skip the script and fast-forward directly with
`git checkout master && git pull`.)

---

## Step 6 — Tag if plan-final

If Step 3 reported `IS_PLAN_FINAL=true`, tag the master merge commit. Which key
Step 3 emitted decides the path:

**Land-time path (`RELEASE=<kind>` emitted).** The concrete version is not known
until land — it is the current max origin tag bumped by `<kind>`. Delegate the
compute → tag → push → retry to `tag-release.sh`:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/skills/gh-pr-merge/scripts/tag-release.sh" \
    --bump <RELEASE> --message "Plan M complete — <one-line summary from plan overview>"
```

The script prints `TAGGED=<X.Y.Z>` on success. It reads the current max semver
tag (`next-version.sh`), applies the `<kind>` bump, annotates `HEAD`, and pushes.
`git push origin <tag>` is atomic: if a parallel plan-final merge grabbed that
version first, the push is rejected, the script deletes the local tag, re-fetches
tags, recomputes against the now-higher max, and retries — bounded by
`--max-retries` (default 5). Report the emitted `TAGGED=` value.

If the retry budget is exhausted the script exits non-zero. Recover manually by
recomputing and pushing once tags have settled:

```bash
# inspect the current max, then bump and push by hand:
git fetch --tags
bash "$(git rev-parse --show-toplevel)/.claude/skills/gh-pr-merge/scripts/next-version.sh" --bump <RELEASE>
git tag -a <X.Y.Z> -m "Plan M complete — <summary>"
git push origin <X.Y.Z>
```

**Legacy path (`VERSION_TAG=<tag>` emitted).** The version is the derived Dewey
tag; tag and push it directly:

```bash
git tag -a <VERSION_TAG> -m "Plan M complete — <one-line summary from plan overview>"
git push origin <VERSION_TAG>
```

Confirm the tag is on origin (either path):

```bash
git ls-remote --tags origin | grep <tag>
```

If the push fails on the legacy path, report the exact error and provide the
command for the user to run manually — do not silently skip.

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
