---
name: plan-archive
description: This skill should be used when a plan-final PR has been merged and the plan index must be marked complete.
---

# Plan Archive

## When to invoke

Called from `/gh-pr-merge` after a plan-final squash merge and version tag.
Can also be invoked directly to repair a missed INDEX.md update.

## Arguments

The caller supplies:

- `<plan-id>` — Dewey-decimal plan ID (e.g. `2.5`)
- `<pr-url>` — GitHub PR URL (e.g. `https://github.com/rvsrvs/InductiveKeyPaths/pull/20`)
- `<tag-url>` — GitHub tag URL (e.g. `https://github.com/rvsrvs/InductiveKeyPaths/releases/tag/0.2.5`)

---

## Step 1 — Confirm working directory

```bash
git rev-parse --show-toplevel   # confirm repo root
git log --oneline -1            # confirm HEAD is on master at the squash commit
```

Both must succeed and HEAD must be on master before continuing.

---

## Step 2 — Ensure plans/INDEX.md exists

```bash
bash "$(git rev-parse --show-toplevel)/.claude/skills/plan-archive/scripts/plan-index.sh" init
```

`scripts/plan-index.sh` delegates audit-log entries to `scripts/plan-log.sh`; callers do not invoke `plan-log.sh` directly.

---

## Step 3 — Mark the plan complete

```bash
REPO=$(git rev-parse --show-toplevel)
bash "$REPO/.claude/skills/plan-archive/scripts/plan-index.sh" \
    complete <plan-id> <pr-url> <tag-url>
```

If the script exits non-zero (plan ID not found), stop and report the error. The plan row
may be missing — add it first, then retry `complete`:

```bash
bash "$REPO/.claude/skills/plan-archive/scripts/plan-index.sh" \
    add <plan-id> "<Plan Title>" <version>
```

---

## Step 4 — Commit the INDEX.md update

Use `/git-commit` with:

- **Files:** `plans/INDEX.md`
- **Title:** `plans/INDEX.md: mark Plan <N> complete`
- **Skip build/test:** this is a Markdown-only commit; git-commit skips all pre-flight
  steps (Steps 1–7 — no `.swift` files, no `.sh` files, no `SKILL.md` files)

---

## Step 5 — Push

```bash
branch=$(git rev-parse --abbrev-ref HEAD)
[[ "$branch" == "master" ]] || { echo "ERROR: not on master (on ${branch})" >&2; exit 1; }
git push origin master
```

---

## Step 6 — Report

Confirm:

- Row updated in `plans/INDEX.md`
- Commit SHA and short log line
- `master` HEAD after push

---

## Repair workflow

If `plans/INDEX.md` falls out of sync with git tags (e.g. after a rebase or a missed
`plan-archive` run), use the repair command:

```bash
REPO=$(git rev-parse --show-toplevel)

# Preview what would change
bash "$REPO/.claude/skills/plan-archive/scripts/plan-index.sh" check

# Apply fixes
bash "$REPO/.claude/skills/plan-archive/scripts/plan-index.sh" repair
```

Then commit with `/git-commit plans/INDEX.md` and a title of
`plans/INDEX.md: repair stale entries`.

---

## Tests

Run `bash tests/run-tests.sh` from this skill directory to verify the bundled scripts. Tests use bats and cover `parse-args.sh`, `plan-index.sh`, and `plan-log.sh`.

---

## Hook setup (one-time, per developer)

To activate the post-merge and post-rebase drift warnings:

```bash
git config core.hooksPath .claude/hooks
chmod +x .claude/hooks/post-merge .claude/hooks/post-rebase
```

This affects the local repo only. Each developer sets it once.
