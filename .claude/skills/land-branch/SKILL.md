---
name: land-branch
description: This skill should be used when asked to land a branch on the remote, or when phase-implement delegates its final-phase branch landing.
metadata:
  tier: pack
  pack: vcs
  invocation: discovered
---

# land-branch

Encapsulates Claude's branch-landing pipeline: push → PR create → PR review → **STOP at a
merge-ready PR**. Claude never merges and never pushes to `master` — merging is the maintainer's
action, after which the bot pushes only the annotated tag ref (`plan-tag-on-merge.sh`). Accepts
pause/resume flags to support interrupted runs.

Invoke as `/vcs:land-branch [flags]`.

---

## Flags

| Flag | Effect |
|---|---|
| `--pause-before-pr` | Stop after push; report "Paused before PR creation. Re-invoke with `--resume-after-push`." |
| `--resume-after-push` | Skip push; resume from the PR-create step |
| `--pr-title TEXT` | Title forwarded to `/vcs:gh-pr-create` |
| `--pr-body TEXT` | Body forwarded to `/vcs:gh-pr-create` |

`--dry-run` is intentionally absent: `plan-lifecycle:phase-implement`'s inline path does not use it.

`--pause-before-merge` and `--resume-after-review` are **removed**: this pipeline no longer
merges, so it always ends at a merge-ready PR (the natural stop that `--pause-before-merge` once
requested) and there is no post-review merge step to resume into. If either flag is supplied,
report "This flag was removed — `/vcs:land-branch` no longer merges; it stops at a merge-ready PR for
the maintainer." and continue (do not fail).

---

## Step 0 — Parse flags

Read the invocation arguments and record:

- `PAUSE_BEFORE_PR` — true if `--pause-before-pr` is present
- `RESUME_AFTER_PUSH` — true if `--resume-after-push` is present
- `PR_TITLE` — value of `--pr-title` if present; otherwise empty
- `PR_BODY` — value of `--pr-body` if present; otherwise empty

If `--pause-before-merge` or `--resume-after-review` is present, report the removal notice from
the Flags table and continue (do not fail — the pipeline stops at a merge-ready PR regardless).

Flag conflicts: `--pause-before-pr` and `--resume-after-push` are mutually exclusive. If both are
supplied together, stop with: "Conflicting flags: cannot combine `--pause-before-pr` and
`--resume-after-push`."

---

## Step 1 — Push

Skip this step if `RESUME_AFTER_PUSH` is true.

Invoke `/vcs:git-push`.

If `/vcs:git-push` fails, stop and report the failure. Do not proceed to PR creation.

If `PAUSE_BEFORE_PR` is true: stop and report:

> Paused after push. Re-invoke with `--resume-after-push` to continue from PR creation.

---

## Step 2 — Create PR

Invoke `/vcs:gh-pr-create`.

If `PR_TITLE` is non-empty, pass the title to `/vcs:gh-pr-create`.
If `PR_BODY` is non-empty, pass the body to `/vcs:gh-pr-create`.

If `/vcs:gh-pr-create` reports that a PR already exists, capture the existing PR URL and continue.
If `/vcs:gh-pr-create` fails for any other reason, stop and report the outcome.
Do not proceed unless a PR URL is confirmed.

---

## Step 3 — Review PR

Invoke `/vcs:gh-pr-review`.

`/vcs:gh-pr-review` calls `/core:verify --effort low` internally. If the verdict is NO-GO, stop:

> PR review returned NO-GO. Fix the Must-fix findings, run `/vcs:git-push` to push the fixes, then re-invoke `/vcs:land-branch --resume-after-push`. (Step 2 will detect the existing PR and continue without creating a duplicate.)

---

## Step 4 — STOP at a merge-ready PR

This is where Claude's landing path ends. Claude does **not** merge and does **not** push to
`master` — merging is the maintainer's action.

Report:

> Review clean → **ready for your merge.** PR: <url>.
> Claude does not merge and does not push to `master`. After you squash-merge, the bot runs
> `plan-tag-on-merge.sh` so it pushes only the annotated tag ref on the merge commit.

Then stop.

---

## Portability

This skill delegates all git and GitHub operations to the constituent skills (`vcs:git-push`,
`vcs:gh-pr-create`, `vcs:gh-pr-review`). It adds no project-specific logic — portability is inherited
from those skills. It intentionally does **not** invoke a merge: the maintainer merges, and the
post-merge tag ref is pushed separately by the bot.
