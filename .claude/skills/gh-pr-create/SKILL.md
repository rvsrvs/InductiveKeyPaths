---
name: gh-pr-create
description: This skill should be used when asked to create a pull request, open a PR, or submit changes for review.
---

# GitHub PR Create

## Overview

Create a pull request for the current branch against the repository's default base branch.
Requires the GitHub CLI (`gh`) to be installed and authenticated.

---

## Step 1 — Verify prerequisites

```bash
gh auth status
```

If this fails, stop and report: "GitHub CLI is not authenticated. Run `gh auth login` and try again."

---

## Step 2 — Confirm the branch is pushed

```bash
git rev-parse --abbrev-ref HEAD                        # current branch
git rev-list --count origin/$(git rev-parse --abbrev-ref HEAD)..HEAD 2>/dev/null
```

If the remote branch does not exist or there are unpushed commits, stop and report:
"Branch has unpushed commits. Run `/git-push` first, then retry."

Do not push automatically — pushing is the responsibility of the `git-push` skill.

---

## Step 3 — Detect base branch

```bash
gh repo view --json defaultBranchRef --jq '.defaultBranchRef.name'
```

Use the result as `BASE`. If the command fails, default to `main`.

**Worktree branches (`wt/*`):** `BASE` is always `master`. Before proceeding, verify the branch has been rebased on master:

```bash
git log --oneline master..HEAD
```

The output should show only the intended worktree commits — no stale master commits mixed in. If the branch looks unrebased, stop and run `git rebase master` first.

---

## Step 4 — Check for existing PR

```bash
gh pr view --json url,state 2>/dev/null
```

If a PR already exists for this branch, report its URL and state, then stop. Do not create a duplicate.

---

## Step 5 — Summarise commits for PR content

Collect all commits on this branch not yet in BASE:

```bash
git log --oneline origin/BASE..HEAD
git log --format="%B" origin/BASE..HEAD
```

From this, draft:

**Title** — one imperative sentence, under 70 characters, describing the primary change.
Use the same style as recent commits in the repository (`git log --oneline -5 origin/BASE`).

**Body** — use this structure:

```markdown
## Summary
- <bullet 1 — what changed and why>
- <bullet 2>
- <bullet 3 — omit if fewer than 3 meaningful changes>

## Test plan
- [ ] <how to verify the primary change>
- [ ] <edge case or regression check>

🤖 Generated with [Claude Code](https://claude.com/claude-code)
```

Keep the summary to 1–3 bullets. Keep the test plan actionable and specific — not "run tests" but "run `swift test` and confirm X passes."

---

## Step 6 — Create the PR

```bash
gh pr create \
  --base BASE \
  --title "TITLE" \
  --body "$(cat <<'EOF'
BODY
EOF
)"
```

---

## Step 7 — Confirm

```bash
gh pr view --json url,number,title --jq '"PR #\(.number): \(.title)\n\(.url)"'
```

Report the PR number, title, and URL. Stop.

---

## Portability

For projects where `gh` is unavailable, report the missing prerequisite and provide the equivalent `git request-pull` command as a fallback. Do not attempt to open a browser or construct a URL manually.
