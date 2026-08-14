---
name: gh-pr-merge
description: This skill should be used when a plan-final PR needs to be gated to merge-ready, or when the maintainer has merged a plan-final PR and the annotated version tag ref must be pushed on the master merge commit.
---

# GitHub PR Merge

> **When the user says "merged" (or "it merged", "PR merged", etc.):** invoke THIS skill
> immediately — do **not** call `plan-tag-on-merge.sh` directly. Step 4 below owns the
> post-merge tag push; calling the script directly bypasses the identity gate and migration
> step that surround it.

**Claude never merges and never pushes `master`.** Only the maintainer merges. This skill has
two disjoint responsibilities, split by who acts:

1. **Before the merge (Claude):** run the review gate and **STOP** at a merge-ready PR.
2. **After the merge (the bot, when told the merge is done):** push **only** the annotated
   version tag ref onto the master merge commit and ignite the git-bug store.

The pre-merge steps (squash-merge, resync, direct push to `master`) that this skill once
performed have been **removed from Claude's path** — the master-safe land keystone
(`plan-land-prep.sh`) already baked the `Landed:` stamp and implementation history
into the PR's squash commit on the branch, so there is nothing to push to `master` after the
merge except the tag, which is not a branch push. See the design spec
`docs/specs/2026-07-29-scripted-master-safe-pr-landing-design.md`.

**INDEX fill is on by default** after merge: every landed plan automatically gets a row in
`plans/INDEX.md` via an `index-fill/*` correction PR (bug 4215a6ee). Pass `--no-index-fill`
only when you explicitly want to skip it (tests, no-network scenarios).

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

`assert-bot-identity.sh` still HALTs if the bot cannot be activated or is admin. **Auth and
signing use the same key** (`BOT_SIGNING_KEY` defaults to `~/.ssh/rvsrvs-reduced` — not a
separate `*-signing` path; see `assert-bot-identity.sh`). For a sticky switch that leaves the
session on the bot (rare; prefer the restore-safe wrapper), use `ensure-bot-gh.sh`.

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
> push only the annotated tag ref on the merge commit and open an `index-fill/*` PR for the
> `plans/INDEX.md` row (INDEX fill is on by default; pass `--no-index-fill` to skip it).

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
(invariant I5).

For an **ad-hoc** PR opened with `/gh-pr-create --tag <kind>` (no plan), use the values from
that invocation's `parse-args.sh` output (also printed in the PR body's Release section):

```bash
ROOT="$(git rev-parse --show-toplevel)"
/opt/homebrew/bin/bash "$ROOT/.claude/scripts/plan-tag-on-merge.sh" \
    --no-plan --release <TAG_KIND> --prospective <PROSPECTIVE_VERSION>
```

The script:

+ verifies the PR is `MERGED` (`gh pr view --json state,mergeCommit`) and captures the merge
  commit SHA; HALTs if not merged;
+ recomputes the **actual** version (`next-version.sh`, max origin tag + declared bump) and
  **asserts `actual == prospective`**;
+ on a match: pushes the annotated tag ref via `tag-release.sh` (collision retry + `plan:`
  trailer) onto the merge commit, **asserts the tag points at `MERGE_COMMIT` and is an
  ancestor of `origin/master`** (else deletes the tag and HALTs — `14a41a0`), then runs
  `plan-cutover.sh` (store ignition). INDEX fill runs **by default** via
  `plan-index-fill-on-land.sh` (may open `index-fill/*` — never a `master` push); pass
  `--no-index-fill` to skip. It emits a machine-readable `KEY=value` block on stdout:
  `PLAN_LABEL=<label>`, `MERGE_COMMIT=<sha>`, `PROSPECTIVE_VERSION=<X.Y.Z>`,
  `ACTUAL_VERSION=<X.Y.Z>`, `DRIFT=true|false`, `TAGGED=<X.Y.Z>` (on success — the tag
  pushed), `CORRECTION_BRANCH=<name>` (only on DRIFT — the prepared correction branch),
  `INDEX_FILL=skipped|…` (skipped when `--no-index-fill`; else fill script lines),
  `PLAN_BUG_CLOSED=<id>` (finish-land succeeded), `PLAN_BUG_CLOSE_SKIPPED=…` (no git-bug /
  no plan-bug; hermetic or pre-import), `PLAN_BUG_CLOSE_FAILED=<id>` (finish-land failed;
  tag still live), `NO_PLAN=true` (only when `--no-plan`; plan-bug binding skipped), and
  `STATUS=tagged|drift-correction`;
+ on **drift** (`STATUS=drift-correction`, `DRIFT=true` — a parallel plan-final landed between
  prep and tag): it does **not** push `master`. It still tags the actual version and prepares a
  `correction/<plan>-<version>` branch for the corrected `Landed:` header. INDEX fill also
  runs by default on the drift path. Push correction branches as PRs — see the reconcile note below.

A tag ref targets `refs/tags/*`, never `refs/heads/master`, so the `master` ruleset permits it
without any `master` write (invariant I6). Confirm the tag on origin:

```bash
git ls-remote --tags origin | grep <X.Y.Z>
```

---

## Step 5 — Resync the worktree branch

**Skip this step if Step 4 reported `STATUS=drift-correction`** — drift means
`plan-tag-on-merge.sh` switched the branch to `correction/<plan>-<version>`; follow the
Reconcile path instead.

Otherwise, after the tag is confirmed on origin, immediately run:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/skills/gh-pr-create/scripts/post-merge-sync.sh"
```

(`post-merge-sync.sh` is owned by the `gh-pr-create` skill. If the path is not found, `gh-pr-create` is not installed — stop and report before proceeding.)

All PRs in this repo use squash-merge. The branch still carries the original pre-squash
commits; a raw `git rebase origin/master` would conflict trying to re-apply them.
`post-merge-sync.sh` (shared utility under `gh-pr-create/scripts/`) detects N_PR commits,
squashes them to match the squash on master, rebases onto `origin/master`, and pushes with
`--force-with-lease`. It emits a `KEY=value` verdict block (`PR_NUMBER`, `PR_HEAD`, `N_PR`,
`N_NEW`, `NEW_HEAD`, `SYNC=ok`). Non-zero exit → stop and report the error; the tag is
already pushed so retry is safe.

---

## Reconcile on failure (D6) — never a `master` push

+ **Pre-merge** rejection or a re-computed prospective drift → re-run `plan-land-prep.sh` to
  re-stamp/re-fill/re-squash the **existing PR branch**, then re-gate (Steps 2–3). Never
  `master`.
+ **Post-merge** drift (`plan-tag-on-merge.sh` reported `STATUS=drift-correction`) → push the
  prepared `correction/<plan>-<version>` branch and open a small correction PR for the
  `Landed:`/INDEX fix. The actual version was already tagged; the correction rides through a PR,
  never a direct push.

Both reconcile paths and `plan-tag-on-merge.sh`'s drift branch re-stamp the plan's `>
**Landed:**` header idempotently via `scripts/plan-final-tag.sh --stamp-landed` (helpers in
`scripts/lib/plan-final-tag-lib.sh`) — the same
writer `plan-land-prep.sh` used on the branch, so the corrected version binds plan→tag exactly
as the original prep did.

---

## Portability

For projects where `gh` is unavailable, report the missing prerequisite and stop.
For projects without the version scheme, skip Step 4 and note the omission.
