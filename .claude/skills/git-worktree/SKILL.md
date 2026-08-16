---
name: git-worktree
description: This skill should be used when asked to set up an isolated workspace, create a worktree, or dispatch agents in parallel that need separate working directories.
metadata:
  tier: pack
  pack: vcs
  invocation: discovered
---

# Git Worktree

## Overview

Ensure work happens in an isolated workspace. Prefer the harness's native worktree tools. Fall back to manual `git worktree add` only when no native tool is available.

**Core principle:** Detect existing isolation first. Use native tools. Fall back to git. Never fight the harness.

**Announce at start:** "Setting up an isolated workspace using the git-worktree skill."

---

## Step 0: Detect Existing Isolation

Before creating anything, check whether you are already in an isolated workspace.

```bash
GIT_DIR=$(cd "$(git rev-parse --git-dir)" 2>/dev/null && pwd -P)
GIT_COMMON=$(cd "$(git rev-parse --git-common-dir)" 2>/dev/null && pwd -P)
BRANCH=$(git branch --show-current)
```

**Submodule guard:** `GIT_DIR != GIT_COMMON` is also true inside git submodules. Verify you are not in a submodule before concluding you are already in a worktree:

```bash
# Non-empty output means you're in a submodule — treat as normal repo
git rev-parse --show-superproject-working-tree 2>/dev/null
```

**If `GIT_DIR != GIT_COMMON` (and not a submodule):** The current directory is already a linked worktree. Skip to Step 3. Do **not** create another worktree.

Report with branch state:

- On a branch: "Already in isolated workspace at `<path>` on branch `<name>`."
- Detached HEAD: "Already in isolated workspace at `<path>` (detached HEAD). Branch creation needed at finish time."

**If `GIT_DIR == GIT_COMMON`:** The current directory is the main checkout. Ask for consent unless the user has already indicated a preference:

> "Would you like me to set up an isolated worktree? It protects your current branch from changes."

If the user declines, work in place and skip to Step 3.

---

## Create Isolated Workspace

Try mechanisms in this order.

## Step 1: Native Worktree Tools (preferred)

Check whether `EnterWorktree` is available as a harness tool. If it is, use it — it handles directory placement, branch creation, and cleanup automatically. Skip to Step 3.

Only proceed to Step 2 if no native worktree tool is available.

## Step 2: Git Worktree Fallback

Use this only when Step 1a does not apply.

### Directory selection

Follow this priority:

1. **Explicit user preference** — if the user specified a directory, use it.
2. **Existing project-local directory:**

   ```bash
   ls -d .worktrees 2>/dev/null
   ls -d worktrees 2>/dev/null
   ```

   If found, use it (`.worktrees` wins if both exist).
3. **Default** — `.worktrees/` at the project root.

### Safety check — verify the directory is gitignored

```bash
git check-ignore -q .worktrees 2>/dev/null || git check-ignore -q worktrees 2>/dev/null
```

If **not** ignored: add to `.gitignore`, commit the change, then proceed. This prevents worktree contents from being accidentally tracked.

### Create

```bash
path="$LOCATION/$BRANCH_NAME"
git worktree add "$path" -b "$BRANCH_NAME"
cd "$path"
```

**Sandbox fallback:** If `git worktree add` fails with a permission error, tell the user and work in the current directory instead.

---

## Step 3: Verify Clean Baseline

This project is a Swift Package with an Xcode MCP toolchain. There is no dependency install step — SPM resolves packages automatically at build time.

Run a full build to confirm the worktree starts clean:

- Use the `BuildProject` MCP tool.
- A clean baseline means **zero errors and zero warnings** — `Package.swift` passes `-warnings-as-errors`, so a warning is a build failure.

**If the build fails:** Report the failures and ask whether to proceed or investigate before doing any work.

**If the build passes:** Pull bug refs, then report ready.

```bash
git bug pull
```

This syncs deferred issues filed in other worktrees or sessions. A failure here is non-blocking — report it but continue.

```text
Worktree ready at <full-path>
Build: clean (0 errors, 0 warnings)
Open bugs: N (run `plan-bug-enumerate.sh --kind bug` to review — the kind-scoped bug view)
Ready to implement <feature-name>
```

---

## Quick Reference

| Situation | Action |
|---|---|
| Already in linked worktree | Skip creation (Step 0) |
| In a submodule | Treat as normal repo (Step 0 guard) |
| Native `EnterWorktree` available | Use it (Step 1) |
| No native tool | Git worktree fallback (Step 2) |
| `.worktrees/` exists | Use it (verify ignored) |
| `worktrees/` exists | Use it (verify ignored) |
| Both exist | Use `.worktrees/` |
| Neither exists | Check user preference, then default `.worktrees/` |
| Directory not ignored | Add to `.gitignore` + commit |
| Permission error on create | Sandbox fallback, work in place |
| Build fails during baseline | Report failures + ask before proceeding |

---

## Project Worktree Convention

This project uses named worktrees for parallel streams of work.

**Branch naming:** `wt/<purpose>` — e.g., `wt/wiki`, `wt/feature-x`.

**Directory:** `.worktrees/<purpose>/` (already gitignored at the repo root).

**Sync — rebase, never merge:**

```bash
cd .worktrees/<name>
git rebase master
```

Never run `git merge master` in a worktree. Rebase keeps history linear and avoids merge commits on worktree branches.

**Contribute back:** When work on a worktree branch is ready, push and open a PR to `master` via `/vcs:gh-pr-create`. Do not merge directly.

---

## Session Discipline

Each Claude session is assigned to exactly one worktree and branch. That session must never commit to, or modify files intended for, a different session's worktree.

The invariant: one session, one branch, one worktree. All commits, file edits, and skill invocations within a session must target that session's assigned branch only.

**Git's branch-locking is the enforcement mechanism, not a limitation.** Git refuses to let two worktrees share a branch simultaneously. When git blocks a branch checkout because another worktree holds it, that is correct, expected behavior — not an obstacle to route around with rebase, reset, detach, or fast-forward tricks.

If the current branch is not the session's assigned branch, stop immediately. Do not stash-and-switch — switching branches from within a session violates isolation. Report to the user and ask them to run the work from the correct session.

Common violation: running `/plan-lifecycle:phase-implement` or `/vcs:git-commit` from a session whose branch does not match the branch where the plan's commits live. As the first action of ANY work in a worktree, run the branch-discipline pre-flight gate (with `--rebase` to also rebase onto the latest `origin/master`) and proceed only when it prints `✅`:

```bash
harness exec enforce-worktree-branch.sh --preflight --rebase
```

A non-zero exit means the tree is detached, on the wrong branch, or the rebase onto master failed (dirty tree, fetch failure, or conflicts — aborted and restored). HALT and await instructions; never switch branches or resolve conflicts yourself to route around it.

---

## Common Mistakes

**Fighting the harness** — using `git worktree add` when `EnterWorktree` is available creates state the harness can't see or manage. Always try Step 1a first.

**Skipping detection** — creating a nested worktree inside an existing one. Always run Step 0 first.

**Skipping the ignore check** — worktree contents end up tracked and pollute `git status`. Always run `git check-ignore` before creating a project-local directory.

**Running a build before confirming the directory is correct** — baseline `BuildProject` runs against the Xcode project, which must be opened from the correct worktree path for results to be meaningful.

---

## Red Flags

**Never:**

- Create a worktree when Step 0 detects existing isolation
- Use `git worktree add` when `EnterWorktree` is available
- Skip the `.gitignore` verification for project-local directories
- Treat a failing baseline build as acceptable — report it and get explicit permission
- Commit files intended for another session's branch
- Switch branches within a running session
- Run `/plan-lifecycle:phase-implement` when the plan file is absent from the current branch

**Always:**

- Run Step 0 detection first
- Prefer native `EnterWorktree` over manual git commands
- Verify baseline with `BuildProject` (zero errors, zero warnings)
