---
name: gh-pr-merge
description: This skill should be used when a plan-final PR needs to be gated to merge-ready, or when the maintainer has merged a plan-final PR and the annotated version tag ref must be pushed on the master merge commit.
---

# GitHub PR Merge

**Claude never merges and never pushes `master`.** Only the maintainer merges. This skill has
two disjoint responsibilities, split by who acts:

1. **Before the merge (Claude):** run the review gate and **STOP** at a merge-ready PR.
2. **After the merge (the bot, when told the merge is done):** push **only** the annotated
   version tag ref onto the master merge commit, ignite the git-bug store, and resync the
   worktree branch onto `master` (a worktree-branch force-push, never a `master` push).

The pre-merge steps (squash-merge, resync, direct push to `master`) that this skill once
performed have been **removed from Claude's path** — the master-safe land keystone
(`plan-land-prep.sh`) already baked the `Landed:` stamp, INDEX fill, and implementation history
into the PR's squash commit on the branch, so there is nothing to push to `master` after the
merge except the tag, which is not a branch push. See the design spec
`docs/specs/2026-07-29-scripted-master-safe-pr-landing-design.md`.

---

## Step 1 — Verify prerequisites

```bash
gh auth status
```

If this fails, stop: "GitHub CLI is not authenticated. Run `gh auth login` and try again."

Then assert the active identity is the non-admin bot (it must not be able to reach `master`):

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/assert-bot-identity.sh"
```

If it HALTs, stop and report — an admin identity could bypass the `master` ruleset.

---

## Step 2 — Gate the PR to merge-ready

Run `/gh-pr-review` and require a clean verdict (all CI checks green, no Must-fix violations).

If the verdict is NO-GO, stop: "PR review returned NO-GO — fix the Must-fix findings before
this PR is merge-ready." Do not proceed.

---

## Step 3 — STOP at a merge-ready PR

This is where Claude's landing responsibility ends. Report:

> Review clean → **ready for your merge.** PR: <url>.
> Claude does not merge and does not push to `master` — merging is the maintainer's action.
> After you squash-merge, tell me "merged" and I will run `plan-tag-on-merge.sh` (Step 4) to
> push only the annotated tag ref on the merge commit.

Then **stop**. Do not merge. Do not push. Wait to be told the merge is done.

---

## Step 4 — After the maintainer merges: push the tag ref (bot)

Run this **only when told the merge is done** — the bot does not poll GitHub autonomously
(design spec §6). It verifies the merge, asserts the actual version matches the prospective one
baked into the squash, pushes **only** the annotated tag ref, and ignites the store:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/plan-tag-on-merge.sh" \
    --plan <PLAN_LABEL> --prospective <X.Y.Z>
```

`<PLAN_LABEL>` and `<X.Y.Z>` are the values `plan-land-prep.sh` emitted during PR preparation
(`PLAN_LABEL=` and `PROSPECTIVE_VERSION=`) — resolved explicitly, never parsed from the PR title
(invariant I5). The script:

- verifies the PR is `MERGED` (`gh pr view --json state,mergeCommit`) and captures the merge
  commit SHA; HALTs if not merged;
- recomputes the **actual** version (`next-version.sh`, max origin tag + declared bump) and
  **asserts `actual == prospective`**;
- on a match: pushes the annotated tag ref via `tag-release.sh` (collision retry + `plan:`
  trailer) onto the merge commit, then runs `plan-cutover.sh` (store ignition). It emits
  `TAGGED=<X.Y.Z>` and `STATUS=tagged`;
- on **drift** (`STATUS=drift-correction`, `DRIFT=true` — a parallel plan-final landed between
  prep and tag): it does **not** push `master`. It still tags the actual version and prepares a
  `correction/<plan>-<version>` branch carrying the corrected `Landed:`/INDEX edits. Push that
  branch and open a **correction PR** — see the reconcile note below.

A tag ref targets `refs/tags/*`, never `refs/heads/master`, so the `master` ruleset permits it
without any `master` write (invariant I6). Confirm the tag on origin:

```bash
git ls-remote --tags origin | grep <X.Y.Z>
```

---

## Step 5 — After tagging: resync the worktree branch onto master

The squash-merge folded the branch's commits into one new commit on `master`, so the worktree
branch (`wt/slotN`) still carries the pre-merge commits and `origin/wt/slotN` is now stranded off
to the side — diverged from `master`. Left as-is it poisons the **next** plan's pre-flight
(`enforce-worktree-branch.sh --rebase` starts stale, and the branch shows a false ahead/behind).
Realign it and force-push so `origin/wt/slotN == origin/master`:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/scripts/resync-worktree-after-squash.sh"
```

The script squashes the branch's own commits, rebases the single net patch onto `origin/master`
(the squash already contains it, so it drops as empty and lands exactly on master), then
`git push --force-with-lease` the realigned branch. It is **safe and self-guarding**: it refuses
to act on `master`/`main`, requires a clean tree, and — via a full-containment check — restores
the original tip and HALTs rather than force-push if the branch still carries commits not in the
merge (never discards unmerged work). This is a **worktree-branch** push (allow-listed), never a
`master` push, so it stays outside `plan-tag-on-merge.sh`'s tag-ref-only guarantee (invariant I6)
by living here in the skill flow rather than in `plan-tag-on-merge.sh`.

Run this on **every** squash-merged land — plan-final **and** ad-hoc tooling PRs — after the
merge. (On the **drift** path the worktree still holds the `correction/<plan>-<version>` branch,
not a fully-merged `wt/slotN`, so resync there only after that correction PR itself merges.)

---

## Reconcile on failure (D6) — never a `master` push

- **Pre-merge** rejection or a re-computed prospective drift → re-run `plan-land-prep.sh` to
  re-stamp/re-fill/re-squash the **existing PR branch**, then re-gate (Steps 2–3). Never
  `master`.
- **Post-merge** drift (`plan-tag-on-merge.sh` reported `STATUS=drift-correction`) → push the
  prepared `correction/<plan>-<version>` branch and open a small correction PR for the
  `Landed:`/INDEX fix. The actual version was already tagged; the correction rides through a PR,
  never a direct push.

Both reconcile paths and `plan-tag-on-merge.sh`'s drift branch re-stamp the plan's `>
**Landed:**` header idempotently via `scripts/plan-final-tag.sh --stamp-landed` — the same
writer `plan-land-prep.sh` used on the branch, so the corrected version binds plan→tag exactly
as the original prep did.

---

## Portability

For projects where `gh` is unavailable, report the missing prerequisite and stop.
For projects without the version scheme, skip Step 4 and note the omission.
