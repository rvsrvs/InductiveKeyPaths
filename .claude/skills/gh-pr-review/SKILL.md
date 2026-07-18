---
name: gh-pr-review
description: This skill should be used when asked to review a pull request, check if a PR is ready to merge, or assess CI status and code quality before landing a branch.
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

If no PR exists for this branch, stop: "No open PR found for this branch. Run `/gh-pr-create` first."

If the PR state is not `OPEN`, report the current state and stop.

---

## Step 3 — Check CI status

```bash
gh pr checks
```

Report each check by name and status.

- **Any check failing:** list the failing checks; report "CI is not green — see failing checks above." Do not proceed.
- **Any check still running:** report and stop. Advise re-running `/gh-pr-review` once CI completes.
- **All checks pass:** continue to Step 4.

---

## Step 4 — Code review

Fetch the list of files changed by the PR:

```bash
gh pr diff --name-only
```

Invoke the `code-review` skill at **low effort** against the changed files.

Example invocation:
```
/code-review --low <file1.swift> <file2.swift>
```
Pass only the Swift files changed in this PR.

Report all violations found. If any are **Must fix**, stop: "Code review found Must-fix violations — fix them before merging."

If there are no Swift files in the diff (docs-only, skill-only, etc.), skip the `code-review` invocation and note the omission.

---

## Step 5 — Verdict

Report a summary table:

| Check | Status |
|---|---|
| CI | Green / Failing / Pending |
| Code review | Clean / N violations |
| Ready to merge | Yes / No |

If ready, advise: "Run `/gh-pr-merge` to land this PR."

---

## Portability

For projects where `gh` is unavailable, report the missing prerequisite and stop.
