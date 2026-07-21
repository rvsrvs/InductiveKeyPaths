---
name: land-branch
description: This skill should be used when asked to land a branch on the remote, or when phase-implement delegates its final-phase branch landing.
---

# land-branch

Encapsulates the full branch-landing pipeline: push → PR create → PR review → merge.
Accepts pause/resume flags to support interrupted runs.

Invoke as `/land-branch [flags]`.

---

## Flags

| Flag | Effect |
|---|---|
| `--pause-before-pr` | Stop after push; report "Paused before PR creation. Re-invoke with `--resume-after-push`." |
| `--resume-after-push` | Skip push; resume from the PR-create step |
| `--pause-before-merge` | Stop after PR review; report "Paused before merge. Re-invoke with `--resume-after-review`." |
| `--resume-after-review` | Skip push and PR-create; resume from the merge step |
| `--pr-title TEXT` | Title forwarded to `/gh-pr-create` |
| `--pr-body TEXT` | Body forwarded to `/gh-pr-create` |

`--dry-run` is intentionally absent: `phase-implement`'s inline path does not use it.

---

## Step 0 — Parse flags

Read the invocation arguments and record:

- `PAUSE_BEFORE_PR` — true if `--pause-before-pr` is present
- `RESUME_AFTER_PUSH` — true if `--resume-after-push` is present
- `PAUSE_BEFORE_MERGE` — true if `--pause-before-merge` is present
- `RESUME_AFTER_REVIEW` — true if `--resume-after-review` is present
- `PR_TITLE` — value of `--pr-title` if present; otherwise empty
- `PR_BODY` — value of `--pr-body` if present; otherwise empty

Flag conflicts: `--pause-before-pr` and `--resume-after-push` are mutually exclusive;
`--pause-before-merge` and `--resume-after-review` are mutually exclusive. If conflicting
flags are supplied together, stop with: "Conflicting flags: cannot combine [flag-a] and [flag-b]."

---

## Step 1 — Push

Skip this step if `RESUME_AFTER_PUSH` or `RESUME_AFTER_REVIEW` is true.

Invoke `/git-push`.

If `/git-push` fails, stop and report the failure. Do not proceed to PR creation.

If `PAUSE_BEFORE_PR` is true: stop and report:

> Paused after push. Re-invoke with `--resume-after-push` to continue from PR creation.

---

## Step 2 — Create PR

Skip this step if `RESUME_AFTER_REVIEW` is true.

Invoke `/gh-pr-create`.

If `PR_TITLE` is non-empty, pass the title to `/gh-pr-create`.
If `PR_BODY` is non-empty, pass the body to `/gh-pr-create`.

If `/gh-pr-create` reports that a PR already exists, capture the existing PR URL and continue.
If `/gh-pr-create` fails for any other reason, stop and report the outcome.
Do not proceed unless a PR URL is confirmed.

---

## Step 3 — Review PR

Skip this step if `RESUME_AFTER_REVIEW` is true.

Invoke `/gh-pr-review`.

`/gh-pr-review` calls `/verify --effort low` internally. If the verdict is NO-GO, stop:

> PR review returned NO-GO. Fix the Must-fix findings, run `/git-push` to push the fixes, then re-invoke `/land-branch --resume-after-push`. (Step 2 will detect the existing PR and continue without creating a duplicate.)

If `PAUSE_BEFORE_MERGE` is true: stop and report:

> Paused after PR review. Re-invoke with `--resume-after-review` to continue from the merge step.

---

## Step 4 — Merge

Invoke `/gh-pr-merge`.

`/gh-pr-merge` squash-merges the PR and, if this is a plan-final phase, creates and pushes
the annotated version tag on the master merge commit.

If `/gh-pr-merge` fails, stop and report the failure. Do not proceed.

---

## Step 5 — Report

Report:

- Merge commit SHA (from `/gh-pr-merge` output)
- Tag pushed to origin (if plan-final), or "No tag — not the final phase"
- Current `master` HEAD

---

## Portability

This skill delegates all git and GitHub operations to the constituent skills (`git-push`,
`gh-pr-create`, `gh-pr-review`, `gh-pr-merge`). It adds no project-specific logic —
portability is inherited from those skills.
