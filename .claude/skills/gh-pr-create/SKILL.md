---
name: gh-pr-create
description: This skill should be used when asked to create a pull request, open a PR, or submit changes for review.
---

# gh-pr-create

## Step 1 — Verify prerequisites

```bash
gh auth status
```

If this fails, stop and report: "GitHub CLI is not authenticated. Run `gh auth login` and try again."

---

## Step 2 — Pre-flight derivation (branch pushed · base · rebased · existing PR)

Run the derivation once for the current branch. It confirms the branch is pushed, detects the
base branch, computes rebase-freshness, checks for an existing PR, and collects the commit
material to draft from — the former Steps 2–5 git+gh queries in a single invocation:

```bash
bash "$(git rev-parse --show-toplevel)/.claude/skills/gh-pr-create/scripts/pr-preflight.sh"
```

Read the `KEY=value` verdict block and act on its gates before continuing:

- `REMOTE_EXISTS=false`, or `UNPUSHED` greater than 0 → stop: "Branch has unpushed commits. Run
  `/git-push` first, then retry." Pushing is the `git-push` skill's responsibility — never push here.
- `EXISTING_PR=true` → report `EXISTING_PR_URL` and `EXISTING_PR_STATE`, then stop. Do not
  create a duplicate.
- `BEHIND_BASE` greater than 0 → the branch is behind the base; stop and run
  `git rebase <BASE_REF>` first.
- All clear (`UNPUSHED=0`, `EXISTING_PR=false`, `BEHIND_BASE=0`) → carry `BASE` forward to Step 4.

---

## Step 3 — Draft the PR title and body

From the `===COMMITS===`, `===MESSAGES===`, and `===RECENT BASE===` sections the script printed
(the last shows the repository's recent title style), draft:

**Title** — one imperative sentence, under 70 characters, describing the primary change, in the
style of the recent base commits.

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

Keep the summary to 1–3 bullets. Keep the test plan actionable and specific — not "run tests" but "run `RunAllTests` and confirm X passes."

---

## Step 4 — Create the PR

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

## Step 5 — Confirm

```bash
gh pr view --json url,number,title --jq '"PR #\(.number): \(.title)\n\(.url)"'
```

Report the PR number, title, and URL. Stop.

---

## Portability

For projects where `gh` is unavailable, report the missing prerequisite and provide the equivalent `git request-pull` command as a fallback. Do not attempt to open a browser or construct a URL manually.
