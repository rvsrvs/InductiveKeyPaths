---
name: gh-pr-review
description: This skill should be used when asked to review a pull request, check if a PR is ready to merge, assess CI status and code quality before landing a branch, or after creating a pull request that changes only .claude/ tooling files.
metadata:
  tier: pack
  pack: vcs
  invocation: explicit
---

# GitHub PR Review

Assess whether a pull request is ready to merge: CI status, code-review findings, and a go/no-go verdict.
Requires the GitHub CLI (`gh`) to be installed and authenticated.

---

## Step 1 — Verify prerequisites

```bash
gh auth status
```

If this fails, stop and report: "GitHub CLI is not authenticated. Run `gh auth login` and try again."

---

## Step 2 — Identify the PR

```bash
gh pr view --json number,title,url,state,headRefName
```

If no PR exists for this branch, stop: "No open PR found for this branch. Run `/vcs:gh-pr-create` first."

If the PR state is not `OPEN`, report the current state and stop.

---

## Step 3 — Check CI status

```bash
gh pr checks
```

Report each check by name and status.

- **Any check failing:** list the failing checks; report "CI is not green — see failing checks above." Do not proceed.
- **Any check still running:** report and stop. Advise re-running `/vcs:gh-pr-review` once CI completes.
- **All checks pass:** continue to Step 4.

---

## Step 4 — Verification

Invoke `/core:verify --effort low --branch`.

`--branch` is required here because gh-pr-review is always invoked post-push: files are already committed and pushed, nothing is staged locally. Without `--branch`, `/core:verify` hard-stops with "no staged files, no --phase commit, and no --branch diff to inspect."

Forward any effort override the caller supplied (e.g. if the caller passed `--effort full`, invoke `/core:verify --effort full --branch`).

If `/core:verify` returns NO-GO, stop: "Verification returned NO-GO — fix the Must-fix findings before merging."

---

## Step 5 — Verdict

Report a summary table:

| Check | Status |
|---|---|
| CI | Green / Failing / Pending |
| Verification | GO / NO-GO |
| Ready to merge | Yes / No |

If ready, advise: "The PR is **merge-ready**. The maintainer merges — Claude never merges or
pushes `master`. After the merge, the bot runs `plan-tag-on-merge.sh` to push only the
annotated tag ref on the merge commit."

---

## Portability

For projects where `gh` is unavailable, report the missing prerequisite and stop.
